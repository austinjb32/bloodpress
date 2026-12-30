# frozen_string_literal: true

require "etc"

module Bloodpress
  #
  # Configuration of the browser and of the default options for documents
  #
  class Configuration
    MODES = %i[server oneshot].freeze
    MAX_DEFAULT_WORKERS = 4

    attr_accessor :options, :executable_path, :install_directory, :allow_private_networks, :workers,
                  :launch_timeout
    attr_reader :mode

    def initialize
      @options = {}
      @executable_path = ENV.fetch("BLOODPRESS_BROWSER_PATH", nil)
      @install_directory = File.join(Dir.home, ".cache", "bloodpress")
      @allow_private_networks = false
      @workers = Etc.nprocessors.clamp(1, MAX_DEFAULT_WORKERS)
      @launch_timeout = 10
      @mode = :server
    end

    #
    # @param [Symbol] value `:server` keeps a browser running, `:oneshot` starts one for each document
    #
    def mode=(value)
      raise InvalidOptionError, "mode must be :server or :oneshot" unless MODES.include?(value)

      @mode = value
    end

    #
    # @return [String] Where the installer puts the browser
    #
    def installed_path
      File.join(install_directory, BROWSER_VERSION, "blood-browser")
    end

    #
    # @return [String] Path of the browser to run
    #
    def executable
      path = executable_path || installed_path
      return path if File.file?(path) && File.executable?(path)

      raise BinaryNotFoundError,
            "Blood Browser isn't at #{path}. Run `rails bloodpress:install` or `bloodpress install`."
    end
  end
end
