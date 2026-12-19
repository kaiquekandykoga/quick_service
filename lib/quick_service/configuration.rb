# frozen_string_literal: true

require "erb"
require "yaml"

module QuickService
  # The services of an app and the settings they share.
  #
  # Declare services in Ruby:
  #
  #   QuickService.configure do |config|
  #     config.env = { "RAILS_ENV" => "production" }
  #     config.service :web, "bin/rails server -p 3000"
  #     config.service :worker do |service|
  #       service.command = "bundle exec sidekiq"
  #       service.reload_signal = "TSTP"
  #     end
  #   end
  #
  # or in config/quick_service.yml (see #load_file).
  class Configuration
    DEFAULT_FILE = File.join("config", "quick_service.yml")
    SETTINGS = %i[root app_name label_prefix log_dir env path domain launch_agents_dir state_dir].freeze

    attr_writer :root, :app_name, :label_prefix, :log_dir, :path, :domain,
                :launch_agents_dir, :state_dir, :config_file

    def initialize
      @services = {}
      @env = {}
    end

    # The app's directory. Defaults to Rails.root in a Rails app, otherwise to
    # the current directory.
    def root
      File.expand_path(@root || rails_root || Dir.pwd)
    end

    # The app's name, used in service labels. Defaults to the root's basename.
    def app_name
      @app_name || File.basename(root)
    end

    def label_prefix
      @label_prefix || "quick_service.#{app_name.downcase.gsub(/[^a-z0-9_-]+/, "_")}"
    end

    def log_dir
      expand_path(@log_dir || "log")
    end

    # PATH for the services. launchd starts processes with a minimal PATH, so
    # the PATH of the shell running the task is used, which keeps version
    # managers such as rbenv, asdf or mise working.
    def path
      @path || ENV.fetch("PATH", "/usr/bin:/bin:/usr/sbin:/sbin")
    end

    # Environment variables shared by every service.
    attr_reader :env

    def env=(value)
      @env = value.to_h.to_h { |key, val| [key.to_s, val.to_s] }
    end

    # The launchd domain of the services: the logged-in user's GUI session.
    def domain
      @domain || "gui/#{Process.uid}"
    end

    # Where the plists of enabled services live; launchd loads them at login.
    def launch_agents_dir
      @launch_agents_dir || File.join(Dir.home, "Library", "LaunchAgents")
    end

    # Where the plists of services that are not enabled live.
    def state_dir
      @state_dir || File.join(Dir.home, "Library", "Application Support", "QuickService")
    end

    def config_file
      expand_path(@config_file || DEFAULT_FILE)
    end

    # Declares a service, or updates the one with the same name.
    def service(name, command = nil, **options)
      service = @services[name.to_s] ||= Service.new(name, self)
      service.command = command if command
      service.assign(options)
      yield service if block_given?
      service.validate!
      service
    end

    def services
      @services.values
    end

    def fetch(name)
      @services.fetch(name.to_s) do
        raise UnknownServiceError,
              "unknown service #{name.to_s.inspect} (configured: #{@services.keys.join(", ")})"
      end
    end

    # The named services, or all of them when no name is given.
    def select(names = [])
      names = Array(names).compact.map(&:to_s).reject(&:empty?)
      names.empty? ? services : names.map { |name| fetch(name) }
    end

    # Loads settings and services from a YAML file, which may use ERB:
    #
    #   app_name: blog
    #   env:
    #     RAILS_ENV: production
    #   services:
    #     web:
    #       command: bin/rails server -p 3000
    #     worker:
    #       command: bundle exec sidekiq
    #       reload_signal: TSTP
    def load_file(file = config_file)
      data = YAML.safe_load(ERB.new(File.read(file)).result, aliases: true) || {}
      raise ConfigurationError, "#{file} must contain a mapping" unless data.is_a?(Hash)

      apply(data, file)
      self
    rescue Psych::SyntaxError => e
      raise ConfigurationError, "invalid YAML in #{file}: #{e.message}"
    end

    # Loads the default file when no service has been declared in Ruby.
    def load_default_file
      load_file if services.empty? && File.exist?(config_file)
      raise ConfigurationError, "no services configured: add them to #{config_file}" if services.empty?

      self
    end

    def expand_path(path)
      File.expand_path(path.to_s, root)
    end

    private

    def apply(data, file)
      services = data.delete("services") || {}
      data.each do |key, value|
        raise ConfigurationError, "unknown setting #{key.inspect} in #{file}" unless SETTINGS.include?(key.to_sym)

        public_send(:"#{key}=", value)
      end
      apply_services(services, file)
    end

    def apply_services(services, file)
      raise ConfigurationError, "services in #{file} must be a mapping" unless services.is_a?(Hash)

      services.each do |name, options|
        raise ConfigurationError, "service #{name.inspect} in #{file} must be a mapping" unless options.is_a?(Hash)

        service(name, **options.transform_keys(&:to_sym))
      end
    end

    def rails_root
      Rails.root&.to_s if defined?(Rails) && Rails.respond_to?(:root)
    end
  end
end
