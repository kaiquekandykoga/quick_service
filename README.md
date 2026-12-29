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

## Example

In a Rails app, declare the services in `config/quick_service.yml`:

```yaml
env:
  RAILS_ENV: production

services:
  web:
    command: bin/rails server -p 3000
  worker:
    command: bundle exec sidekiq
```

Then start them, and have them start again at every login:

```sh
rake quick_service:start
rake quick_service:enable
```

For an app without Rails, [declare them in the `Rakefile`](doc/USAGE.md#other-ruby-apps).

## Documentation

- [Usage](doc/USAGE.md): a practical guide to declaring, running and
  troubleshooting services.
- [Reference](doc/REFERENCE.md): every setting, option, task, class and error,
  and how it works on macOS.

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
