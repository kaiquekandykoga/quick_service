# Usage

A practical guide to Quick Service, from declaring the first service to running
it at login. For every setting, option, task and class, see the
[reference](REFERENCE.md).

- [Ruby on Rails](#ruby-on-rails)
- [Other Ruby apps](#other-ruby-apps)
- [Starting and stopping](#starting-and-stopping)
- [Starting at login](#starting-at-login)
- [Applying changes](#applying-changes)
- [Reloading without a restart](#reloading-without-a-restart)
- [Writing commands](#writing-commands)
- [Environment variables](#environment-variables)
- [Logs](#logs)
- [Removing a service](#removing-a-service)
- [Troubleshooting](#troubleshooting)
- [Using it from Ruby](#using-it-from-ruby)

## Ruby on Rails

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

To declare them in Ruby instead, use the `Rakefile`, as below but without the
`require`. An initializer does not work, because the tasks do not load the
Rails environment.

## Other Ruby apps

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

When no service is declared in Ruby, the tasks read `config/quick_service.yml`.

## Starting and stopping

```sh
rake quick_service:start
rake quick_service:status
rake quick_service:stop
```

Each task acts on every service, or only on the ones named in brackets. Quote
the task name in zsh:

```sh
rake "quick_service:start[web,worker]"
```

A started service keeps running after you close the terminal, and is restarted
whenever it exits. Set `keep_alive` to `false` for a process that may finish.

## Starting at login

Starting a service and enabling it are separate, as in systemctl. A service that
is only started does not come back after you log out. To have it start at every
login, and also now:

```sh
rake quick_service:enable
rake quick_service:start
```

`rake quick_service:disable` undoes the first, and leaves the service running.

## Applying changes

After changing the configuration, restart the services:

```sh
rake "quick_service:restart[web]"
```

`start` is not enough for a service that is already loaded, as it keeps running
with the configuration it was loaded with.

## Reloading without a restart

Some apps reload when they get a signal. `rake quick_service:reload` sends it to
the services, `HUP` unless `reload_signal` tells another:

```yaml
services:
  web:
    command: bundle exec puma -C config/puma.rb
    reload_signal: USR1
```

The process keeps its environment and command, so it does not pick up changes to
the Quick Service configuration.

## Writing commands

A simple string command is `exec`'d by the shell, so the service process itself
receives signals from launchd. A command using shell syntax (`&&`, pipes,
redirections, loops, leading `VAR=value`) runs under the shell as is. To get
signals to your process in that case, use an array, which runs without a shell:

```yaml
services:
  web:
    command: ["bin/rails", "server", "-p", "3000"]
```

or a script that ends with `exec`:

```sh
#!/bin/sh
bin/rails db:migrate
exec bin/rails server -p 3000
```

## Environment variables

launchd does not pass on the variables of your shell, so declare the ones that
the services need, for all of them or for one:

```yaml
env:
  RAILS_ENV: production

services:
  worker:
    command: bundle exec sidekiq
    env:
      QUEUE: default
```

`PATH` is the exception: it is copied from the shell that runs the task, which
keeps rbenv, asdf, mise or chruby working. If it changes, restart the services
from a shell that has the new one.

The variables are written as plain text to the plist of the service, so prefer
to keep secrets elsewhere, such as in Rails credentials.

## Logs

The output of a service goes to `log/<service>.log`, and its errors to
`log/<service>.error.log`:

```sh
tail -f log/web.log log/web.error.log
```

Change the directory with `log_dir`, or the files of one service with
`stdout_path` and `stderr_path`. Quick Service does not rotate them.

## Removing a service

Uninstall a service before removing it from the configuration, as the tasks only
know the services that are there:

```sh
rake "quick_service:uninstall[worker]"
```

Do the same before changing what its label is made of: its name, `label`,
`label_prefix`, `app_name`, or the name of the app's directory.

## Troubleshooting

`rake quick_service:status` tells whether a service is running, and the last
exit code of one that is not:

```
web (quick_service.blog.web): running (pid 4242), enabled
worker (quick_service.blog.worker): loaded, not running (last exit code 1), disabled
```

When a service does not stay up, look at its error log first. To see all that
launchd knows about it:

```sh
launchctl print gui/$(id -u)/quick_service.<app>.<service>
```

## Using it from Ruby

The tasks are a thin layer over a manager, which you can use directly:

```ruby
require "quick_service"

QuickService.configure do |config|
  config.service :web, "bin/rails server -p 3000"
end

web = QuickService.configuration.fetch(:web)

QuickService.manager.start(web)
QuickService.manager.status(web).running # => true
```

The reference has [all that the manager does](REFERENCE.md#the-manager).
