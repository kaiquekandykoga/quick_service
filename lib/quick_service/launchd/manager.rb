# frozen_string_literal: true

require "fileutils"

module QuickService
  module Launchd
    # Manages services as launchd user agents, with the semantics of systemctl:
    #
    # * start / stop / restart act on the running process only.
    # * enable / disable decide whether the service starts at login, without
    #   starting or stopping it.
    # * reload sends the service its reload signal (HUP by default).
    #
    # The plist of an enabled service lives in ~/Library/LaunchAgents, where
    # launchd finds it at login. The plist of a service that is not enabled
    # lives in the state directory, so it only runs when started.
    class Manager
      POLL_INTERVAL = 0.1

      # A service's state as reported to the user.
      Status = Data.define(:service, :loaded, :running, :pid, :enabled, :last_exit_code)

      attr_reader :configuration, :launchctl

      def initialize(configuration, runner: CommandRunner.new, output: $stdout, timeout: 30)
        @configuration = configuration
        @launchctl = Launchctl.new(domain: configuration.domain, runner: runner)
        @output = output
        @timeout = timeout
      end

      def start(service)
        path = plist_path(service)
        write_plist(service, path)
        info = launchctl.info(service.label)
        return say("#{service.name} is already running") if info&.running?

        info ? launchctl.kickstart(service.label) : bootstrap(service, path)
        say "started #{service.name} (#{service.label})"
      end

      def stop(service)
        return say("#{service.name} is not running") unless launchctl.loaded?(service.label)

        launchctl.bootout(service.label)
        wait_until("#{service.name} to stop") { !launchctl.loaded?(service.label) }
        say "stopped #{service.name}"
      end

      # Stops and starts the service again, picking up configuration changes.
      def restart(service)
        stop(service)
        start(service)
      end

      def reload(service)
        info = launchctl.info(service.label)
        raise Error, "#{service.name} is not running" unless info&.running?

        launchctl.kill(service.reload_signal, service.label)
        say "sent SIG#{service.reload_signal} to #{service.name} (pid #{info.pid})"
      end

      def enable(service)
        write_plist(service, agent_path(service))
        FileUtils.rm_f(staged_path(service))
        launchctl.enable(service.label)
        say "enabled #{service.name}: it will start at login"
      end

      def disable(service)
        write_plist(service, staged_path(service))
        FileUtils.rm_f(agent_path(service))
        say "disabled #{service.name}: it will not start at login"
      end

      def status(service)
        status = status_of(service)
        say "#{service.name} (#{service.label}): #{describe(status)}"
        status
      end

      # Stops the service and removes its plists.
      def uninstall(service)
        stop(service)
        FileUtils.rm_f([agent_path(service), staged_path(service)])
        say "uninstalled #{service.name}"
      end

      def enabled?(service)
        File.exist?(agent_path(service))
      end

      def plist_path(service)
        enabled?(service) ? agent_path(service) : staged_path(service)
      end

      def agent_path(service)
        File.join(configuration.launch_agents_dir, "#{service.label}.plist")
      end

      def staged_path(service)
        File.join(configuration.state_dir, "#{service.label}.plist")
      end

      private

      def bootstrap(service, path)
        # Clears a "disabled" override left by `launchctl disable`, which would
        # make bootstrap fail.
        launchctl.enable(service.label)
        launchctl.bootstrap(path)
        # launchd only runs the service on load when one of these is set.
        launchctl.kickstart(service.label) unless service.run_at_load || service.keep_alive
      end

      def write_plist(service, path)
        [path, service.stdout_path, service.stderr_path].each { |file| FileUtils.mkdir_p(File.dirname(file)) }
        File.write(path, Plist.new(service).to_xml)
      end

      def status_of(service)
        info = launchctl.info(service.label)
        Status.new(
          service: service, loaded: !info.nil?, running: info&.running? || false, pid: info&.pid,
          enabled: enabled?(service), last_exit_code: info&.last_exit_code
        )
      end

      def describe(status)
        state =
          if status.running then "running (pid #{status.pid})"
          elsif status.loaded then "loaded, not running (last exit code #{status.last_exit_code || "unknown"})"
          else "stopped"
          end
        "#{state}, #{status.enabled ? "enabled" : "disabled"}"
      end

      def wait_until(description)
        deadline = now + @timeout
        until yield
          raise TimeoutError, "timed out waiting for #{description}" if now > deadline

          sleep POLL_INTERVAL
        end
      end

      def now
        Process.clock_gettime(Process::CLOCK_MONOTONIC)
      end

      def say(message)
        @output&.puts(message)
        nil
      end
    end
  end
end
