# frozen_string_literal: true

require "json"
require "net/http"
require "securerandom"
require "socket"

module Bloodpress
  #
  # A Blood Browser process and the connections to it
  #
  class Server
    MAX_TIMEOUT_MS = 600_000
    MAX_BODY_BYTES = 16_777_216
    LAUNCH_ATTEMPTS = 3
    POLL_SECONDS = 0.001
    KEEP_ALIVE_SECONDS = 5
    ENVIRONMENT = %w[PATH HOME TMPDIR LANG LC_ALL TZ].freeze
    STOP_WITH_PARENT = 'exec 3<&0 </dev/null; (read -r _ <&3; kill -9 0) & exec "$@" 3<&-'

    class ConnectionLost < RenderError; end

    attr_reader :pid

    #
    # @param [Configuration] configuration
    # @param [Integer] workers Number of page processes
    # @param [Boolean] persistent Whether the browser outlives a single document
    #
    def initialize(configuration, workers:, persistent: false)
      @configuration = configuration
      @workers = workers
      @persistent = persistent
      @token = SecureRandom.hex(32)
      @idle = []
      @mutex = Mutex.new
    end

    #
    # Start the browser and wait until it accepts connections
    #
    # @return [Server]
    #
    def start
      executable = @configuration.executable
      LAUNCH_ATTEMPTS.times { return self if launch(executable) }
      raise LaunchError, "Blood Browser didn't start"
    end

    #
    # Render a page
    #
    # @param [Symbol] output One of the browser's outputs, such as `:pdf`
    # @param [Hash] fields Request fields
    # @return [String] The rendered data
    #
    def request(output, fields)
      body = JSON.generate(fields)
      raise InvalidOptionError, "The document is over Blood Browser's 16 MB limit" if body.bytesize > MAX_BODY_BYTES

      response = with_connection do |connection|
        connection.read_timeout = (fields.fetch(:timeout_ms) / 1000.0) + 5
        connection.post("/v1/#{output}", body, headers)
      end
      response.is_a?(Net::HTTPSuccess) ? response.body : raise_error(response)
    rescue Net::ReadTimeout
      raise TimeoutError, "Blood Browser didn't answer in time"
    rescue SystemCallError, IOError, Net::OpenTimeout => e
      raise ConnectionLost, "Lost the connection to Blood Browser: #{e.message}"
    end

    #
    # @return [Boolean] Whether the browser process is alive
    #
    def running?
      !@pid.nil? && Process.waitpid(@pid, Process::WNOHANG).nil?
    rescue Errno::ECHILD
      false
    end

    #
    # @return [Boolean] Whether the browser answers on a new connection
    #
    def answering?
      connection = connect
      connection.read_timeout = 2
      connection.get("/ready", headers).is_a?(Net::HTTPSuccess)
    rescue SystemCallError, IOError, Timeout::Error
      false
    ensure
      connection&.finish if connection&.started?
    end

    #
    # Stop the browser and all of its page processes
    #
    def stop
      return unless @pid

      Process.kill(:KILL, -@pid) if @lifeline || running?
      Process.waitpid(@pid)
    rescue Errno::ESRCH, Errno::ECHILD, Errno::EPERM
      nil
    ensure
      release
    end

    #
    # Let go of a browser that belongs to a parent process, without stopping it
    #
    def release
      @lifeline&.close
      @lifeline = nil
      @pid = nil
      @mutex.synchronize { @idle.each { |connection| connection.finish if connection.started? }.clear }
    end

    private

    def launch(executable)
      @port = TCPServer.open("127.0.0.1", 0) { |socket| socket.addr[1] }
      spawn_browser([executable, *arguments])
      deadline = now + @configuration.launch_timeout
      while running? && now < deadline
        return true if listening?

        sleep POLL_SECONDS
      end
      stop
      false
    rescue SystemCallError => e
      stop
      raise LaunchError, "Couldn't run Blood Browser: #{e.message}"
    end

    def spawn_browser(command)
      input = File::NULL
      if @persistent
        input, @lifeline = IO.pipe
        command = ["/bin/sh", "-c", STOP_WITH_PARENT, "bloodpress", *command]
      end
      @pid = Process.spawn(environment, *command, unsetenv_others: true, pgroup: true,
                                                  in: input, out: File::NULL, err: File::NULL)
    ensure
      input.close if input.is_a?(IO)
    end

    def arguments
      args = ["serve", "--host", "127.0.0.1", "--port", @port.to_s, "--workers", @workers.to_s,
              "--max-body", MAX_BODY_BYTES.to_s, "--timeout", MAX_TIMEOUT_MS.to_s]
      args << "--allow-private-networks" if @configuration.allow_private_networks
      args
    end

    def environment
      ENV.to_h.slice(*ENVIRONMENT).merge("BLOOD_BROWSER_TOKEN" => @token)
    end

    def listening?
      @mutex.synchronize { @idle << connect }
      true
    rescue SystemCallError, Net::OpenTimeout
      false
    end

    def with_connection
      connection = @mutex.synchronize { @idle.pop } || connect
      result = yield connection
      @mutex.synchronize { @idle << connection }
      connection = nil
      result
    ensure
      connection.finish if connection&.started?
    end

    def connect
      connection = Net::HTTP.new("127.0.0.1", @port, nil)
      connection.open_timeout = 2
      connection.keep_alive_timeout = KEEP_ALIVE_SECONDS
      connection.start
    end

    def headers
      @headers ||= { "Content-Type" => "application/json", "Authorization" => "Bearer #{@token}",
                     "Accept-Encoding" => "identity" }.freeze
    end

    def raise_error(response)
      error = begin
        JSON.parse(response.body).fetch("error")
      rescue JSON::ParserError, KeyError, TypeError
        { "code" => "http_#{response.code}", "message" => "Blood Browser answered HTTP #{response.code}" }
      end
      type = case error["code"]
             when "timeout" then TimeoutError
             when "blocked" then BlockedError
             when "bad_request" then InvalidOptionError
             else RenderError
             end
      raise type, "#{error['message']} (#{error['code']})"
    end

    def now
      Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
