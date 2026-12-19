# frozen_string_literal: true

require "test_helper"

# Rake keeps task descriptions only when asked to, as `rake -T` does.
require "rake"
Rake::TaskManager.record_task_metadata = true
require "quick_service/tasks"

# Records the actions invoked through Rake instead of running them.
module RunRecorder
  attr_accessor :recorded

  def run(action, names, **options)
    return super unless recorded

    recorded << [action, names]
  end
end
QuickService::Tasks.singleton_class.prepend(RunRecorder)

class TasksTest < Test::Unit::TestCase
  setup do
    @configuration = build_configuration do |config|
      config.service(:web, "bin/rails server")
      config.service(:worker, "bundle exec sidekiq")
    end
    @launchd = FakeLaunchd.new
    @output = StringIO.new
  end

  test "defines a task per action" do
    QuickService::Tasks::ACTIONS.each_key do |action|
      task = Rake::Task["quick_service:#{action}"]

      assert_not_nil task.comment, "quick_service:#{action} has no description"
    end
  end

  test "defining the tasks twice does not duplicate their actions" do
    QuickService::Tasks.define

    assert_equal 1, Rake::Task["quick_service:start"].actions.size
  end

  test "acts on every service by default" do
    run_task(:start, [])

    assert_equal %w[quick_service.blog.web quick_service.blog.worker], @launchd.jobs.keys
  end

  test "acts on the named services only" do
    run_task(:start, ["worker"])

    assert_equal %w[quick_service.blog.worker], @launchd.jobs.keys
  end

  test "aborts with a message on errors" do
    error = assert_raise(SystemExit) do
      capture_stderr { run_task(:start, ["mailer"]) }
    end
    assert_false error.success?
  end

  test "passes task arguments as service names" do
    QuickService::Tasks.recorded = []
    Rake::Task["quick_service:restart"].reenable
    Rake::Task["quick_service:restart"].invoke("web", "worker")

    assert_equal [[:restart, %w[web worker]]], QuickService::Tasks.recorded
  ensure
    QuickService::Tasks.recorded = nil
  end

  private

  def run_task(action, names)
    QuickService::Tasks.run(action, names, configuration: @configuration, runner: @launchd, output: @output)
  end

  def capture_stderr
    original = $stderr
    $stderr = StringIO.new
    yield
  ensure
    $stderr = original
  end
end
