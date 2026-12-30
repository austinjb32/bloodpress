# frozen_string_literal: true

require_relative "lib/bloodpress/version"

Gem::Specification.new do |spec|
  spec.name = "bloodpress"
  spec.version = Bloodpress::VERSION
  spec.authors = ["Austin Jacob"]
  spec.summary = "Turn HTML into PDFs, images and text with Blood Browser"
  spec.description = "Fast PDFs, images and text from HTML, for Ruby and Rails. No Node, Puppeteer or Chromium needed."
  spec.homepage = "https://github.com/austinjb32/bloodpress"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3"
  spec.metadata = {
    "allowed_push_host" => "https://rubygems.org",
    "bug_tracker_uri" => "#{spec.homepage}/issues",
    "changelog_uri" => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true",
    "source_code_uri" => spec.homepage
  }
  spec.files = Dir["lib/**/*", "exe/*", "README.md", "CHANGELOG.md", "LICENSE.txt"].select { |f| File.file?(f) }
  spec.bindir = "exe"
  spec.executables = ["bloodpress"]
  spec.require_paths = ["lib"]
end
