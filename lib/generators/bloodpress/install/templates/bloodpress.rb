# frozen_string_literal: true

Bloodpress.configure do |config|
  # Defaults for every document.
  config.options = { format: "A4", margin: "10mm", print_background: true }

  # :server keeps a browser running in each Ruby process. :oneshot starts one
  # for each document, which is slower but uses no memory in between.
  config.mode = :server

  # Lets pages load your own CSS and images from localhost. Outside development
  # this would also let a page's HTML reach your internal network.
  config.allow_private_networks = Rails.env.local?
end
