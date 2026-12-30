# frozen_string_literal: true

require_relative "bloodpress/version"
require_relative "bloodpress/errors"
require_relative "bloodpress/configuration"
require_relative "bloodpress/server"
require_relative "bloodpress/pool"
require_relative "bloodpress/options"
require_relative "bloodpress/document"
require_relative "bloodpress/middleware"

#
# Bloodpress interface for converting HTML to PDFs, images and text
#
module Bloodpress
  autoload :Installer, File.expand_path("bloodpress/installer", __dir__)

  LOCK = Mutex.new
  private_constant :LOCK

  class << self
    #
    # @see Document#initialize
    # @return [Document]
    #
    def new(...) = Document.new(...)

    def configuration
      @configuration ||= Configuration.new
    end

    #
    # Change settings. A running browser stops, and starts again with them
    #
    # @yieldparam [Configuration] configuration
    #
    def configure
      yield configuration
      shutdown
    end

    def pool
      LOCK.synchronize { @pool ||= Pool.new(configuration) }
    end

    #
    # Stop the running browser. It starts again when needed
    #
    def shutdown
      @pool&.stop
    end

    def reset!
      shutdown
      @pool = nil
      @configuration = nil
    end
  end

  at_exit { shutdown }
end

require_relative "bloodpress/railtie" if defined?(Rails::Railtie)
