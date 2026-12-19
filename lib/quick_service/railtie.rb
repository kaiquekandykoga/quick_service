# frozen_string_literal: true

module QuickService
  # Adds the quick_service:* Rake tasks to Rails apps.
  class Railtie < Rails::Railtie
    rake_tasks do
      require "quick_service/tasks"
    end
  end
end
