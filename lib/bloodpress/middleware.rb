# frozen_string_literal: true

module Bloodpress
  #
  # Rack middleware that converts a page when its address ends in .pdf, .png or .jpeg
  #
  class Middleware
    FORMATS = {
      pdf: { pattern: /\.pdf\z/i, method: :to_pdf, type: "application/pdf" },
      png: { pattern: /\.png\z/i, method: :to_png, type: "image/png" },
      jpeg: { pattern: /\.jpe?g\z/i, method: :to_jpeg, type: "image/jpeg" }
    }.freeze
    REMOVED_REQUEST_HEADERS = %w[HTTP_ACCEPT_ENCODING HTTP_IF_NONE_MATCH HTTP_IF_MODIFIED_SINCE HTTP_RANGE].freeze
    REMOVED_RESPONSE_HEADERS = %w[content-type content-length etag last-modified].freeze

    #
    # @param [#call] app
    # @param [Regexp] only Paths to cover
    # @param [Regexp] except Paths to leave alone
    # @param [Array<Symbol>] formats Any of `:pdf`, `:png` and `:jpeg`
    # @param [Hash] options Options for every document
    #
    def initialize(app, only: nil, except: nil, formats: [:pdf], options: {})
      @app = app
      @only = only
      @except = except
      @formats = FORMATS.fetch_values(*formats.map(&:to_sym))
      @options = options
    end

    def call(env)
      format = format_for(env)
      return @app.call(env) unless format

      path = env["PATH_INFO"].sub(format[:pattern], "")
      status, headers, body = @app.call(page_env(env, path, format))
      return [status, headers, body] unless status == 200 && html?(headers)

      document = Document.new(read(body), { display_url: page_url(env, path) }.merge(@options))
      file = document.public_send(format[:method])
      [status, file_headers(headers, file, format), [file]]
    end

    private

    def format_for(env)
      path = env["PATH_INFO"].to_s
      return unless env["REQUEST_METHOD"] == "GET" && covered?(path)

      @formats.find { |format| path.match?(format[:pattern]) && !path.sub(format[:pattern], "").end_with?("/") }
    end

    def covered?(path)
      (@only.nil? || path.match?(@only)) && (@except.nil? || !path.match?(@except))
    end

    def page_env(env, path, format)
      changes = { "PATH_INFO" => path, "HTTP_ACCEPT" => "text/html", "bloodpress.convert" => format[:type] }
      if env["REQUEST_URI"]
        address, query = env["REQUEST_URI"].split("?", 2)
        changes["REQUEST_URI"] = [address.sub(format[:pattern], ""), query].compact.join("?")
      end
      env.except(*REMOVED_REQUEST_HEADERS).merge(changes)
    end

    def page_url(env, path)
      host = env["HTTP_HOST"] || "#{env['SERVER_NAME']}:#{env['SERVER_PORT']}"
      "#{env['rack.url_scheme']}://#{host}#{env['SCRIPT_NAME']}#{path}"
    end

    def html?(headers)
      headers.any? { |name, value| name.casecmp?("content-type") && value.to_s.include?("text/html") }
    end

    def read(body)
      html = +""
      body.each { |part| html << part }
      html
    ensure
      body.close if body.respond_to?(:close)
    end

    def file_headers(headers, file, format)
      headers.to_h.reject { |name, _| REMOVED_RESPONSE_HEADERS.include?(name.downcase) }
             .merge("content-type" => format[:type], "content-length" => file.bytesize.to_s)
    end
  end
end
