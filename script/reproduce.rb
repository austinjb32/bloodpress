# frozen_string_literal: true

require "bloodpress"

HTML = <<~PAGE
  <h1>Sample invoice</h1>
PAGE
OPTIONS = { format: "A4" }.freeze

puts "bloodpress #{Bloodpress::VERSION}, browser #{Bloodpress::BROWSER_VERSION}"
puts "#{RUBY_DESCRIPTION}, #{Gem::Platform.local}"

%i[oneshot server].each do |mode|
  Bloodpress.configure { |config| config.mode = mode }
  data = Bloodpress.new(HTML, OPTIONS).to_pdf("reproduce-#{mode}.pdf")
  puts "#{mode}: wrote reproduce-#{mode}.pdf (#{data.bytesize} bytes)"
rescue Bloodpress::Error => e
  puts "#{mode}: #{e.class}: #{e.message}"
end
