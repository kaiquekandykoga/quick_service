# frozen_string_literal: true

module QuickService
  # Adds the quick_service:* Rake tasks to Rails apps.
  class Railtie < Rails::Railtie
    rake_tasks do
      require "quick_service/tasks"
      # Rails can load the tasks more than once, each time into a new Rake
      # application: `bin/rails test`, for one, first loads them into a
      # throwaway one. The require runs only the first time, so define the
      # tasks again for the application loading them now.
      QuickService::Tasks.define
    end
  end
end
