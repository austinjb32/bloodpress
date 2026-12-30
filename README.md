# Bloodpress

[![CI](https://github.com/austinjb32/bloodpress/actions/workflows/ci.yml/badge.svg)](https://github.com/austinjb32/bloodpress/actions/workflows/ci.yml)

Turn HTML into PDFs, images and text from Ruby or Rails, in milliseconds. Bloodpress runs
[Blood Browser](https://github.com/context-dot-dev/blood-browser), so there's no Node, Puppeteer or Chromium to install.
It's an alternative to Grover: see [the speed comparison](#speed) and [how to switch](#switching-from-grover).

> **Experimental.** Bloodpress, [Blood Browser](https://github.com/context-dot-dev/blood-browser) and
> [Blood](https://github.com/anomalyco/blood), the language the browser is written in, are all new and can change
> without notice. Blood and Blood Browser are pre-alpha and haven't had a security audit. Use Bloodpress with HTML you
> trust, check its output against Chrome's for your own templates, and don't use it to log in to sites with real
> passwords.

## Install

Add it to your Gemfile:

```ruby
gem "bloodpress"
```

```bash
bundle install
bin/rails generate bloodpress:install   # adds config/initializers/bloodpress.rb
bin/rails bloodpress:install            # downloads the browser
```

The last command downloads Blood Browser 0.1.12 (about 13 MB) to `~/.cache/bloodpress` and checks it
against a SHA-256 stored in this gem. Outside Rails, run `bundle exec bloodpress install`. Run it on each
server or in your Docker build too, or set `BLOODPRESS_BROWSER_PATH` to a program you already have.

Needs Ruby 3.3+ and an Apple silicon Mac with macOS 15+, or Linux with glibc 2.28+ (x86-64 or Arm).

## Use it in Rails

```ruby
def show
  @invoice = Invoice.find(params[:id])
  respond_to do |format|
    format.html
    format.pdf { render blood_pdf: true, layout: "pdf", filename: "invoice.pdf", pdf: { format: "A4" } }
  end
end
```

`true` uses the action's own template. You can also give a name, such as `"invoices/show"`. It takes `layout`,
`locals`, `assigns`, `filename`, `disposition`, `status` and `pdf` (the options below).

The example needs a layout for PDFs, `app/views/layouts/pdf.html.erb`:

```erb
<!doctype html>
<html>
  <head>
    <meta charset="utf-8">
    <title>Invoice</title>
    <%= blood_pdf_stylesheet_tag "application" %>
  </head>
  <body>
    <%= blood_pdf_image_tag "logo.png", alt: "Acme Traders" %>
    <%= yield %>
  </body>
</html>
```

**Use these two helpers for CSS and images.** They embed the files in the page. With `stylesheet_link_tag`, the browser has to ask your app for the CSS
while your app waits for the PDF. If every Puma thread is making a PDF, they all wait until they time out.

## Use it anywhere

```ruby
document = Bloodpress.new("<h1>Hello</h1>", format: "A4", margin: "10mm")
document.to_pdf              # the PDF as a string
document.to_pdf("hello.pdf") # and saved to a file
document.to_png
document.to_jpeg
document.to_html             # after JavaScript has run
document.to_text
document.to_markdown

Bloodpress.new("https://example.com").to_pdf
```

Don't pass user input as the first argument unless you've checked it: text starting with `https://` is
opened as a web address.

## Options

Pass these to `Bloodpress.new`, to `pdf:` in a controller, or to `config.options` as defaults. Image options are ignored
for PDFs, and PDF options for images. Unknown options raise `Bloodpress::UnsupportedOptionError`.

| For | Options |
|---|---|
| PDF | `format`, `width` with `height`, `margin` (text, or a hash with `top`, `right`, `bottom`, `left`), `landscape`, `page_ranges`, `print_background`, `display_header_footer` |
| Images | `full_page`, `quality`, `clip`, `selector`, `omit_background` |
| Waiting | `wait_until`, `wait_for_selector`, `wait_for_function`, `wait_for_timeout`, `timeout` (milliseconds, 30,000 by default) |
| Page | `viewport`, `device_scale_factor`, `emulate_media`, `execute_script`, `javascript_enabled`, `display_url`, `timezone` |
| Requests | `cookies`, `extra_http_headers`, `user_agent`, `username` with `password` (basic sign-in, for web addresses) |

- **Lengths** for `width`, `height` and `margin` use `px`, `mm`, `cm`, `in` or `pt`. Plain numbers are pixels.
- **`viewport`** is a hash with `width`, `height` and `device_scale_factor`.
- **`emulate_media`** is `"print"` or `"screen"`. PDFs always use print styles, so `"screen"` is only for images and text.
- **`display_url`** is the address that relative links and images start from.
- **`timeout`** can be up to 600,000 (10 minutes).

### Page numbers, headers and footers

Blood Browser ignores Puppeteer's `header_template` and `footer_template`. Use CSS:

```css
@page {
  margin: 20mm;
  @top-left { content: "Acme Traders" }
  @bottom-right { content: "Page " counter(page) " of " counter(pages) }
}
```

## Settings

```ruby
Bloodpress.configure do |config|
  config.options = { format: "A4", print_background: true }
  config.mode = :oneshot    # default :server
  config.workers = 2        # default: CPU cores, up to 4
end
```

- **`mode`**: `:server` keeps one browser running in each Ruby process, so each Puma or Sidekiq process has its own.
  It starts with the first document and stops when Ruby does, even if Ruby is killed. `:oneshot` starts a browser for
  each document, which is slower but uses no memory in between.
- **`workers`**: page processes in `:server` mode. The default is one per CPU core, up to 4.
- **`allow_private_networks`**: lets pages load from localhost and internal addresses. It's off by default;
  the generated initializer turns it on in development and test.
- **`launch_timeout`**: seconds to wait for the browser to start. The default is 10.
- **`install_directory`**: where the browser is installed. The default is `~/.cache/bloodpress`.
- **`executable_path`**: a Blood Browser program to use instead. The default is `BLOODPRESS_BROWSER_PATH`, if it's set.

### PDFs by URL

Optional middleware makes `/invoices/1.pdf` a PDF of `/invoices/1`. In `config/application.rb`:

```ruby
config.middleware.use Bloodpress::Middleware, only: %r{\A/invoices/}
```

Add `formats: [:pdf, :png, :jpeg]` to cover image addresses too, `except:` to leave pages out, and
`options: { format: "A4" }` to set options. Your app handles the request as usual, so sign-in checks still apply.

## Switching from Grover

Most options have the same names. These are different:

| Grover | Bloodpress |
|---|---|
| `Grover.new(html).to_pdf` | `Bloodpress.new(html).to_pdf` |
| `Grover::Middleware` | `Bloodpress::Middleware`, with `only:`, `except:` and `formats:` |
| `header_template`, `footer_template` | CSS page margin boxes, as above |
| `style_tag_options`, `script_tag_options` | Put them in your HTML, or use `execute_script` |
| `emulate_media: "screen"` for PDFs | Not available: PDFs always use print styles |
| Options in `<meta>` tags, cover pages, `launch_args`, remote browsers, `file://` addresses | Not available |

## Errors

All inherit from `Bloodpress::Error`: `InvalidOptionError`, `UnsupportedOptionError`, `BinaryNotFoundError`,
`InstallError`, `LaunchError`, `BlockedError`, `RenderError` and `TimeoutError`.

## Speed

Bloodpress against Grover 2.0 with Chrome 159, on an 8-core Apple silicon Mac:

| | 40-row invoice | 1,000-row report | Invoices per second, 4 threads |
|---|---|---|---|
| **Bloodpress, browser kept open (default)** | **10 ms** | **95 ms** | **565** |
| Bloodpress, new browser each time | 22 ms | 128 ms | 176 |
| Grover, Chrome kept open, `wait_until: "load"` | 532 ms | 741 ms | 3.7 |
| Grover, Chrome kept open | 1,523 ms | 1,599 ms | 2.7 |
| Grover, new Chrome each time (default) | 2,672 ms | 2,036 ms | 0.9 |

Times are medians of 7 and vary with how busy the machine is. Much of Grover's time goes on starting Node for each
document and waiting for the network to go quiet. To run it yourself:

```bash
cd benchmark && bundle install && npm install && bundle exec ruby invoices.rb
```

### Scraping live websites

Time to get the HTML after JavaScript has run. All three found the same content on every page:

| Page | Bloodpress | Grover, Chrome kept open | Grover (default) |
|---|---|---|---|
| [Quotes to Scrape](http://quotes.toscrape.com/js/) | **3.8 s** | 5.7 s | 7.7 s |
| [TodoMVC React](https://todomvc.com/examples/react/dist/) | **2.1 s** | 3.1 s | 3.4 s |
| [JS framework results](https://krausest.github.io/js-framework-benchmark/current.html) | 3.7 s | **2.2 s** | 3.8 s |
| [ECharts examples](https://echarts.apache.org/examples/en/index.html) | **2.5 s** | 3.4 s | 7.3 s |
| [Chart.js sample](https://www.chartjs.org/docs/latest/samples/bar/vertical.html) | **2.7 s** | 3.7 s | 8.3 s |
| [react.dev](https://react.dev/) | **0.9 s** | 1.3 s | 3.7 s |
| [Excalidraw](https://excalidraw.com/) | **1.8 s** | 2.6 s | 3.0 s |

Medians of 5. Most of this is the network and the websites themselves, so results vary a lot between runs. Use the
invoice numbers above to compare the tools. Run it with `ROUNDS=5 bundle exec ruby scraping.rb`, and please don't run it
often: these are other people's websites.

## Safety

- The browser listens on 127.0.0.1 only and needs a random token.
- It doesn't get your app's environment variables, and document contents don't appear in the process list.
- HTML you pass in can't read files on the machine. The specs check this.

## When to use it

Bloodpress suits invoices, reports, tickets and other pages your own app makes, especially when you make a lot of them
or don't want Node and Chrome on your servers.

Choose [Grover](https://github.com/Studiosity/grover) or another Chrome-based tool when:

- you need something stable and proven in production
- the HTML comes from people you don't trust
- the output has to match Chrome exactly
- you run on Windows, an Intel Mac, or an older processor. On Linux, Blood Browser needs AVX2 (x86-64) or
  Armv8.2 with dot-product instructions (Arm).

## Use it with AI agents

Coding agents may not know this gem yet. Paste this into your app's `AGENTS.md` or `CLAUDE.md`:

```markdown
## PDFs: use Bloodpress

This app makes PDFs with the `bloodpress` gem, not Grover, Puppeteer or Chrome.
Docs: https://github.com/austinjb32/bloodpress

- Setup: `bundle install`, `bin/rails generate bloodpress:install`, then `bin/rails bloodpress:install` to download
  the browser. Run the last one in Docker builds and on servers too.
- In a controller: `format.pdf { render blood_pdf: true, layout: "pdf", filename: "invoice.pdf", pdf: { format: "A4" } }`
- Anywhere else: `Bloodpress.new(html, format: "A4", margin: "10mm").to_pdf`
- In PDF layouts, use `blood_pdf_stylesheet_tag` and `blood_pdf_image_tag`. The normal Rails tags can make every Puma
  thread wait on another.
- Headers, footers and page numbers use CSS `@page` margin boxes. `header_template` and `footer_template` don't work.
- PDFs always use print styles. Unknown options raise an error, so check the README instead of guessing.
- Only pass HTML you trust. Never pass unchecked user input: text starting with `https://` is opened as a web address.
- After changing a template, make the PDF and look at it. The output can differ from Chrome's.
```

Agents working on Bloodpress itself should read [AGENTS.md](AGENTS.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Please report security problems privately, as [SECURITY.md](SECURITY.md) explains.

Bloodpress is released under the MIT license. It isn't an official Blood Browser project: Blood Browser is made by
Context.dev, also under the MIT license.
