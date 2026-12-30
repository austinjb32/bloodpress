# frozen_string_literal: true

module Bloodpress
  #
  # Turns options into Blood Browser's request fields
  #
  module Options
    RENAMED = {
      format: :paper,
      display_header_footer: :header_footer,
      device_scale_factor: :scale,
      wait_for_selector: :wait_for,
      wait_for_function: :wait_function,
      wait_for_timeout: :delay_ms,
      extra_http_headers: :headers,
      timeout: :timeout_ms,
      javascript_enabled: :javascript,
      omit_background: :transparent
    }.freeze
    PASSED = %i[print_background landscape page_ranges wait_until cookies user_agent timezone].freeze
    IMAGE_ONLY = %i[full_page quality clip selector omit_background].freeze
    PDF_ONLY = %i[format margin width height print_background landscape page_ranges display_header_footer].freeze
    CONVERTED = %i[margin width height viewport emulate_media execute_script display_url username password].freeze
    KNOWN = (RENAMED.keys + PASSED + IMAGE_ONLY + CONVERTED).uniq.freeze

    HINTS = {
      header_template: "use CSS @page margin boxes; see the README",
      footer_template: "use CSS @page margin boxes; see the README",
      prefer_css_page_size: "CSS @page size already takes priority",
      launch_args: "it only applies to Chromium",
      style_tag_options: "put the CSS in your HTML",
      script_tag_options: "put the script in your HTML, or use execute_script",
      executable_path: "set it in Bloodpress.configure"
    }.freeze

    LENGTH = /\A\d+(\.\d+)?(px|mm|cm|in|pt)\z/
    DEFAULT_TIMEOUT = 30_000

    module_function

    def normalize(options)
      options.to_h.transform_keys { |key| key.to_s.to_sym }
    end

    #
    # @param [Hash] options
    # @param [Symbol] kind `:pdf`, `:image` or `:page`. Options for another kind are left out
    # @return [Hash] Request fields
    #
    def to_request(options, kind)
      options = normalize(options).compact
      reject_unknown!(options)
      options = options.except(*IMAGE_ONLY) unless kind == :image
      options = options.except(*PDF_ONLY) unless kind == :pdf

      request = { timeout_ms: DEFAULT_TIMEOUT }
      options.each do |key, value|
        request[RENAMED.fetch(key, key)] = value unless CONVERTED.include?(key)
      end
      convert(options, request, kind)
      check_timeout!(request[:timeout_ms])
      request[:settle_ms] = request[:timeout_ms] if request[:wait_for] || request[:wait_function]
      request
    end

    def reject_unknown!(options)
      unknown = options.keys - KNOWN
      return if unknown.empty?

      details = unknown.map { |key| HINTS[key] ? "#{key} (#{HINTS[key]})" : key.to_s }
      raise UnsupportedOptionError, "Blood Browser doesn't support: #{details.join(', ')}"
    end

    def convert(options, request, kind)
      request[:paper] = paper(options) if options[:width] || options[:height]
      request[:margin] = margin(options[:margin]) if options[:margin]
      request[:print_media] = print_media(options[:emulate_media], kind) if options[:emulate_media]
      request[:actions] = [{ evaluate: options[:execute_script] }] if options[:execute_script]
      viewport(options[:viewport], request) if options[:viewport]
    end

    def paper(options)
      raise InvalidOptionError, "Give both width and height" unless options[:width] && options[:height]

      "#{length(options[:width])} #{length(options[:height])}"
    end

    def margin(value)
      return value.to_s.split.map { |part| length(part) }.join(" ") unless value.respond_to?(:to_h)

      sides = normalize(value)
      unknown = sides.keys - %i[top right bottom left]
      raise InvalidOptionError, "Unknown margin: #{unknown.join(', ')}" if unknown.any?

      %i[top right bottom left].map { |side| length(sides[side] || 0) }.join(" ")
    end

    def length(value)
      text = value.to_s.strip
      text = "#{text}px" if text.match?(/\A\d+(\.\d+)?\z/)
      return text if text.match?(LENGTH)

      raise InvalidOptionError, "Not a length: #{value.inspect}. Use px, mm, cm, in or pt."
    end

    def print_media(value, kind)
      case value.to_s
      when "print" then true
      when "screen"
        raise UnsupportedOptionError, "Blood Browser PDFs always use print styles" if kind == :pdf

        false
      else raise InvalidOptionError, "emulate_media must be print or screen"
      end
    end

    def viewport(value, request)
      value = normalize(value)
      unknown = value.keys - %i[width height device_scale_factor]
      raise InvalidOptionError, "Unknown viewport option: #{unknown.join(', ')}" if unknown.any?

      request[:viewport] = value.slice(:width, :height)
      request[:scale] = value[:device_scale_factor] if value[:device_scale_factor]
    end

    def check_timeout!(value)
      return if value.is_a?(Integer) && value.between?(1, Server::MAX_TIMEOUT_MS)

      raise InvalidOptionError, "timeout must be 1 to #{Server::MAX_TIMEOUT_MS} milliseconds"
    end
  end
end
