# frozen_string_literal: true

module Bloodpress
  #
  # View helpers for PDF layouts
  #
  module ViewHelper
    #
    # Like `stylesheet_link_tag`, with the CSS, its images and its fonts embedded
    #
    # @param [Array<String>] names Stylesheet names
    # @return [ActiveSupport::SafeBuffer]
    #
    def blood_pdf_stylesheet_tag(*names)
      styles = names.map do |name|
        css = Assets.stylesheet(stylesheet_path(name))
        raise InvalidOptionError, "Can't find the stylesheet #{name}" unless css

        "<style>\n#{css}\n</style>"
      end
      styles.join("\n").html_safe
    end

    #
    # Like `image_tag`, with the image embedded
    #
    # @param [String] name Image name
    # @param [Hash] options Options for `image_tag`
    # @return [ActiveSupport::SafeBuffer]
    #
    def blood_pdf_image_tag(name, **options)
      uri = Assets.data_uri(image_path(name))
      raise InvalidOptionError, "Can't find the image #{name}" unless uri

      image_tag(uri, options)
    end
  end
end
