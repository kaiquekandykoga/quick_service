# frozen_string_literal: true

module QuickService
  # Base class of every error raised by Quick Service.
  class Error < StandardError; end

  # Raised when the configuration is missing or invalid.
  class ConfigurationError < Error; end

  # Raised when a service name is not configured.
  class UnknownServiceError < Error; end

  # Raised on an operating system Quick Service does not support yet.
  class UnsupportedPlatformError < Error; end

  # Raised when the service manager reports a failure.
  class CommandError < Error
    attr_reader :command, :exit_status, :output

    def initialize(command:, exit_status:, output:)
      @command = command
      @exit_status = exit_status
      @output = output
      details = output.to_s.strip
      message = "`#{command.join(" ")}` failed with exit status #{exit_status}"
      super(details.empty? ? message : "#{message}: #{details}")
    end
  end

  # Raised when a service does not reach the expected state in time.
  class TimeoutError < Error; end
end
