# frozen_string_literal: true

module Bloodpress
  class Error < StandardError; end

  class InvalidOptionError < Error; end
  class UnsupportedOptionError < InvalidOptionError; end

  class BinaryNotFoundError < Error; end
  class InstallError < Error; end
  class LaunchError < Error; end

  class BlockedError < Error; end

  class RenderError < Error; end
  class TimeoutError < RenderError; end
end
