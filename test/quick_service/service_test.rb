# frozen_string_literal: true

require "test_helper"

class ServiceTest < Test::Unit::TestCase
  setup do
    @configuration = build_configuration
  end

  test "derives defaults from the configuration" do
    service = @configuration.service(:web, "bin/rails server")
    root = @configuration.root

    assert_equal "quick_service.blog.web", service.label
    assert_equal root, service.working_directory
    assert_equal File.join(root, "log", "web.log"), service.stdout_path
    assert_equal File.join(root, "log", "web.error.log"), service.stderr_path
    assert_equal "HUP", service.reload_signal
    assert_true service.keep_alive
    assert_true service.run_at_load
  end

  test "runs a string command through the shell" do
    service = @configuration.service(:web, "bin/rails server -p 3000")

    assert_equal ["/bin/sh", "-c", "exec bin/rails server -p 3000"], service.program_arguments
  end

  test "runs commands using shell syntax through the shell without exec" do
    [
      "while true; do date; sleep 1; done",
      "bin/setup && bin/rails server",
      "bin/rails server > log/out.log",
      "RAILS_ENV=production bin/rails server",
      "exec bin/rails server",
      "if true\nthen bin/rails server\nfi"
    ].each do |command|
      service = @configuration.service(:web, command)

      assert_equal ["/bin/sh", "-c", command], service.program_arguments, command
    end
  end

  test "execs simple commands that use variables or quotes" do
    service = @configuration.service(:web, %(bin/rails server -p "$PORT"))

    assert_equal ["/bin/sh", "-c", %(exec bin/rails server -p "$PORT")], service.program_arguments
  end

  test "runs an array command as is" do
    service = @configuration.service(:web, ["bin/rails", "server", "-p", 3000])

    assert_equal ["bin/rails", "server", "-p", "3000"], service.program_arguments
  end

  test "merges PATH, the shared environment and its own environment" do
    @configuration.env = { RAILS_ENV: "production", PORT: 3000 }
    service = @configuration.service(:web, "bin/rails server", env: { "PORT" => 4000 })

    assert_equal({ "PATH" => "/usr/bin:/bin", "RAILS_ENV" => "production", "PORT" => "4000" }, service.env)
  end

  test "resolves relative paths against the root" do
    service = @configuration.service(:web, "bin/rails server", working_directory: "web", stdout_path: "tmp/out.log")

    assert_equal File.join(@configuration.root, "web"), service.working_directory
    assert_equal File.join(@configuration.root, "tmp", "out.log"), service.stdout_path
  end

  test "normalizes the reload signal" do
    service = @configuration.service(:worker, "bundle exec sidekiq", reload_signal: "sigtstp")

    assert_equal "TSTP", service.reload_signal
  end

  test "accepts a custom label" do
    service = @configuration.service(:web, "bin/rails server", label: "com.example.web")

    assert_equal "com.example.web", service.label
  end

  test "rejects unknown options" do
    error = assert_raise(QuickService::ConfigurationError) do
      @configuration.service(:web, "bin/rails server", commnd: "typo")
    end
    assert_match(/commnd/, error.message)
  end

  test "requires a command" do
    assert_raise(QuickService::ConfigurationError) { @configuration.service(:web) }
  end

  test "rejects names that cannot be part of a label" do
    assert_raise(QuickService::ConfigurationError) { @configuration.service("web server", "x") }
    assert_raise(QuickService::ConfigurationError) { @configuration.service("../web", "x") }
  end
end
