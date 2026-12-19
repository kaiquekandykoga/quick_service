# frozen_string_literal: true

require "rbconfig"

module QuickService
  # Picks the service manager of the operating system.
  module Platform
    module_function

    def os(host_os = RbConfig::CONFIG["host_os"])
      case host_os
      when /darwin/ then :macos
      when /linux/ then :linux
      when /mswin|mingw|cygwin/ then :windows
      else :unknown
      end
    end

    def manager_class(host_os = RbConfig::CONFIG["host_os"])
      case os(host_os)
      when :macos then Launchd::Manager
      else
        raise UnsupportedPlatformError, "Quick Service supports macOS (launchd) only; this is #{host_os}"
      end
    end
  end
end
