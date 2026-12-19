# frozen_string_literal: true

module QuickService
  # One long-running process of the app, such as a web server or a job worker.
  #
  # Every attribute left unset falls back to a default derived from the
  # configuration the service belongs to.
  class Service
    NAME_FORMAT = /\A[A-Za-z0-9][A-Za-z0-9_.-]*\z/
    OPTIONS = %i[
      command working_directory env label keep_alive run_at_load
      stdout_path stderr_path reload_signal throttle_interval
    ].freeze
    # Commands that `exec` cannot prefix: lists, pipelines, redirections,
    # compound commands and leading variable assignments.
    SHELL_SYNTAX = /[;&|<>(){}`\n]|\A\s*(?:\w+=|!|\[\[|(?:if|for|while|until|case|select|function|exec)\b)/

    attr_reader :name, :configuration
    attr_writer :working_directory, :label, :stdout_path, :stderr_path, :reload_signal
    attr_accessor :command, :keep_alive, :run_at_load, :throttle_interval

    def initialize(name, configuration, **options)
      @name = name.to_s
      @configuration = configuration
      @env = {}
      @keep_alive = true
      @run_at_load = true
      assign(options)
    end

    # Sets several options at once, rejecting unknown ones.
    def assign(options)
      options.each do |key, value|
        unless OPTIONS.include?(key.to_sym)
          raise ConfigurationError, "unknown option #{key.inspect} for service #{name.inspect}"
        end

        public_send(:"#{key}=", value)
      end
      self
    end

    def working_directory
      configuration.expand_path(@working_directory || configuration.root)
    end

    # The launchd label, for example "quick_service.blog.web".
    def label
      @label || "#{configuration.label_prefix}.#{name}"
    end

    def stdout_path
      configuration.expand_path(@stdout_path || File.join(configuration.log_dir, "#{name}.log"))
    end

    def stderr_path
      configuration.expand_path(@stderr_path || File.join(configuration.log_dir, "#{name}.error.log"))
    end

    def reload_signal
      (@reload_signal || "HUP").to_s.upcase.delete_prefix("SIG")
    end

    def env=(value)
      @env = value.to_h.to_h { |key, val| [key.to_s, val.to_s] }
    end

    # The environment of the process: PATH, then the configuration's
    # environment, then the service's own.
    def env
      { "PATH" => configuration.path }.merge(configuration.env, @env)
    end

    # The argv to run. An array runs as is. A string runs through /bin/sh, so
    # it may use shell syntax; a simple command is exec'd, so that it replaces
    # the shell and receives launchd's signals itself.
    def program_arguments
      case command
      when Array then command.map(&:to_s)
      when SHELL_SYNTAX then ["/bin/sh", "-c", command.to_s]
      else ["/bin/sh", "-c", "exec #{command}"]
      end
    end

    def validate!
      raise ConfigurationError, "invalid service name #{name.inspect}" unless NAME_FORMAT.match?(name)
      return unless command.nil? || command.empty?

      raise ConfigurationError, "service #{name.inspect} has no command"
    end
  end
end
