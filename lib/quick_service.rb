# frozen_string_literal: true

require_relative "quick_service/version"
require_relative "quick_service/errors"
require_relative "quick_service/command_runner"
require_relative "quick_service/service"
require_relative "quick_service/configuration"
require_relative "quick_service/launchd/plist"
require_relative "quick_service/launchd/launchctl"
require_relative "quick_service/launchd/manager"
require_relative "quick_service/platform"
require_relative "quick_service/railtie" if defined?(Rails::Railtie)

# Quick Service runs the processes of a Ruby or Ruby on Rails app as services
# of the operating system's native service manager (launchd on macOS).
#
#   QuickService.configure do |config|
#     config.service :web, "bin/rails server -p 3000"
#     config.service :worker, "bundle exec sidekiq"
#   end
#
#   QuickService.manager.start(QuickService.configuration.fetch(:web))
module QuickService
  class << self
    # The global configuration, used by the Rake tasks.
    def configuration
      @configuration ||= Configuration.new
    end

    # Yields the global configuration so services can be declared.
    def configure
      yield configuration
      configuration
    end

    # Discards the global configuration. Mostly useful in tests.
    def reset_configuration!
      @configuration = nil
    end

    # The service manager for the current platform.
    def manager(configuration = self.configuration, **)
      Platform.manager_class.new(configuration, **)
    end
  end
end
