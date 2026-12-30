# frozen_string_literal: true

require "cgi/escape"
require "uri"

module Bloodpress
  #
  # Bloodpress interface for converting a page
  #
  class Document
    WEB_ADDRESS = %r{\Ahttps?://[^\s<>]+\z}i
    OTHER_ADDRESS = %r{\A[a-z][a-z0-9+.-]*://\S*\z}i

    OPENING = /\A\s*(<!doctype[^>]*>)?\s*(<html(\s[^>]*)?>)?\s*(<head(\s[^>]*)?>)?/i

    #
    # @param [String] source Web address or HTML
    # @param [Hash] options See the README for the full list
    #
    def initialize(source, options = {}, **keywords)
      @source = source.to_s
      @configuration = Bloodpress.configuration
      @options = Options.normalize(@configuration.options).merge(Options.normalize(options.merge(keywords)))
      return unless @source.strip.match?(OTHER_ADDRESS) && !address?

      raise InvalidOptionError, "Only http and https addresses are supported"
    end

    #
    # @param [String] path Optional path to write the PDF to
    # @return [String] The PDF data
    #
    def to_pdf(path = nil)
      save(path, convert(:pdf, :pdf))
    end

    #
    # @param [String] path Optional path to write the PNG to
    # @return [String] The PNG data
    #
    def to_png(path = nil)
      save(path, convert(:screenshot, :image, { format: "png" }))
    end

    #
    # @param [String] path Optional path to write the JPEG to
    # @return [String] The JPEG data
    #
    def to_jpeg(path = nil)
      save(path, convert(:screenshot, :image, { format: "jpeg" }))
    end

    #
    # @return [String] The HTML after JavaScript has run
    #
    def to_html = text(convert(:html, :page))

    #
    # @return [String] The visible text
    #
    def to_text = text(convert(:text, :page))

    #
    # @return [String] The page as Markdown
    #
    def to_markdown = text(convert(:markdown, :page))

    private

    def convert(output, kind, extra = {})
      request = Options.to_request(@options, kind).merge(source_fields).merge(extra)
      render(output, request)
    end

    def render(output, request)
      return Bloodpress.pool.request(output, request) if @configuration.mode == :server

      server = Server.new(@configuration, workers: 1)
      begin
        server.start.request(output, request)
      ensure
        server.stop
      end
    end

    def source_fields
      return { url: with_sign_in(@source.strip) } if address?

      { html: @options[:display_url] ? with_base(@options[:display_url].to_s) : @source }
    end

    def with_sign_in(url)
      return url unless @options[:username]

      user_info = @options.values_at(:username, :password).map { |part| URI.encode_uri_component(part.to_s) }
      url.sub(%r{\A(https?://)}i) { "#{Regexp.last_match(1)}#{user_info.join(':')}@" }
    end

    def with_base(url)
      raise InvalidOptionError, "display_url must be an http or https address" unless url.match?(WEB_ADDRESS)
      return @source if @source.match?(/<base\s/i)

      start = @source[OPENING].to_s
      "#{start}<base href=\"#{CGI.escapeHTML(url)}\">#{@source.delete_prefix(start)}"
    end

    def address?
      @source.strip.match?(WEB_ADDRESS)
    end

    def text(value)
      value.dup.force_encoding(Encoding::UTF_8)
    end

    def save(path, data)
      File.binwrite(path, data) if path
      data
    end
  end
end
