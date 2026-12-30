# frozen_string_literal: true

require_relative "support"

ROUNDS = Integer(ENV.fetch("ROUNDS", "7"))
THREADS = 4
STYLE = "<!doctype html><meta charset=utf-8><style>body{font:12px Arial}table{width:100%;border-collapse:collapse}" \
        "td{border:1px solid;padding:4px}</style>"

def page(rows)
  body = Array.new(rows) { |i| "<tr><td>#{i + 1}<td>Sample item #{i + 1}<td>8471<td>₹#{1000 + i}.00</tr>" }.join
  "#{STYLE}<h1>Sample invoice</h1><table>#{body}</table>"
end

def bloodpress(mode, html)
  Bloodpress.configure { |config| config.mode = mode } unless Bloodpress.configuration.mode == mode
  Bloodpress.new(html, format: "A4").to_pdf
end

with_chrome do |endpoint|
  setups = {
    "Bloodpress, browser kept open (default)" => ->(html) { bloodpress(:server, html) },
    "Bloodpress, new browser each time" => ->(html) { bloodpress(:oneshot, html) },
    "Grover, Chrome kept open, no idle wait" => lambda { |html|
      Grover.new(html, format: "A4", browser_ws_endpoint: endpoint, wait_until: "load").to_pdf
    },
    "Grover, Chrome kept open" => ->(html) { Grover.new(html, format: "A4", browser_ws_endpoint: endpoint).to_pdf },
    "Grover, new Chrome each time (default)" => lambda { |html|
      Grover.new(html, format: "A4", executable_path: CHROME).to_pdf
    }
  }

  { "40-row invoice" => page(40), "1,000-row report" => page(1000) }.each do |name, html|
    puts "\n#{name}, median of #{ROUNDS}"
    setups.each do |label, convert|
      convert.call(html)
      times = Array.new(ROUNDS) { seconds { convert.call(html) } }
      puts format("  %-42<label>s %8.1<ms>f ms", label:, ms: median(times) * 1000)
    end
  end

  puts "\n40-row invoices on #{THREADS} threads"
  setups.each do |label, convert|
    html = page(40)
    count = label.start_with?("Grover") ? 8 : 200
    convert.call(html)
    work = Queue.new(Array.new(count, html)).close
    time = seconds do
      Array.new(THREADS) do
        Thread.new do
          while (item = work.pop) do convert.call(item) end
        end
      end.each(&:join)
    end
    puts format("  %-42<label>s %8.1<rate>f per second", label:, rate: count / time)
  end
end
