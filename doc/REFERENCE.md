# Reference

The settings, tasks and classes that an app can use. What is not here is
internal, and may change. For a guide with examples, see [usage](USAGE.md).

- [Settings](#settings)
- [Service options](#service-options)
- [The configuration file](#the-configuration-file)
- [Rake tasks](#rake-tasks)
- [How it works on macOS](#how-it-works-on-macos)
- [QuickService](#quickservice)
- [QuickService::Configuration](#quickserviceconfiguration)
- [The manager](#the-manager)
- [Errors](#errors)

## Settings

Shared by all services. Set them at the top level of the configuration file, or
on the object that `QuickService.configure` yields.

| Setting             | Default                                         | Description                                               |
| ------------------- | ----------------------------------------------- | --------------------------------------------------------- |
| `root`              | `Rails.root`, or the current directory          | The app's directory. Relative paths are resolved from it. |
| `app_name`          | the root's directory name                       | Used in labels.                                           |
| `label_prefix`      | `quick_service.<app_name>`                      | Services are labeled `<label_prefix>.<service>`.          |
| `log_dir`           | `log`                                           | Where service output goes.                                |
| `env`               | `{}`                                            | Environment variables for every service.                  |
| `path`              | the `PATH` of the shell running the task        | The `PATH` of the services.                               |
| `domain`            | `gui/<uid>`                                     | The launchd domain, by default of the logged-in user.     |
| `launch_agents_dir` | `~/Library/LaunchAgents`                        | Where the plists of enabled services live.                |
| `state_dir`         | `~/Library/Application Support/QuickService`    | Where the plists of the other services live.              |
| `config_file`       | `config/quick_service.yml`                      | The file the tasks read. Can only be set in Ruby.         |

In the default `label_prefix`, the app name is in lowercase, and what is not a
letter, a digit, `_` or `-` becomes `_`.

Give `launch_agents_dir` and `state_dir` as absolute paths: they are not
resolved from `root`, and `~` is not expanded.

## Service options

| Option              | Default                         | Description                                             |
| ------------------- | ------------------------------- | ------------------------------------------------------- |
| `command`           | (required)                      | A string run by `/bin/sh`, or an array run as is.       |
| `working_directory` | `root`                          | Where the command runs.                                 |
| `env`               | `{}`                            | Merged over the shared `env`.                           |
| `stdout_path`       | `<log_dir>/<service>.log`       | Where the standard output goes.                         |
| `stderr_path`       | `<log_dir>/<service>.error.log` | Where the standard error goes.                          |
| `reload_signal`     | `HUP`                           | Sent by `quick_service:reload`. `SIGHUP` works too.     |
| `keep_alive`        | `true`                          | Restart the process whenever it exits.                  |
| `run_at_load`       | `true`                          | Start the process as soon as launchd loads the service. |
| `throttle_interval` | launchd's default (10)          | Minimum seconds between restarts.                       |
| `label`             | `<label_prefix>.<service>`      | The name of the service in launchd.                     |

**Names.** The name of a service has letters, digits, `_`, `.` and `-`, and
starts with a letter or a digit.

**Commands.** A string without shell syntax runs as `/bin/sh -c "exec <command>"`,
so that the process replaces the shell and gets the signals itself. One with
shell syntax runs without the `exec`.

**Environment.** The process gets `PATH`, then the shared `env`, then its own
`env`, each merged over the previous one.

**Loading.** launchd also starts a service with `keep_alive` when it loads it,
whatever `run_at_load` is. With both `false`, the service runs only when
`quick_service:start` or `quick_service:restart` starts it, and not at login,
even when it is enabled.

## The configuration file

A YAML mapping, which may use ERB and aliases. The settings are at the top level,
and `services` maps the name of each service to its options:

```yaml
app_name: blog
log_dir: log/services
env:
  RAILS_ENV: production

services:
  web:
    command: bin/rails server -p <%= ENV.fetch("PORT", 3000) %>
```

The tasks read it only when no service was declared in Ruby. Settings and options
that do not exist raise `ConfigurationError`.

## Rake tasks

Each task acts on every service, or only on the ones named in brackets, as in
`rake "quick_service:start[web,worker]"`.

| Task                      | Description                                                            |
| ------------------------- | ---------------------------------------------------------------------- |
| `quick_service:start`     | Start services that are not running.                                   |
| `quick_service:stop`      | Stop services.                                                         |
| `quick_service:restart`   | Stop and start services, applying configuration changes.               |
| `quick_service:reload`    | Send services their `reload_signal`, for apps that reload on a signal. |
| `quick_service:enable`    | Start services automatically at login. Does not start them now.        |
| `quick_service:disable`   | Stop starting services at login. Does not stop them now.               |
| `quick_service:status`    | Show whether services are running and enabled.                         |
| `quick_service:uninstall` | Stop services and remove their launchd plists.                         |

- The services are handled one at a time, in the order in which they were named
  or declared.
- An [error](#errors) of the gem is printed, and the task exits with status 1. The
  services that come after the one that failed are not handled.
- `restart` also starts a service that is not running. `reload` fails for it.

In Rails, a Railtie defines the tasks. Elsewhere, `require "quick_service/tasks"`
does.

## How it works on macOS

Each service is a launchd user agent of the logged-in user, driven with
`launchctl bootstrap`, `bootout`, `kickstart` and `kill` in the `gui/<uid>`
domain.

- The plist of an **enabled** service lives in `~/Library/LaunchAgents`, so
  launchd starts it when you log in.
- The plist of a service that is **not enabled** lives in
  `~/Library/Application Support/QuickService`, so it runs only when started.
- `restart` reboots the service from a freshly written plist, so changes to the
  configuration take effect.
- `start`, `enable` and `disable` write the plist too, but launchd does not read
  it again while the service is loaded.

## QuickService

### `QuickService.configure { |config| ... }`

Yields the global [configuration](#quickserviceconfiguration), which the tasks
use, and returns it.

### `QuickService.configuration`

Returns the global configuration.

### `QuickService.reset_configuration!`

Discards the global configuration. Mostly useful in tests.

### `QuickService.manager(configuration = QuickService.configuration, **options)`

Returns [the manager](#the-manager) for the current operating system. Raises
`UnsupportedPlatformError` when there is none.

| Option     | Default             | Description                                                |
| ---------- | ------------------- | ---------------------------------------------------------- |
| `runner:`  | runs the command    | Runs `launchctl`. Replace it with a test double in tests.  |
| `output:`  | `$stdout`           | Where the messages go. `nil` for none.                     |
| `timeout:` | `30`                | How many seconds to wait for a service to stop.            |

A runner has a `call(*command)` method that returns a
`QuickService::CommandRunner::Result`, with `command`, `output` and
`exit_status`.

## QuickService::Configuration

It has a reader and a writer for each of the [settings](#settings), and these
methods:

### `config.service(name, command = nil, **options) { |service| ... }`

Declares a service, or updates the one with the same name, and returns it. The
[options](#service-options) can be given as keywords, or set on the service in
the block.

Raises `ConfigurationError` when the name is not valid, an option does not exist,
or there is no command.

### `config.services`

Returns all services, as an array.

### `config.fetch(name)`

Returns the service with this name. Raises `UnknownServiceError` when there is
none.

### `config.select(names = [])`

Returns the services with these names, or all of them when no name is given.
Raises `UnknownServiceError` for a name that does not exist.

### `config.load_file(file = config.config_file)`

Loads a [configuration file](#the-configuration-file), and returns the
configuration. Raises `ConfigurationError` when the file is not valid.

### `config.load_default_file`

Loads `config_file`, unless a service was already declared. Raises
`ConfigurationError` when there is still no service after that. The tasks call it.

## The manager

What `QuickService.manager` returns. Each method gets a service, as from
`config.fetch`, and prints what it did.

| Method               | Description                                                           |
| -------------------- | --------------------------------------------------------------------- |
| `start(service)`     | Starts it, unless it is running.                                      |
| `stop(service)`      | Stops it, and waits until it is unloaded.                             |
| `restart(service)`   | Stops and starts it, with the current configuration.                  |
| `reload(service)`    | Sends its `reload_signal`. Raises `Error` when it is not running.     |
| `enable(service)`    | Makes it start at login.                                              |
| `disable(service)`   | Makes it not start at login.                                          |
| `status(service)`    | Prints its status, and returns it as below.                           |
| `uninstall(service)` | Stops it and removes its plist.                                       |
| `enabled?(service)`  | Whether it starts at login. Prints nothing.                           |

What `status` returns has these attributes:

| Attribute        | Type             | Description                                             |
| ---------------- | ---------------- | ------------------------------------------------------- |
| `service`        | `Service`        | The service.                                            |
| `loaded`         | `true`, `false`  | Whether launchd has it loaded.                          |
| `running`        | `true`, `false`  | Whether its process is running.                         |
| `pid`            | `Integer`, `nil` | The id of its process.                                  |
| `enabled`        | `true`, `false`  | Whether it starts at login.                             |
| `last_exit_code` | `String`, `nil`  | The last exit code, as launchd reports it.              |

## Errors

All are in the `QuickService` module, and inherit from `QuickService::Error`,
which is a `StandardError`.

| Error                      | Raised when                                                         |
| -------------------------- | ------------------------------------------------------------------- |
| `ConfigurationError`       | The configuration is missing or not valid.                          |
| `UnknownServiceError`      | A service name is not configured.                                   |
| `UnsupportedPlatformError` | The operating system is not supported.                              |
| `CommandError`             | `launchctl` fails. Has `command`, `exit_status` and `output`.       |
| `TimeoutError`             | A service does not stop in time.                                    |
