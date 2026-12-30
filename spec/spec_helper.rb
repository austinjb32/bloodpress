# frozen_string_literal: true

if ENV["COVERAGE"]
  require "simplecov"
  SimpleCov.start do
    enable_coverage :branch
    add_filter "/spec/"
    minimum_coverage line: 95, branch: 80
  end
end

require "bloodpress"
require "pdf/reader"
require "stringio"
require "tmpdir"
Dir[File.join(__dir__, "support/*.rb")].each { |file| require file }

module PdfHelpers
  def pdf_reader(data) = PDF::Reader.new(StringIO.new(data))
  def pdf_text(data) = pdf_reader(data).pages.map(&:text).join("\n")
  def page_size(data) = pdf_reader(data).pages.first.attributes[:MediaBox].last(2).map(&:round)
end

RSpec.configure do |config|
  config.include PdfHelpers
  config.disable_monkey_patching!
  config.order = :random
  config.before { Bloodpress.reset! }
  config.after(:suite) { Bloodpress.reset! }
  config.before(:suite) do
    Bloodpress.configuration.executable
  rescue Bloodpress::BinaryNotFoundError
    abort "The specs need the browser. Run: bundle exec exe/bloodpress install"
  end
end
