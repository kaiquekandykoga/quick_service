# frozen_string_literal: true

require "test_helper"

class LaunchctlTest < Test::Unit::TestCase
  setup do
    @launchd = FakeLaunchd.new
    @launchctl = QuickService::Launchd::Launchctl.new(domain: "gui/501", runner: @launchd)
  end

  test "targets services in its domain" do
    @launchd.load("quick_service.blog.web")
    @launchctl.kickstart("quick_service.blog.web", kill: true)
    @launchctl.kill("HUP", "quick_service.blog.web")
    @launchctl.bootout("quick_service.blog.web")

    assert_equal [
      ["/bin/launchctl", "kickstart", "-k", "gui/501/quick_service.blog.web"],
      ["/bin/launchctl", "kill", "HUP", "gui/501/quick_service.blog.web"],
      ["/bin/launchctl", "bootout", "gui/501/quick_service.blog.web"]
    ], @launchd.calls
  end

  test "parses the state of a loaded service" do
    @launchd.load("quick_service.blog.web")
    info = @launchctl.info("quick_service.blog.web")

    assert_true info.running?
    assert_equal 101, info.pid
    assert_equal "0", info.last_exit_code
  end

  test "reports services that are not loaded" do
    assert_nil @launchctl.info("quick_service.blog.web")
    assert_false @launchctl.loaded?("quick_service.blog.web")
  end

  test "raises with launchctl's output when a command fails" do
    error = assert_raise(QuickService::CommandError) { @launchctl.bootout("quick_service.blog.web") }

    assert_equal 3, error.exit_status
    assert_match(%r{bootout gui/501/quick_service.blog.web.*No such process}, error.message)
  end
end
