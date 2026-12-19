# frozen_string_literal: true

require "test_helper"
require "rake"

class RailtieTest < Test::Unit::TestCase
  # Stands in for Rails::Railtie, which keeps the rake_tasks blocks for
  # Rails.application.load_tasks to run.
  class FakeRailtie
    def self.rake_tasks(&block)
      (@rake_tasks ||= []) << block
    end

    def self.load_tasks
      @rake_tasks.each(&:call)
    end
  end

  setup do
    omit "Rails is loaded" if defined?(Rails)
    Object.const_set(:Rails, Module.new)
    Rails.const_set(:Railtie, FakeRailtie)
    load File.expand_path("../../lib/quick_service/railtie.rb", __dir__)
  end

  teardown do
    QuickService.send(:remove_const, :Railtie) if QuickService.const_defined?(:Railtie, false)
    Object.send(:remove_const, :Rails) if defined?(Rails)
  end

  # `bin/rails test` loads the tasks into a throwaway Rake application before
  # the app loads them again into its own.
  test "defines the tasks each time Rails loads them into a new Rake application" do
    2.times do |time|
      Rake.with_application do
        QuickService::Railtie.load_tasks

        assert_true Rake::Task.task_defined?("quick_service:start"), "missing on load #{time + 1}"
      end
    end
  end
end
