# Working on Bloodpress

Instructions for coding agents changing this repository. To use the gem in an app, read [README.md](README.md) instead.
[CONTRIBUTING.md](CONTRIBUTING.md) has the full guide and the reasons behind the design. Read it before changing
how the browser is started or how documents reach it.

## Commands

```bash
bundle install
bundle exec exe/bloodpress install    # downloads the browser
bundle exec rake                      # lint and tests
bundle exec rspec spec/rails_spec.rb  # one file
COVERAGE=1 bundle exec rspec          # coverage limits
```

## Where things are

- `lib/bloodpress/document.rb`: the public `to_pdf`, `to_png` and other methods
- `lib/bloodpress/options.rb`: turns options into Blood Browser's request fields
- `lib/bloodpress/server.rb`, `pool.rb`: start, reuse and stop the browser
- `lib/bloodpress/renderer.rb`, `view_helper.rb`, `assets.rb`, `middleware.rb`, `railtie.rb`: Rails and Rack
- `lib/bloodpress/installer.rb`: downloads the browser and checks its SHA-256

## Rules

- Tests use the real browser. Don't replace it with a mock.
- Tests don't use the internet. Use `Site` in `spec/support/site.rb`.
- For a bug, first add a failing example to `spec/regressions_spec.rb`, then fix it.
- Send HTML over HTTP. Never save it to a file for the browser or pass it as a command-line argument.
- Don't pass the app's environment variables to the browser.
- Don't add a fallback to Grover or Chrome.
- Don't change `BROWSER_VERSION` or the SHA-256 values unless a maintainer asks.
- Comment classes and public methods only.
- Use made-up data in tests, examples and pictures.
- Update README.md and CHANGELOG.md when people using the gem will notice the change.
- Include before and after numbers from `benchmark/invoices.rb` when changing `server.rb`, `pool.rb` or `document.rb`.
