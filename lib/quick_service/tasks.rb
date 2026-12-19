# frozen_string_literal: true

require "rake"
require "quick_service"

module QuickService
  # Defines the quick_service:* Rake tasks. Each task acts on every configured
  # service, or only on the ones named as arguments:
  #
  #   rake quick_service:start
  #   rake "quick_service:restart[web,worker]"
  module Tasks
    ACTIONS = {
      start: "Start services",
      stop: "Stop services",
      restart: "Restart services, applying configuration changes",
      reload: "Send services their reload signal (HUP by default)",
      enable: "Start services automatically at login",
      disable: "Stop starting services automatically at login",
      status: "Show the status of services",
      uninstall: "Stop services and remove their launchd plists"
    }.freeze

    class << self
      include Rake::DSL

      def define
        return if Rake::Task.task_defined?("quick_service:start")

        namespace :quick_service do
          ACTIONS.each do |action, description|
            desc "#{description} (all, or the ones named: quick_service:#{action}[web,worker])"
            task(action) { |_task, args| run(action, args.extras) }
          end
        end
      end

      def run(action, names, configuration: QuickService.configuration, **manager_options)
        services = configuration.load_default_file.select(names)
        manager = QuickService.manager(configuration, **manager_options)
        services.each { |service| manager.public_send(action, service) }
      rescue QuickService::Error => e
        abort "quick_service: #{e.message}"
      end
    end
  end
end

QuickService::Tasks.define
