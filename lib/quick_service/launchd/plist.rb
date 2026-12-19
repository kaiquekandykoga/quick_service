# frozen_string_literal: true

module QuickService
  module Launchd
    # The launchd property list (plist) describing a service.
    class Plist
      HEADER = <<~XML
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
      XML
      ESCAPES = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;", "'" => "&apos;" }.freeze

      def initialize(service)
        @service = service
      end

      def to_h
        plist = {
          "Label" => @service.label,
          "ProgramArguments" => @service.program_arguments,
          "WorkingDirectory" => @service.working_directory,
          "EnvironmentVariables" => @service.env,
          "RunAtLoad" => @service.run_at_load ? true : false,
          "KeepAlive" => @service.keep_alive ? true : false,
          "StandardOutPath" => @service.stdout_path,
          "StandardErrorPath" => @service.stderr_path
        }
        plist["ThrottleInterval"] = Integer(@service.throttle_interval) if @service.throttle_interval
        plist
      end

      def to_xml
        "#{HEADER}<plist version=\"1.0\">\n#{serialize(to_h, 0)}</plist>\n"
      end
      alias to_s to_xml

      private

      def serialize(value, depth)
        indent = "\t" * depth
        case value
        when Hash then serialize_hash(value, depth)
        when Array then serialize_array(value, depth)
        when true, false then "#{indent}<#{value}/>\n"
        when Integer then "#{indent}<integer>#{value}</integer>\n"
        else "#{indent}<string>#{escape(value.to_s)}</string>\n"
        end
      end

      def serialize_hash(hash, depth)
        indent = "\t" * depth
        entries = hash.map do |key, value|
          "#{indent}\t<key>#{escape(key.to_s)}</key>\n#{serialize(value, depth + 1)}"
        end
        "#{indent}<dict>\n#{entries.join}#{indent}</dict>\n"
      end

      def serialize_array(array, depth)
        indent = "\t" * depth
        "#{indent}<array>\n#{array.map { |item| serialize(item, depth + 1) }.join}#{indent}</array>\n"
      end

      def escape(text)
        text.gsub(/[&<>"']/, ESCAPES)
      end
    end
  end
end
