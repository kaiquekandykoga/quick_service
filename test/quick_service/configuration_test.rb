# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Test::Unit::TestCase
  setup do
    @configuration = build_configuration
  end

  test "derives the app name and label prefix from the root" do
    @configuration.root = File.join(tmpdir, "My Blog")

    assert_equal "My Blog", @configuration.app_name
    assert_equal "quick_service.my_blog", @configuration.label_prefix
  end

  test "defaults to the current user's GUI domain and LaunchAgents" do
    configuration = QuickService::Configuration.new

    assert_equal "gui/#{Process.uid}", configuration.domain
    assert_equal File.join(Dir.home, "Library", "LaunchAgents"), configuration.launch_agents_dir
    assert_equal Dir.pwd, configuration.root
  end

  test "declares services with a block" do
    @configuration.service(:worker) do |service|
      service.command = "bundle exec sidekiq"
      service.keep_alive = false
    end

    assert_false @configuration.fetch(:worker).keep_alive
  end

  test "updates a service declared twice" do
    @configuration.service(:web, "bin/rails server")
    @configuration.service(:web, "bin/rails server -p 4000")

    assert_equal 1, @configuration.services.size
    assert_equal "bin/rails server -p 4000", @configuration.fetch("web").command
  end

  test "selects named services, or all of them" do
    @configuration.service(:web, "bin/rails server")
    @configuration.service(:worker, "bundle exec sidekiq")

    assert_equal %w[web worker], @configuration.select([]).map(&:name)
    assert_equal %w[worker], @configuration.select(["worker"]).map(&:name)
  end

  test "raises on unknown services" do
    @configuration.service(:web, "bin/rails server")

    error = assert_raise(QuickService::UnknownServiceError) { @configuration.fetch(:mailer) }
    assert_match(/configured: web/, error.message)
  end

  test "loads settings and services from YAML with ERB" do
    path = write_config(<<~YAML)
      app_name: blog
      env:
        RAILS_ENV: production
      services:
        web:
          command: bin/rails server -p <%= 1000 + 2000 %>
        worker:
          command: bundle exec sidekiq
          reload_signal: TSTP
          keep_alive: false
    YAML

    @configuration.load_file(path)

    assert_equal "bin/rails server -p 3000", @configuration.fetch(:web).command
    assert_equal "TSTP", @configuration.fetch(:worker).reload_signal
    assert_false @configuration.fetch(:worker).keep_alive
    assert_equal "production", @configuration.fetch(:web).env["RAILS_ENV"]
  end

  test "rejects unknown settings in YAML" do
    path = write_config("colour: blue\n")

    error = assert_raise(QuickService::ConfigurationError) { @configuration.load_file(path) }
    assert_match(/colour/, error.message)
  end

  test "rejects invalid YAML" do
    path = write_config("services: [\n")

    assert_raise(QuickService::ConfigurationError) { @configuration.load_file(path) }
  end

  test "loads the default file when no service is declared" do
    write_config("services:\n  web:\n    command: bin/rails server\n")

    assert_equal ["web"], @configuration.load_default_file.services.map(&:name)
  end

  test "does not load the default file when services are declared in Ruby" do
    write_config("services:\n  web:\n    command: bin/rails server\n")
    @configuration.service(:worker, "bundle exec sidekiq")

    assert_equal ["worker"], @configuration.load_default_file.services.map(&:name)
  end

  test "raises when no service is configured anywhere" do
    assert_raise(QuickService::ConfigurationError) { @configuration.load_default_file }
  end

  private

  def write_config(contents)
    path = @configuration.config_file
    FileUtils.mkdir_p(File.dirname(path))
    File.write(path, contents)
    path
  end
end
