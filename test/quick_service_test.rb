# frozen_string_literal: true

require "test_helper"

class QuickServiceTest < Test::Unit::TestCase
  test "has a version number" do
    assert_match(/\A\d+\.\d+\.\d+/, QuickService::VERSION)
  end

  test "configure yields the global configuration" do
    QuickService.configure { |config| config.service(:web, "bin/rails server") }

    assert_equal ["web"], QuickService.configuration.services.map(&:name)
  end

  test "reset_configuration! discards the configuration" do
    configuration = QuickService.configuration
    QuickService.reset_configuration!

    assert_not_same configuration, QuickService.configuration
  end

  test "manager builds the launchd manager on macOS" do
    omit_unless(QuickService::Platform.os == :macos, "macOS only")

    assert_instance_of QuickService::Launchd::Manager, QuickService.manager(build_configuration)
  end
end
