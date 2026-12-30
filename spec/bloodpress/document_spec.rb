# frozen_string_literal: true

RSpec.describe Bloodpress::Document do
  def png_size(data) = data.byteslice(16, 8).unpack("N2")

  %i[oneshot server].each do |mode|
    context "with #{mode} mode" do
      before { Bloodpress.configure { |c| c.mode = mode } }

      it "makes a PDF with the text and page size asked for" do
        pdf = Bloodpress.new("<h1>Total ₹1,180.00</h1>", format: "A4").to_pdf
        expect(pdf_text(pdf)).to include("₹1,180.00")
        expect(page_size(pdf)).to eq([595, 842])
      end

      it "makes PNG and JPEG images" do
        document = Bloodpress.new("<h1>Hi</h1>", viewport: { width: 320, height: 200 })
        expect(png_size(document.to_png)).to eq([320, 200])
        expect(document.to_jpeg.byteslice(0, 2).bytes).to eq([0xFF, 0xD8])
      end

      it "returns HTML after JavaScript, text and Markdown as UTF-8" do
        document = Bloodpress.new("<h1 id=a></h1><script>a.textContent='नमस्ते'</script>")
        expect(document.to_html).to include("नमस्ते</h1>")
        expect(document.to_text.strip).to eq("नमस्ते")
        expect(document.to_markdown).to include("# नमस्ते")
      end

      it "handles a document too big for a command line" do
        pdf = Bloodpress.new("<p>#{'word ' * 60_000}</p><p>THE-END</p>").to_pdf
        expect(pdf_reader(pdf).pages.last.text).to include("THE-END")
      end
    end
  end

  describe "options" do
    it "applies landscape, page ranges, scripts and CSS page size" do
      html = "<h1 id=t>old</h1><p style='break-before:page'>second</p>"
      expect(page_size(Bloodpress.new(html, format: "A4", landscape: true).to_pdf)).to eq([842, 595])
      expect(pdf_reader(Bloodpress.new(html, page_ranges: "2").to_pdf).page_count).to eq(1)
      expect(pdf_text(Bloodpress.new(html, execute_script: "t.textContent='new'").to_pdf)).to include("new")
      expect(page_size(Bloodpress.new("<style>@page{size:A5}</style>x", format: "A4").to_pdf)).to eq([420, 595])
    end

    it "takes a custom paper size and margins per side" do
      pdf = Bloodpress.new("x", width: "100mm", height: "50mm", margin: { top: 10, left: "1cm" }).to_pdf
      expect(page_size(pdf)).to eq([283, 142])
    end

    it "prints page numbers with CSS" do
      css = "<style>@page{margin:20mm;@bottom-right{content:'Page ' counter(page) ' of ' counter(pages)}}</style>"
      expect(pdf_text(Bloodpress.new("#{css}<p>x</p>").to_pdf)).to include("Page 1 of 1")
    end

    it "uses print or screen styles" do
      html = "<style>.p{display:none}@media print{.p{display:block}.s{display:none}}</style>" \
             "<p class=p>PRINT</p><p class=s>SCREEN</p>"
      expect(pdf_text(Bloodpress.new(html).to_pdf)).to include("PRINT")
      expect { Bloodpress.new(html, emulate_media: "screen").to_pdf }
        .to raise_error(Bloodpress::UnsupportedOptionError, /print styles/)
      expect(Bloodpress.new(html, emulate_media: "print").to_png).not_to eq(Bloodpress.new(html).to_png)
    end

    it "merges shared defaults, with string or symbol keys" do
      Bloodpress.configure { |c| c.options = { "format" => "A4", "landscape" => true, full_page: true } }
      expect(page_size(Bloodpress.new("x", landscape: false).to_pdf)).to eq([595, 842])
    end

    it "explains options it can't use" do
      expect { Bloodpress.new("x", footer_template: "<b>").to_pdf }
        .to raise_error(Bloodpress::UnsupportedOptionError, /footer_template.*README/)
      expect { Bloodpress.new("x", margin: "wide").to_pdf }.to raise_error(Bloodpress::InvalidOptionError)
      expect { Bloodpress.new("x", format: "Nope").to_pdf }.to raise_error(Bloodpress::InvalidOptionError)
      expect { Bloodpress.new("x", timeout: 0).to_pdf }.to raise_error(Bloodpress::InvalidOptionError)
    end

    it "names the mistake in an option" do
      {
        { nonsense: 1 } => /nonsense/,
        { width: "10cm" } => /both width and height/,
        { margin: { middle: 1 } } => /middle/,
        { viewport: { depth: 1 } } => /depth/,
        { emulate_media: "tv" } => /print or screen/
      }.each do |options, message|
        expect { Bloodpress.new("x", options).to_pdf }.to raise_error(Bloodpress::InvalidOptionError, message)
      end
    end

    it "accepts screen styles for images" do
      expect(png_size(Bloodpress.new("x", emulate_media: "screen", viewport: { width: 50, height: 40 }).to_png))
        .to eq([50, 40])
    end
  end

  describe "input" do
    it "refuses a document over the browser's limit" do
      html = "x" * (Bloodpress::Server::MAX_BODY_BYTES + 1)
      expect { Bloodpress.new(html).to_pdf }.to raise_error(Bloodpress::InvalidOptionError, /16 MB/)
    end

    it "keeps a page's own base address" do
      html = "<base href='https://own.example/'><a id=a href=x>l</a><script>a.textContent = a.href</script>"
      expect(Bloodpress.new(html, display_url: "https://other.example/").to_text).to include("https://own.example/x")
    end

    it "makes one blank page from nothing" do
      pdf = Bloodpress.new("").to_pdf
      expect(pdf_reader(pdf).page_count).to eq(1)
      expect(pdf_text(pdf).strip).to eq("")
    end

    it "treats HTML that starts with an address as HTML" do
      expect(Bloodpress.new("http://example.com <b>is text</b>").to_text).to include("is text")
    end

    it "keeps text around Unicode line and paragraph separators" do
      text = pdf_text(Bloodpress.new("<p>one\u2028two\u2029three</p>").to_pdf)
      expect(text).to include("one").and include("two").and include("three")
    end

    it "saves to a file and returns the data" do
      Dir.mktmpdir do |directory|
        path = File.join(directory, "a.pdf")
        data = Bloodpress.new("x").to_pdf(path)
        expect(File.binread(path)).to eq(data)
      end
    end
  end

  describe "waiting" do
    let(:html) { "<p id=p>early</p><script>setTimeout(() => { p.textContent = 'late' }, 300)</script>" }

    it "waits for a function, a selector or a delay" do
      later = "<div id=d></div><script>setTimeout(() => { d.innerHTML = '<i id=i>here</i>' }, 300)</script>"
      expect(Bloodpress.new(html, wait_for_function: "p.textContent === 'late'").to_text).to include("late")
      expect(Bloodpress.new(later, wait_for_selector: "#i").to_text).to include("here")
      expect(Bloodpress.new(html, wait_until: "load", wait_for_timeout: 600).to_text).to include("late")
    end

    it "can stop as soon as the page has loaded" do
      expect(Bloodpress.new(html, wait_until: "load").to_text).to include("early")
    end

    it "can turn JavaScript off" do
      off = Bloodpress.new("<p id=p>off</p><script>p.textContent='on'</script>", javascript_enabled: false)
      expect(off.to_text).to include("off")
    end
  end

  describe "images" do
    let(:html) { "<body style='margin:0'><div id=box style='width:120px;height:900px'>x</div></body>" }

    it "captures the full page, one element, or at a higher scale" do
      viewport = { width: 300, height: 200 }
      expect(png_size(Bloodpress.new(html, viewport:, full_page: true).to_png)).to eq([300, 900])
      expect(png_size(Bloodpress.new(html, viewport:, selector: "#box").to_png)).to eq([120, 900])
      expect(png_size(Bloodpress.new(html, viewport: viewport.merge(device_scale_factor: 2)).to_png)).to eq([600, 400])
    end

    it "makes smaller JPEGs at lower quality" do
      page = "<h1>#{'Sample ' * 60}</h1>"
      sizes = [10, 95].map { |quality| Bloodpress.new(page, quality:).to_jpeg.bytesize }
      expect(sizes.first).to be < sizes.last
    end
  end

  describe "failures" do
    it "times out" do
      expect { Bloodpress.new("x", wait_for_selector: "#never", timeout: 500).to_pdf }
        .to raise_error(Bloodpress::TimeoutError)
    end

    it "reports script errors" do
      expect { Bloodpress.new("x", execute_script: "nope()").to_pdf }
        .to raise_error(Bloodpress::RenderError, /nope/)
    end

    it "says how to install a missing browser" do
      Bloodpress.configure { |c| c.executable_path = "/nowhere" }
      expect { Bloodpress.new("x").to_pdf }.to raise_error(Bloodpress::BinaryNotFoundError, /install/)
    end

    it "gives up on a program that isn't a browser" do
      Bloodpress.configure { |c| c.executable_path = "/usr/bin/true" }
      expect { Bloodpress.new("x").to_pdf }.to raise_error(Bloodpress::LaunchError)
    end
  end

  describe "safety" do
    it "doesn't open local files" do
      ["file:///etc/hosts", " FILE:///etc/hosts", "ftp://example.com/a"].each do |address|
        expect { Bloodpress.new(address) }.to raise_error(Bloodpress::InvalidOptionError)
      end
    end

    it "keeps local files away from a page's HTML, even with private networks on" do
      Dir.mktmpdir do |directory|
        file = File.join(directory, "secret.txt")
        File.write(file, "CANARY")
        html = <<~HTML
          <iframe src="file://#{file}"></iframe><object data="file://#{file}"></object><pre id="out"></pre>
          <script>
            try { const x = new XMLHttpRequest(); x.open("GET", "file://#{file}", false); x.send();
                  out.textContent = "read " + x.responseText } catch (e) { out.textContent = "refused" }
          </script>
        HTML
        Bloodpress.configure { |c| c.allow_private_networks = true }
        [{}, { display_url: "file://#{directory}/" }].each do |options|
          text = begin
            pdf_text(Bloodpress.new(html, options).to_pdf)
          rescue Bloodpress::Error
            "refused"
          end
          expect(text).to include("refused")
          expect(text).not_to include("CANARY")
        end
      end
    end

    it "blocks private addresses unless they're allowed" do
      site = Site.new("/" => ["text/html", "<p>inside</p>"], "/a.css" => ["text/css", "p::after{content:' styled'}"])
      expect { Bloodpress.new(site.url).to_text }.to raise_error(Bloodpress::BlockedError)
      Bloodpress.new("<img src='#{site.url('/pixel')}'>").to_pdf
      expect(site.requests).to be_empty

      Bloodpress.configure { |c| c.allow_private_networks = true }
      expect(Bloodpress.new(site.url).to_text).to include("inside")
      html = "<link rel=stylesheet href=/a.css><p>base</p>"
      expect(pdf_text(Bloodpress.new(html, display_url: site.url).to_pdf)).to include("base styled")
    ensure
      site&.close
    end

    it "accepts only web addresses as display_url" do
      expect { Bloodpress.new("x", display_url: "file:///tmp/").to_pdf }
        .to raise_error(Bloodpress::InvalidOptionError, /display_url/)
    end

    it "sends cookies and headers" do
      Bloodpress.configure { |c| c.allow_private_networks = true }
      site = Site.new("/" => ["text/html", "ok"])
      Bloodpress.new(site.url, extra_http_headers: { "X-Test" => "yes" },
                               cookies: [{ name: "a", value: "b", domain: "127.0.0.1" }]).to_text
      expect(site.requests.first).to match(/x-test: yes/i).and match(/cookie: a=b/i)
    ensure
      site&.close
    end
  end

  describe "requests" do
    before { Bloodpress.configure { |c| c.allow_private_networks = true } }

    it "signs in with a username and password, only where asked" do
      other = Site.new("/pixel" => ["image/png", ""])
      site = Site.new("/" => ["text/html", "<img src='#{other.url('/pixel')}'>ok"])
      Bloodpress.new(site.url, username: "asha", password: "p@ss:word").to_text
      expected = ["asha:p@ss:word"].pack("m0")
      expect(site.requests.last).to include("Basic #{expected}")
      expect(other.requests.join).not_to include("Basic")
    ensure
      site&.close
      other&.close
    end

    it "sends the user agent asked for" do
      site = Site.new("/" => ["text/html", "ok"])
      Bloodpress.new(site.url, user_agent: "Invoice maker").to_text
      expect(site.requests.first).to match(/user-agent: Invoice maker/i)
    ensure
      site&.close
    end

    it "reports an address that can't be reached" do
      closed = TCPServer.open("127.0.0.1", 0) { |socket| socket.addr[1] }
      expect { Bloodpress.new("http://127.0.0.1:#{closed}/").to_pdf }.to raise_error(Bloodpress::RenderError)
    end
  end
end
