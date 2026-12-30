# frozen_string_literal: true

require "digest"
require "fileutils"
require "net/http"
require "rbconfig"
require "tempfile"
require "uri"
require "zlib"

module Bloodpress
  #
  # Downloads the pinned Blood Browser release and checks it before use
  #
  class Installer
    RELEASE_URL = "https://github.com/context-dot-dev/blood-browser/releases/download"

    CHECKSUMS = {
      "blood-browser-macos-arm64.gz" => "e8fdd3185fa9eb95e19add2e6353cba49a078b5eebcf002f58f352f638d185bd",
      "blood-browser-linux-x64.gz" => "8671c280575f8b568869f02c2dc51c84338bcbe4a8cd6ff359641ea9d3a6fd2c",
      "blood-browser-linux-arm64.gz" => "8280d911ca4b123d770bdae730066028b949377da358ce9e8a40d217397af449"
    }.freeze

    MAX_REDIRECTS = 5

    def self.asset(os: RbConfig::CONFIG["host_os"], cpu: RbConfig::CONFIG["host_cpu"])
      arm = cpu.match?(/\A(arm64|aarch64)/)
      case os
      when /darwin/ then return "blood-browser-macos-arm64.gz" if arm
      when /linux/
        return "blood-browser-linux-arm64.gz" if arm
        return "blood-browser-linux-x64.gz" if cpu.match?(/\A(x86_64|x64|amd64)/)
      end
      raise InstallError, "Blood Browser #{BROWSER_VERSION} has no supported program for #{os} on #{cpu}"
    end

    #
    # @param [String] path Where to put the browser
    #
    def initialize(path: Bloodpress.configuration.installed_path)
      @path = path
    end

    attr_reader :path

    def installed?
      File.executable?(path)
    end

    #
    # @param [Boolean] force Whether to download it again
    # @return [String] Path of the browser
    #
    def install(force: false)
      return path if installed? && !force

      name = self.class.asset
      archive = download(URI("#{RELEASE_URL}/v#{BROWSER_VERSION}/#{name}"))
      verify!(name, archive)
      write(Zlib.gunzip(archive))
      path
    rescue SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, Zlib::Error => e
      raise InstallError, "Couldn't install Blood Browser: #{e.message}"
    end

    def verify!(name, archive)
      return if Digest::SHA256.hexdigest(archive) == CHECKSUMS.fetch(name)

      raise InstallError, "#{name} doesn't match its pinned SHA-256. Nothing was installed."
    end

    private

    def download(uri, redirects = MAX_REDIRECTS)
      raise InstallError, "Refusing a download that isn't HTTPS: #{uri}" unless uri.is_a?(URI::HTTPS)

      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 15, read_timeout: 120) do |http|
        http.get(uri.request_uri)
      end
      case response
      when Net::HTTPSuccess then response.body
      when Net::HTTPRedirection
        raise InstallError, "Too many redirects" if redirects.zero?

        download(uri + response["location"], redirects - 1)
      else raise InstallError, "Download failed with HTTP #{response.code}"
      end
    end

    def write(program)
      FileUtils.mkdir_p(File.dirname(path))
      temp = Tempfile.create("blood-browser", File.dirname(path), binmode: true)
      temp.write(program)
      temp.close
      File.chmod(0o755, temp.path)
      File.rename(temp.path, path)
    ensure
      File.unlink(temp.path) if temp && File.exist?(temp.path)
    end
  end
end
