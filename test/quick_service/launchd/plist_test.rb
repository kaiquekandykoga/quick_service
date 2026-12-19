# frozen_string_literal: true

require "test_helper"

class PlistTest < Test::Unit::TestCase
  setup do
    @configuration = build_configuration
  end

  test "describes the service" do
    service = @configuration.service(:web, "bin/rails server", throttle_interval: 5)
    plist = QuickService::Launchd::Plist.new(service).to_h

    assert_equal "quick_service.blog.web", plist["Label"]
    assert_equal ["/bin/sh", "-c", "exec bin/rails server"], plist["ProgramArguments"]
    assert_equal @configuration.root, plist["WorkingDirectory"]
    assert_equal({ "PATH" => "/usr/bin:/bin" }, plist["EnvironmentVariables"])
    assert_true plist["RunAtLoad"]
    assert_true plist["KeepAlive"]
    assert_equal 5, plist["ThrottleInterval"]
  end

  test "renders XML and escapes it" do
    service = @configuration.service(:web, "bin/rails server > /dev/null && echo 'ok'", keep_alive: false)
    xml = QuickService::Launchd::Plist.new(service).to_xml

    assert_match(/\A<\?xml version="1.0" encoding="UTF-8"\?>/, xml)
    assert_include xml, "<string>bin/rails server &gt; /dev/null &amp;&amp; echo &apos;ok&apos;</string>"
    assert_include xml, "<key>KeepAlive</key>\n\t<false/>"
    assert_not_include xml, "ThrottleInterval"
  end

  test "is valid according to plutil" do
    omit_unless(File.executable?("/usr/bin/plutil"), "plutil is only available on macOS")
    service = @configuration.service(:web, "bin/rails server & <stuff>", env: { "A" => "\"quoted\"" })
    path = File.join(tmpdir, "web.plist")
    File.write(path, QuickService::Launchd::Plist.new(service).to_xml)

    assert_true system("/usr/bin/plutil", "-lint", "-s", path)
  end
end
