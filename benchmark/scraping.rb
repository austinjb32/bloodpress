# frozen_string_literal: true

require_relative "support"

ROUNDS = Integer(ENV.fetch("ROUNDS", "3"))
PAUSE = 0.5

Page = Data.define(:name, :url, :selector, :marker)
PAGES = [
  Page.new("Quotes to Scrape", "http://quotes.toscrape.com/js/", ".quote", /class="quote"/),
  Page.new("TodoMVC React", "https://todomvc.com/examples/react/dist/", ".new-todo", /class="new-todo"/),
  Page.new("JS framework results", "https://krausest.github.io/js-framework-benchmark/current.html", "td", /<td/),
  Page.new("ECharts examples", "https://echarts.apache.org/examples/en/index.html", ".example-link", /example-link/),
  Page.new("Chart.js sample", "https://www.chartjs.org/docs/latest/samples/bar/vertical.html", "canvas", /<canvas/),
  Page.new("react.dev", "https://react.dev/", "h1", /<h[1-3]/),
  Page.new("Excalidraw", "https://excalidraw.com/", "canvas", /<canvas/)
].freeze

with_chrome do |endpoint|
  scrapers = {
    "Bloodpress" => ->(url, options) { Bloodpress.new(url, **options).to_html },
    "Grover, Chrome kept open" => lambda { |url, options|
      Grover.new(url, browser_ws_endpoint: endpoint, **options).to_html
    },
    "Grover (default)" => ->(url, options) { Grover.new(url, executable_path: CHROME, **options).to_html }
  }

  puts "HTML after JavaScript, median of #{ROUNDS} (items found, HTML size)"
  PAGES.each do |page|
    options = { wait_until: "load", wait_for_selector: page.selector, timeout: 30_000 }
    results = Hash.new { |hash, label| hash[label] = [] }
    ROUNDS.times do
      scrapers.to_a.shuffle.each do |label, scrape|
        html = nil
        time = seconds { html = scrape.call(page.url, options) }
        results[label] << [time, html.scan(page.marker).size, html.bytesize]
      rescue StandardError => e
        results[label] << [Float::INFINITY, 0, 0]
        warn "  #{label} failed: #{e.class}: #{e.message.lines.first}"
      ensure
        sleep PAUSE
      end
    end

    puts "\n#{page.name}"
    scrapers.each_key do |label|
      times, items, sizes = results[label].transpose
      puts format("  %-26<label>s %6.2<time>f s   %5<items>s items  %5<size>d KB",
                  label:, time: median(times), items: items.minmax.uniq.join("-"), size: median(sizes) / 1024)
    end
  end
end
