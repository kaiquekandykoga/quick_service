# Changelog

All notable changes to this project are documented in this file. The format is
based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this
project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.1.2] - 2026-12-29

### Changed

- The documentation moved from the README to `doc/USAGE.md` and
  `doc/REFERENCE.md`, which are part of the gem.

### Fixed

- `quick_service:start` and `quick_service:restart` loaded a service with both
  `keep_alive` and `run_at_load` set to `false`, but did not run it.

## [0.1.1] - 2026-12-19

### Fixed

- The Rake tasks were missing in Rails apps when Rails loaded the tasks more
  than once, as `bin/rails test` does.

## [0.1.0] - 2026-12-19

### Added

- launchd (macOS) support: services run as user agents of the logged-in user.
- Rake tasks `quick_service:start`, `stop`, `restart`, `reload`, `enable`,
  `disable`, `status` and `uninstall`.
- Configuration in Ruby (`QuickService.configure`) or in `config/quick_service.yml`.
- Rails integration through a Railtie.
