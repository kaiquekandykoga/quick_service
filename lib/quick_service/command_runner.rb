# frozen_string_literal: true

require "open3"

module QuickService
  # Runs external commands. Replace it with a test double to avoid touching
  # the real service manager.
  class CommandRunner
    # The outcome of a command.
    Result = Data.define(:command, :output, :exit_status) do
      def success?
        exit_status.zero?
      end
    end

    def call(*command)
      output, status = Open3.capture2e(*command)
      Result.new(command: command, output: output, exit_status: status.exitstatus || 1)
    end
  end
end
