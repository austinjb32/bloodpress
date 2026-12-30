# frozen_string_literal: true

module Bloodpress
  #
  # Adds `render blood_pdf:` to controllers
  #
  module Renderer
    VIEW_OPTIONS = %i[layout locals assigns].freeze

    def self.register
      return if ActionController::Renderers::RENDERERS.include?(:blood_pdf)

      ActionController::Renderers.add(:blood_pdf) do |template, options|
        template = action_name if template == true
        kind = template.to_s.include?("/") ? :template : :action
        view = { kind => template.to_s, formats: [:html] }.merge(options.slice(*VIEW_OPTIONS))
        html = render_to_string(**view)
        self.response_body = nil

        pdf_options = { display_url: request.original_url }.merge(options.fetch(:pdf, {}))
        send_data Bloodpress.new(html, pdf_options).to_pdf,
                  type: "application/pdf",
                  filename: options[:filename] || "#{File.basename(template.to_s)}.pdf",
                  disposition: options.fetch(:disposition, "inline"),
                  status: options.fetch(:status, 200)
      end
    end
  end
end
