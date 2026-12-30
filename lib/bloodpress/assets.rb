# frozen_string_literal: true

require "concurrent/map"
require "rack/mime"
require "rack/utils"

module Bloodpress
  #
  # Reads the app's own assets from disk, for embedding in a page
  #
  module Assets
    DIGEST = %r{-[0-9a-zA-Z]{7,128}(?=\.[^./]+\z)}
    CSS_URL = /url\(\s*(["']?)([^"')]+)\1\s*\)/
    CACHE = Concurrent::Map.new
    private_constant :CACHE

    module_function

    #
    # @param [String] path Path from `stylesheet_path`
    # @return [String, nil] The CSS, with the app's images and fonts embedded
    #
    def stylesheet(path)
      cached(:css, path) do
        css = read(path)
        css && embed_urls(css.dup.force_encoding(Encoding::UTF_8)).gsub(%r{</(style)}i, '<\\/\1')
      end
    end

    #
    # @param [String] path Path from `image_path`
    # @return [String, nil] The file as a data URI
    #
    def data_uri(path)
      cached(:uri, path) do
        content = read(path)
        content && "data:#{Rack::Mime.mime_type(File.extname(clean(path)))};base64,#{[content].pack('m0')}"
      end
    end

    #
    # @param [String] path Path of an asset or public file
    # @return [String, nil] The file's content
    #
    def read(path)
      path = clean(path)
      public_file(path) || pipeline_file(path)
    end

    def cached(kind, path)
      return yield unless clean(path).match?(DIGEST)

      CACHE[[kind, path]] || yield&.tap { |value| CACHE[[kind, path]] = value.freeze }
    end

    def clean(path)
      path.sub(%r{\A(https?:)?//[^/]+}, "").sub(/[?#].*\z/m, "")
    end

    def embed_urls(css)
      css.gsub(CSS_URL) do |original|
        address = Regexp.last_match(2).strip
        uri = data_uri(address) if address.match?(%r{\A/(?!/)})
        uri ? "url(\"#{uri}\")" : original
      end
    end

    def public_file(path)
      root = Rails.public_path.to_s
      file = File.expand_path(File.join(root, Rack::Utils.unescape_path(path)))
      File.binread(file) if file.start_with?("#{root}/") && File.file?(file)
    end

    def pipeline_file(path)
      assets = Rails.application.assets if Rails.application.respond_to?(:assets)
      prefix = "#{Rails.application.config.try(:assets)&.prefix.to_s.chomp('/')}/"
      return unless assets && path.include?(prefix)

      name = path.split(prefix, 2).last
      [name, name.sub(DIGEST, "")].uniq.each do |candidate|
        content = pipeline_content(assets, candidate)
        return content.b if content
      end
      nil
    end

    def pipeline_content(assets, name)
      if assets.respond_to?(:load_path)
        assets.load_path.find(name)&.compiled_content
      else
        assets.find_asset(name)&.to_s
      end
    end
  end
end
