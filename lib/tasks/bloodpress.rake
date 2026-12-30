# frozen_string_literal: true

namespace :bloodpress do
  desc "Download the pinned Blood Browser program and check its SHA-256"
  task install: :environment do
    puts "Blood Browser #{Bloodpress::BROWSER_VERSION}: #{Bloodpress::Installer.new.install}"
  end
end
