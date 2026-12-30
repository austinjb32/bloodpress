# frozen_string_literal: true

require "rails"
require "action_controller/railtie"
require "propshaft"
require "bloodpress/railtie"
require "action_view/testing/resolvers"
require "rack/mock"
require "rails/generators"
require "generators/bloodpress/install/install_generator"

class SpecApp < Rails::Application
  config.root = File.expand_path("fixtures/app", __dir__)
  config.eager_load = false
  config.logger = Logger.new(nil)
  config.secret_key_base = "spec"
  config.hosts.clear
  config.consider_all_requests_local = false
  config.action_dispatch.show_exceptions = :none
  config.middleware.use Bloodpress::Middleware, only: %r{\A/pages/}
end

class InvoicesController < ActionController::Base
  prepend_view_path ActionView::FixtureResolver.new(
    "layouts/pdf.html.erb" => "<html><body>LAYOUT <%= yield %></body></html>",
    "invoices/show.html.erb" => "Invoice <%= params[:id] %> for <%= @name || local_assigns[:name] %>"
  )

  def show
    @name = "Asha"
    render blood_pdf: true, layout: "pdf", filename: "invoice.pdf", pdf: { format: "A5" }
  end

  def named = render(blood_pdf: "invoices/show", locals: { name: "Ravi" }, disposition: "attachment")

  def page
    headers["Cache-Control"] = "private"
    render inline: "<p>Page <%= params[:id] %> q=<%= params[:q] %></p>"
  end

  def missing = head(:not_found)
end

SpecApp.initialize!
SpecApp.routes.draw do
  get "invoices/:id" => "invoices#show"
  get "named/:id" => "invoices#named"
  get "pages/missing" => "invoices#missing"
  get "pages/:id" => "invoices#page"
end

RSpec.describe "Rails" do
  def get(path) = Rack::MockRequest.new(SpecApp).get(path)

  it "renders a template and layout as a PDF" do
    response = get("/invoices/7")
    expect(response.status).to eq(200)
    expect(response["content-type"]).to eq("application/pdf")
    expect(response["content-disposition"]).to include("inline", "invoice.pdf")
    expect(pdf_text(response.body)).to include("LAYOUT Invoice 7 for Asha")
    expect(page_size(response.body)).to eq([420, 595])
  end

  it "takes a template name, locals and disposition" do
    response = get("/named/8")
    expect(response["content-disposition"]).to include("attachment", "show.pdf")
    expect(pdf_text(response.body)).to include("Invoice 8 for Ravi")
  end

  it "adds .pdf to the paths the middleware covers" do
    response = get("/pages/3.pdf?q=yes")
    expect(response["content-type"]).to eq("application/pdf")
    expect(response["content-length"].to_i).to eq(response.body.bytesize)
    expect(response["cache-control"]).to eq("private")
    expect(pdf_text(response.body)).to include("Page 3 q=yes")
    expect(get("/pages/3")["content-type"]).to include("text/html")
    expect(get("/pages/missing.pdf").status).to eq(404)
  end

  describe "embedded assets" do
    let(:view) { ActionController::Base.helpers }

    let(:folder) { Dir.mktmpdir }

    before do
      File.binwrite("#{folder}/dot.png", "PNG")
      File.write("#{folder}/a.css",
                 "p{background:url('/dot.png')} i{background:url(https://x.test/a.png)} /* </style> */")
      allow(Rails).to receive(:public_path).and_return(Pathname.new(folder))
    end

    after { FileUtils.remove_entry(folder) }

    it "puts CSS and images into the page" do
      css = view.blood_pdf_stylesheet_tag("/a.css")
      expect(css).to include('url("data:image/png;base64,UE5H")', "url(https://x.test/a.png)")
      expect(css.scan("</style>").size).to eq(1)
      expect(view.blood_pdf_image_tag("/dot.png", alt: "dot")).to include("data:image/png;base64,UE5H", 'alt="dot"')
    end

    it "reads nothing outside the public folder" do
      expect(Bloodpress::Assets.read("/../../../../../../../../../../etc/hosts")).to be_nil
      expect(Bloodpress::Assets.read("#{'/%2e%2e' * 10}/etc/hosts")).to be_nil
      expect { view.blood_pdf_stylesheet_tag("/nope.css") }.to raise_error(Bloodpress::InvalidOptionError, /nope/)
      expect { view.blood_pdf_image_tag("/nope.png") }.to raise_error(Bloodpress::InvalidOptionError, /nope/)
    end
  end

  it "embeds assets from Propshaft" do
    css = ActionController::Base.helpers.blood_pdf_stylesheet_tag("invoice")
    expect(css).to include("rgb(1, 2, 3)", 'url("data:image/png;base64,')
    expect(ActionController::Base.helpers.blood_pdf_image_tag("dot.png")).to include("data:image/png;base64,")
  end

  it "reads each version of an asset once" do
    ActionController::Base.helpers.blood_pdf_stylesheet_tag("invoice")
    allow(Bloodpress::Assets).to receive(:read).and_call_original
    ActionController::Base.helpers.blood_pdf_stylesheet_tag("invoice")
    expect(Bloodpress::Assets).not_to have_received(:read)
  end

  it "reads assets from Sprockets" do
    require "sprockets"
    sprockets = Sprockets::Environment.new(SpecApp.root.to_s)
    sprockets.append_path("app/assets/stylesheets")
    allow(Rails.application).to receive(:assets).and_return(sprockets)
    path = "/assets/invoice-#{sprockets['invoice.css'].hexdigest}.css"
    expect(Bloodpress::Assets.read(path)).to include("rgb(1, 2, 3)")
  end

  it "generates a working initializer" do
    Dir.mktmpdir do |directory|
      Bloodpress::Generators::InstallGenerator.start(["--quiet"], destination_root: directory)
      load File.join(directory, "config/initializers/bloodpress.rb")
      expect(Bloodpress.configuration.options).to include(format: "A4")
    end
  end
end
