# frozen_string_literal: true

require "test_helper"

class ManagerTest < Test::Unit::TestCase
  setup do
    @configuration = build_configuration { |config| config.service(:web, "bin/rails server") }
    @service = @configuration.fetch(:web)
    @launchd = FakeLaunchd.new
    @output = StringIO.new
    @manager = QuickService::Launchd::Manager.new(@configuration, runner: @launchd, output: @output, timeout: 0.3)
    @label = "quick_service.blog.web"
  end

  test "start bootstraps a stopped service from the state directory" do
    @manager.start(@service)

    staged = File.join(@configuration.state_dir, "#{@label}.plist")
    assert_true File.exist?(staged)
    assert_false @manager.enabled?(@service)
    assert_equal %w[print enable bootstrap], @launchd.subcommands
    assert_equal ["/bin/launchctl", "bootstrap", "gui/501", staged], @launchd.calls.last
    assert_true Dir.exist?(File.join(@configuration.root, "log"))
    assert_match(/started web/, @output.string)
  end

  test "start bootstraps an enabled service from LaunchAgents" do
    @manager.enable(@service)
    @manager.start(@service)

    assert_equal ["/bin/launchctl", "bootstrap", "gui/501", @manager.agent_path(@service)], @launchd.calls.last
  end

  test "start kickstarts a service that launchd does not run on load" do
    @service.assign(keep_alive: false, run_at_load: false)
    @manager.start(@service)

    assert_equal %w[print enable bootstrap kickstart], @launchd.subcommands
    assert_true @launchd.jobs[@label].running
  end

  test "start does not kickstart a service that launchd runs on load" do
    [{ keep_alive: true, run_at_load: false }, { keep_alive: false, run_at_load: true }].each do |options|
      @service.assign(options)
      @launchd.jobs.clear
      @launchd.calls.clear
      @manager.start(@service)

      assert_equal %w[print enable bootstrap], @launchd.subcommands
      assert_true @launchd.jobs[@label].running
    end
  end

  test "start leaves a running service alone" do
    @launchd.load(@label)
    @manager.start(@service)

    assert_equal %w[print], @launchd.subcommands
    assert_match(/already running/, @output.string)
  end

  test "start kickstarts a loaded service that is not running" do
    @launchd.load(@label, running: false)
    @manager.start(@service)

    assert_equal %w[print kickstart], @launchd.subcommands
  end

  test "stop boots the service out and waits for it" do
    @launchd.load(@label)
    @manager.stop(@service)

    assert_equal %w[print bootout print], @launchd.subcommands
    assert_false @launchd.jobs.key?(@label)
    assert_match(/stopped web/, @output.string)
  end

  test "stop does nothing when the service is not running" do
    @manager.stop(@service)

    assert_equal %w[print], @launchd.subcommands
    assert_match(/not running/, @output.string)
  end

  test "stop times out when the service does not go away" do
    @launchd.load(@label)
    @launchd.define_singleton_method(:handle_bootout) { |_target| ["", 0] }

    assert_raise(QuickService::TimeoutError) { @manager.stop(@service) }
  end

  test "restart stops and starts with a fresh plist" do
    @launchd.load(@label)
    old_pid = @launchd.jobs[@label].pid
    @manager.restart(@service)

    assert_equal %w[print bootout print print enable bootstrap], @launchd.subcommands
    assert_not_equal old_pid, @launchd.jobs[@label].pid
  end

  test "reload sends the reload signal" do
    @service.reload_signal = "USR2"
    @launchd.load(@label)
    @manager.reload(@service)

    assert_equal ["/bin/launchctl", "kill", "USR2", "gui/501/#{@label}"], @launchd.calls.last
    assert_match(/sent SIGUSR2 to web \(pid 101\)/, @output.string)
  end

  test "reload fails when the service is not running" do
    assert_raise(QuickService::Error) { @manager.reload(@service) }
  end

  test "enable moves the plist to LaunchAgents without starting" do
    @manager.start(@service)
    @launchd.calls.clear
    @manager.enable(@service)

    assert_true @manager.enabled?(@service)
    assert_true File.exist?(@manager.agent_path(@service))
    assert_false File.exist?(@manager.staged_path(@service))
    assert_equal %w[enable], @launchd.subcommands
  end

  test "disable moves the plist out of LaunchAgents without stopping" do
    @manager.enable(@service)
    @launchd.load(@label)
    @launchd.calls.clear
    @manager.disable(@service)

    assert_false @manager.enabled?(@service)
    assert_true File.exist?(@manager.staged_path(@service))
    assert_empty @launchd.calls
    assert_true @launchd.jobs.key?(@label)
  end

  test "status reports a running, enabled service" do
    @manager.enable(@service)
    @launchd.load(@label)
    @output.truncate(0)
    @output.rewind
    status = @manager.status(@service)

    assert_true status.running
    assert_true status.enabled
    assert_equal "web (#{@label}): running (pid 101), enabled\n", @output.string
  end

  test "status reports a stopped, disabled service" do
    status = @manager.status(@service)

    assert_false status.loaded
    assert_equal "web (#{@label}): stopped, disabled\n", @output.string
  end

  test "status reports a loaded service that is not running" do
    @launchd.load(@label, running: false)
    @manager.status(@service)

    assert_match(/loaded, not running \(last exit code 0\)/, @output.string)
  end

  test "uninstall stops the service and removes its plists" do
    @manager.enable(@service)
    @manager.start(@service)
    @manager.uninstall(@service)

    assert_false File.exist?(@manager.agent_path(@service))
    assert_false File.exist?(@manager.staged_path(@service))
    assert_false @launchd.jobs.key?(@label)
  end
end
