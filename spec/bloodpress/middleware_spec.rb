# frozen_string_literal: true

require "rack/mock"
require "rack/lint"

RSpec.describe Bloodpress::Middleware do
  let(:seen) { [] }
  let(:headers) { { "content-type" => "text/html; charset=utf-8", "etag" => "x", "cache-control" => "private" } }
  let(:status) { 200 }
  let(:body) { ["<p>first ", "second</p>"] }
  let(:app) do
    lambda do |env|
      seen << env
      [status, headers.dup, body]
    end
  end

  def get(path, env: {}, **settings)
    Rack::MockRequest.new(Rack::Lint.new(described_class.new(Rack::Lint.new(app), **settings))).get(path, env)
  end

  it "converts PDFs, whatever the case of the extension" do
    %w[/a.pdf /a.PDF].each do |path|
      response = get(path)
      expect(response["content-type"]).to eq("application/pdf")
      expect(pdf_text(response.body)).to include("first second")
      expect(seen.last["PATH_INFO"]).to eq("/a")
    end
  end

  it "keeps the query and drops the extension from the address" do
    get("/a.pdf?file=b.pdf", env: { "REQUEST_URI" => "/a.pdf?file=b.pdf" })
    expect(seen.last).to include("REQUEST_URI" => "/a?file=b.pdf", "QUERY_STRING" => "file=b.pdf")
  end

  it "asks the app for a full, uncompressed HTML page" do
    get("/a.pdf", env: { "HTTP_ACCEPT_ENCODING" => "gzip", "HTTP_IF_NONE_MATCH" => "x" })
    expect(seen.last).to include("HTTP_ACCEPT" => "text/html")
    expect(seen.last.keys).not_to include("HTTP_ACCEPT_ENCODING", "HTTP_IF_NONE_MATCH")
  end

  it "drops headers about the HTML and keeps the rest" do
    response = get("/a.pdf")
    expect(response["etag"]).to be_nil
    expect(response["cache-control"]).to eq("private")
    expect(response["content-length"].to_i).to eq(response.body.bytesize)
  end

  it "converts images only when they're turned on" do
    expect(get("/a.png")["content-type"]).to include("text/html")
    expect(seen.last["PATH_INFO"]).to eq("/a.png")

    formats = %i[png jpeg]
    expect(get("/a.png", formats:)["content-type"]).to eq("image/png")
    expect(get("/a.jpg", formats:)["content-type"]).to eq("image/jpeg")
    expect(get("/a.JPEG", formats:)["content-type"]).to eq("image/jpeg")
    expect(get("/a.pdf", formats:)["content-type"]).to include("text/html")
  end

  it "leaves other paths, other methods and excluded pages alone" do
    expect(get("/a")["content-type"]).to include("text/html")
    expect(get("/.pdf")["content-type"]).to include("text/html")
    expect(get("/a.pdf", only: %r{\A/b})["content-type"]).to include("text/html")
    expect(get("/a.pdf", except: %r{\A/a})["content-type"]).to include("text/html")
    post = Rack::MockRequest.new(described_class.new(app)).post("/a.pdf")
    expect(post["content-type"]).to include("text/html")
  end

  context "when the app answers with an error" do
    let(:status) { 403 }

    it "passes the error on" do
      expect(get("/a.pdf").status).to eq(403)
      expect(get("/a.pdf")["content-type"]).to include("text/html")
    end
  end

  context "when the app already made a PDF" do
    let(:headers) { { "content-type" => "application/pdf" } }

    it "doesn't touch it" do
      expect(get("/a.pdf").body).to eq("<p>first second</p>")
    end
  end
end
