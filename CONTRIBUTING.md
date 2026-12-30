# Contributing

Bug reports, ideas and pull requests are welcome. For a large change, please open an issue first so we can agree
on the approach before you spend time on it.

## Set up

You need Ruby 3.3+ and a machine Blood Browser supports (see the README).

```bash
bundle install
bundle exec exe/bloodpress install   # downloads the browser
bundle exec rake                     # lint and tests
```

Other checks that run on every pull request:

```bash
COVERAGE=1 bundle exec rspec                             # coverage limits
export RAILS_VERSION=7.2                                 # another Rails version
bundle update rails && bundle exec rspec
bundle exec bundle-audit check --update                  # known security problems
gem build bloodpress.gemspec --strict
```

## From a bug report to a fix

1. Reproduce it with `script/reproduce.rb`.
2. Try the same HTML with the browser alone: `$(bundle exec bloodpress path) pdf --html '<p>x' -o x.pdf example.com`.
   If it fails there too, the problem belongs to
   [Blood Browser](https://github.com/context-dot-dev/blood-browser/issues).
3. Add an example to `spec/regressions_spec.rb`, tagged with the issue number, and see it fail.
4. Fix it, and see the example pass.

## Tests

- Tests use the real browser. Please don't replace it with a mock.
- Tests don't use the internet. `Site` in `spec/support/site.rb` is a small local website for them.
- Use made-up data only.

## Comments

Document classes and public methods, and let the rest of the code speak for itself. Reasons that aren't
obvious from the code go here:

- **HTML is sent over HTTP, never saved to a file.** A page opened from a `file://` address can read other local
  files. Command-line arguments would show document contents in the process list.
- **`display_url` becomes a `<base>` tag.** The browser refuses private addresses in its own `url` field, even when the
  page loads nothing from them.
- **`settle_ms` matches the timeout when a page is waited for.** The browser otherwise stops waiting after 5 seconds and
  returns the unfinished page without an error.
- **The browser gets only a few environment variables,** because the app's often hold secrets.
- **A small shell process watches the browser in `:server` mode.** It stops the browser when Ruby's end of a pipe
  closes, which happens even after `kill -9`.
- **The view helpers embed assets.** Fetching them from the app can leave every Puma thread waiting for another.
- **Only assets with a digest in their name are cached,** because their content can't change.

## Speed

`benchmark/invoices.rb` compares Bloodpress with Grover on local pages, and `benchmark/scraping.rb` on live websites.
Please include before and after numbers from `invoices.rb` with changes to `server.rb`, `pool.rb` or `document.rb`.

## Updating Blood Browser

Change `BROWSER_VERSION` in `lib/bloodpress/version.rb` and all three SHA-256 values in `lib/bloodpress/installer.rb`
together, taking the values from that release's `SHA256SUMS`. Only maintainers merge these, after checking the release themselves.

By contributing, you agree that your work is released under the MIT license.
