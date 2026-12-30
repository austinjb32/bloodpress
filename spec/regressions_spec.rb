# frozen_string_literal: true

RSpec.describe "Regressions" do
  it "rendered nothing in production when the app's own address was private" do
    html = "<!doctype html><html lang=en><head><title>T</title></head><body><a id=a href=/x>l</a>" \
           "<script>a.textContent = a.href + ' ' + document.compatMode</script></body></html>"
    expect(Bloodpress.new(html, display_url: "http://127.0.0.1:3000/i/1").to_text)
      .to include("http://127.0.0.1:3000/x CSS1Compat")
  end

  it "returned an unfinished page when content took over five seconds to appear" do
    html = "<p id=p>loading<script>setTimeout(() => { p.innerHTML = '<i>ready</i>' }, 5500)</script>"
    waits = [{ wait_for_selector: "i" }, { wait_for_function: "p.textContent === 'ready'" }]
    texts = waits.map { |wait| Thread.new { Bloodpress.new(html, wait).to_text } }.map(&:value)
    expect(texts).to all(include("ready"))
  end

  it "ignored emulate_media: screen for PDFs without saying so" do
    expect { Bloodpress.new("x", emulate_media: "screen").to_pdf }.to raise_error(Bloodpress::UnsupportedOptionError)
  end
end
