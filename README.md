# Quick Service

[![Gem Version](https://badge.fury.io/rb/quick_service.svg)](https://rubygems.org/gems/quick_service)
[![Release](https://github.com/kaiquekandykoga/quick_service/actions/workflows/release.yml/badge.svg)](https://github.com/kaiquekandykoga/quick_service/actions/workflows/release.yml)

Quick Service runs the processes of a Ruby or Ruby on Rails app (web servers,
job workers, schedulers, anything long-running) as services of the operating
system's own service manager, and controls them with Rake tasks:

```sh
rake quick_service:start
rake quick_service:status
rake "quick_service:restart[web]"
```

macOS (launchd) is supported. Other operating systems may follow.

## Installation

Add the gem to your app's Gemfile:

```sh
bundle add quick_service
```

## Configuration

### Ruby on Rails

The Rake tasks are added automatically. Declare your services in
`config/quick_service.yml` (the file may use ERB):

```yaml
env:
  RAILS_ENV: production

services:
  web:
    command: bin/rails server -p 3000
  worker:
    command: bundle exec sidekiq
    reload_signal: TSTP
```

### Other Ruby apps

Load the tasks and declare the services in your `Rakefile`:

```ruby
require "quick_service/tasks"

QuickService.configure do |config|
  config.service :web, "bundle exec puma -C config/puma.rb"
  config.service :worker do |service|
    service.command = "bundle exec ruby worker.rb"
    service.env = { "QUEUE" => "default" }
  end
end
```

Without a `QuickService.configure` block, the tasks read `config/quick_service.yml`.

### Settings

| Setting             | Default                                      |                                                        |
| ------------------- | -------------------------------------------- | ------------------------------------------------------ |
| `root`              | `Rails.root`, or the current directory       | The app's directory. Relative paths are resolved from it. |
| `app_name`          | the root's directory name                    | Used in labels.                                        |
| `label_prefix`      | `quick_service.<app_name>`                   | Services are labeled `<label_prefix>.<service>`.       |
| `log_dir`           | `log`                                        | Where service output goes.                             |
| `env`               | `{}`                                         | Environment variables for every service.               |
| `path`              | the `PATH` of the shell running the task     | Keeps rbenv, asdf, mise or chruby working.             |
| `domain`            | `gui/<uid>`                                  | The launchd domain of the logged-in user.              |

### Service options

| Option              | Default                     |                                                         |
| ------------------- | --------------------------- | ------------------------------------------------------- |
| `command`           | (required)                  | A string run by `/bin/sh`, or an array run as is.       |
| `working_directory` | `root`                      |                                                         |
| `env`               | `{}`                        | Merged over the shared `env`.                           |
| `stdout_path`       | `log/<service>.log`         |                                                         |
| `stderr_path`       | `log/<service>.error.log`   |                                                         |
| `reload_signal`     | `HUP`                       | Sent by `quick_service:reload`.                         |
| `keep_alive`        | `true`                      | Restart the process whenever it exits.                  |
| `run_at_load`       | `true`                      | Start the process as soon as launchd loads the service. |
| `throttle_interval` | launchd's default (10)      | Minimum seconds between restarts.                       |
| `label`             | `<label_prefix>.<service>`  |                                                         |

A simple string command is `exec`'d by the shell, so the service process itself
receives signals from launchd. A command using shell syntax (`&&`, pipes,
redirections, loops, leading `VAR=value`) runs under the shell as is; to get
signals to your process in that case, use an array or a script that ends with
`exec`.

## Rake tasks

Each task acts on every service, or only on the ones named in brackets. Quote
the task name in zsh: `rake "quick_service:start[web,worker]"`.

| Task                       |                                                                     |
| -------------------------- | ------------------------------------------------------------------- |
| `quick_service:start`      | Start services that are not running.                                |
| `quick_service:stop`       | Stop services.                                                      |
| `quick_service:restart`    | Stop and start services, applying configuration changes.            |
| `quick_service:reload`     | Send services their `reload_signal`, for apps that reload on a signal. |
| `quick_service:enable`     | Start services automatically at login. Does not start them now.     |
| `quick_service:disable`    | Stop starting services at login. Does not stop them now.            |
| `quick_service:status`     | Show whether services are running and enabled.                      |
| `quick_service:uninstall`  | Stop services and remove their launchd plists.                      |

## How it works on macOS

Each service is a launchd user agent of the logged-in user, driven with
`launchctl bootstrap`, `bootout`, `kickstart` and `kill` in the `gui/<uid>` domain.

- The plist of an **enabled** service lives in `~/Library/LaunchAgents`, so
  launchd starts it when you log in.
- The plist of a service that is **not enabled** lives in
  `~/Library/Application Support/QuickService`, so it runs only when started.
- `restart` reboots the service from a freshly written plist, so changes to the
  configuration take effect; `start` writes the plist too.

Inspect a service with `launchctl print gui/$(id -u)/quick_service.<app>.<service>`.

## Development

```sh
bin/setup        # install dependencies
bundle exec rake # run the tests and RuboCop
bin/console      # an interactive prompt with the gem loaded
```

The tests use [test-unit](https://test-unit.github.io/). The launchd
integration test loads real jobs into your session, so it only runs on demand:

```sh
QUICK_SERVICE_INTEGRATION=1 bundle exec ruby -Ilib -Itest test/integration/launchd_test.rb
```

## Releasing

Every merge to `master` runs CI and then publishes the gem to RubyGems.org if
the version in `lib/quick_service/version.rb` is not published yet. To release,
bump the version, update `CHANGELOG.md` and merge. The workflow tags the
release (`vX.Y.Z`) and pushes the gem using
[trusted publishing](https://guides.rubygems.org/trusted-publishing/), so no
API key is stored in GitHub.

## Contributing

Bug reports and pull requests are welcome at
https://github.com/kaiquekandykoga/quick_service.

## License

Released under the [BSD 3-Clause License](LICENSE.txt).
