# frozen_string_literal: true

module QuickService
  module Launchd
    # A thin wrapper around launchctl(1) and its domain-based subcommands.
    class Launchctl
      EXECUTABLE = "/bin/launchctl"

      # What `launchctl print` reports about a loaded service.
      Info = Data.define(:state, :pid, :last_exit_code) do
        def running?
          state == "running"
        end
      end

      attr_reader :domain

      def initialize(domain:, runner: CommandRunner.new)
        @domain = domain
        @runner = runner
      end

      def bootstrap(plist_path)
        run!("bootstrap", domain, plist_path)
      end

      def bootout(label)
        run!("bootout", target(label))
      end

      def enable(label)
        run!("enable", target(label))
      end

      def kickstart(label, kill: false)
        run!("kickstart", *("-k" if kill), target(label))
      end

      def kill(signal, label)
        run!("kill", signal, target(label))
      end

      # The service's state, or nil when it is not loaded.
      def info(label)
        result = run("print", target(label))
        return unless result.success?

        Info.new(
          state: result.output[/^\s*state = (.+)$/, 1]&.strip,
          pid: result.output[/^\s*pid = (\d+)$/, 1]&.to_i,
          last_exit_code: result.output[/^\s*last exit code = (.+)$/, 1]&.strip
        )
      end

      def loaded?(label)
        run("print", target(label)).success?
      end

      def target(label)
        "#{domain}/#{label}"
      end

      private

      def run(*)
        @runner.call(EXECUTABLE, *)
      end

      def run!(*)
        result = run(*)
        return result if result.success?

        raise CommandError.new(command: result.command, exit_status: result.exit_status, output: result.output)
      end
    end
  end
end
