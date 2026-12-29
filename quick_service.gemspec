# frozen_string_literal: true

require_relative "lib/quick_service/version"

Gem::Specification.new do |spec|
  spec.name = "quick_service"
  spec.version = QuickService::VERSION
  spec.authors = ["Kaíque Kandy Koga"]

  spec.summary = "Run Ruby and Ruby on Rails processes as native OS services."
  spec.description = <<~DESCRIPTION
    Quick Service turns the processes of a Ruby or Ruby on Rails app (web servers,
    job workers, schedulers) into services managed by the operating system's own
    service manager, controlled through Rake tasks: start, stop, restart, reload,
    enable, disable and status. macOS (launchd) is supported.
  DESCRIPTION
  spec.homepage = "https://github.com/kaiquekandykoga/quick_service"
  spec.license = "BSD-3-Clause"
  spec.required_ruby_version = ">= 3.3"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "#{spec.homepage}/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "#{spec.homepage}/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["lib/**/*.rb", "doc/*.md", "LICENSE.txt", "README.md", "CHANGELOG.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "rake", ">= 12.0"
end
