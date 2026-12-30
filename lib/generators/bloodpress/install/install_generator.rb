# frozen_string_literal: true

require "rails/generators/base"

module Bloodpress
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)
      desc "Adds config/initializers/bloodpress.rb"

      def copy_initializer
        template "bloodpress.rb", "config/initializers/bloodpress.rb"
      end

      def show_next_step
        say "Next, download the browser: bin/rails bloodpress:install"
      end
    end
  end
end
