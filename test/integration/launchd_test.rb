# frozen_string_literal: true

require "test_helper"

# Drives the real launchd. It runs only on macOS, and only when
# QUICK_SERVICE_INTEGRATION=1, because it loads jobs into the user's session.
class LaunchdIntegrationTest < Test::Unit::TestCase
  SCRIPT = <<~RUBY
    Signal.trap("HUP") { File.write("signals.txt", "HUP\\n", mode: "a") }
    $stdout.sync = true
    puts "started \#{Process.pid}"
    loop { sleep 0.1 }
  RUBY

  setup do
    omit_unless(QuickService::Platform.os == :macos, "launchd is only available on macOS")
    omit_unless(ENV["QUICK_SERVICE_INTEGRATION"] == "1", "set QUICK_SERVICE_INTEGRATION=1 to run")

    @configuration = build_configuration do |config|
      config.domain = "gui/#{Process.uid}"
      config.label_prefix = "quick_service.test.p#{Process.pid}"
      config.service(:sleeper, [RbConfig.ruby, "-e", SCRIPT])
    end
    @service = @configuration.fetch(:sleeper)
    @manager = QuickService::Launchd::Manager.new(@configuration, output: nil)
  end

  teardown do
    @manager&.uninstall(@service)
  end

  test "starts, reloads, restarts and stops a service" do
    @manager.start(@service)
    pid = wait_for { @manager.status(@service).pid }
    wait_for { File.exist?(@service.stdout_path) && File.read(@service.stdout_path).include?("started #{pid}") }

    @manager.reload(@service)
    wait_for { File.exist?(signals_path) && File.read(signals_path) == "HUP\n" }

    @manager.restart(@service)
    new_pid = wait_for { @manager.status(@service).pid }
    assert_not_equal pid, new_pid

    @manager.stop(@service)
    assert_false @manager.status(@service).loaded
  end

  test "enable and disable leave the running process alone" do
    @manager.start(@service)
    pid = wait_for { @manager.status(@service).pid }

    @manager.enable(@service)
    assert_true @manager.status(@service).enabled
    @manager.disable(@service)
    assert_false @manager.status(@service).enabled
    assert_equal pid, @manager.status(@service).pid
  end

  test "starts a service whatever keep_alive and run_at_load are" do
    [true, false].product([true, false]) do |keep_alive, run_at_load|
      @service.assign(keep_alive: keep_alive, run_at_load: run_at_load)
      @manager.start(@service)
      wait_for { @manager.status(@service).running }
      @manager.stop(@service)
    end
  end

  private

  def signals_path
    File.join(@service.working_directory, "signals.txt")
  end

  def wait_for(timeout: 10)
    deadline = Time.now + timeout
    loop do
      value = yield
      return value if value

      flunk "condition not met within #{timeout}s" if Time.now > deadline

      sleep 0.1
    end
  end
end
