# frozen_string_literal: true

require "test_helper"

class PlatformTest < Test::Unit::TestCase
  test "detects the operating system" do
    assert_equal :macos, QuickService::Platform.os("darwin25")
    assert_equal :linux, QuickService::Platform.os("linux-gnu")
    assert_equal :windows, QuickService::Platform.os("mingw32")
    assert_equal :unknown, QuickService::Platform.os("plan9")
  end

  test "uses launchd on macOS" do
    assert_equal QuickService::Launchd::Manager, QuickService::Platform.manager_class("darwin25")
  end

  test "rejects other operating systems" do
    error = assert_raise(QuickService::UnsupportedPlatformError) do
      QuickService::Platform.manager_class("linux-gnu")
    end
    assert_match(/macOS/, error.message)
  end
end
