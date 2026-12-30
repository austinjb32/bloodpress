# frozen_string_literal: true

require_relative "assets"

module Bloodpress
  class Railtie < Rails::Railtie
    rake_tasks { load File.expand_path("../tasks/bloodpress.rake", __dir__) }

    initializer "bloodpress.rails" do
      ActiveSupport.on_load(:action_controller) do
        require_relative "renderer"
        Renderer.register
      end
      ActiveSupport.on_load(:action_view) do
        require_relative "view_helper"
        include ViewHelper
      end
    end
  end
end
