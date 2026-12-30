# frozen_string_literal: true

module Bloodpress
  #
  # Keeps one browser running for each Ruby process
  #
  class Pool
    #
    # @param [Configuration] configuration
    #
    def initialize(configuration)
      @configuration = configuration
      @mutex = Mutex.new
    end

    #
    # Render a page, starting the browser if needed
    #
    # @see Server#request
    #
    def request(output, fields)
      server = checkout
      server.request(output, fields)
    rescue Server::ConnectionLost
      discard(server)
      checkout.request(output, fields)
    end

    #
    # Stop the browser. It starts again when needed
    #
    def stop
      @mutex.synchronize do
        @owner == Process.pid ? @server&.stop : @server&.release
        @server = nil
      end
    end

    private

    def discard(server)
      @mutex.synchronize do
        next if !@server.equal?(server) || server.answering?

        server.stop
        @server = nil
      end
    end

    def checkout
      @mutex.synchronize do
        next @server if @owner == Process.pid && @server&.running?

        @owner == Process.pid ? @server&.stop : @server&.release
        @owner = Process.pid
        @server = Server.new(@configuration, workers: @configuration.workers, persistent: true).start
      end
    end
  end
end
