# frozen_string_literal: true

RSpec.describe Bloodpress::Installer do
  it "picks the program for each supported machine" do
    expect(described_class.asset(os: "darwin24", cpu: "arm64")).to eq("blood-browser-macos-arm64.gz")
    expect(described_class.asset(os: "linux-gnu", cpu: "x86_64")).to eq("blood-browser-linux-x64.gz")
    expect(described_class.asset(os: "linux-gnu", cpu: "aarch64")).to eq("blood-browser-linux-arm64.gz")
    [%w[darwin24 x86_64], %w[linux-gnu riscv64], %w[mingw32 x64]].each do |os, cpu|
      expect { described_class.asset(os:, cpu:) }.to raise_error(Bloodpress::InstallError, /no supported program/)
    end
  end

  it "installs nothing when the download doesn't match its checksum" do
    Dir.mktmpdir do |directory|
      installer = described_class.new(path: "#{directory}/version/blood-browser")
      allow(installer).to receive(:download).and_return("tampered")
      expect { installer.install }.to raise_error(Bloodpress::InstallError, /SHA-256/)
      expect(Dir.children(directory)).to be_empty
    end
  end

  it "unpacks a program that matches, ready to run, and keeps it next time" do
    archive = Zlib.gzip("#!/bin/sh\necho hello\n")
    stub_const("#{described_class}::CHECKSUMS", { described_class.asset => Digest::SHA256.hexdigest(archive) })
    Dir.mktmpdir do |directory|
      installer = described_class.new(path: "#{directory}/version/blood-browser")
      allow(installer).to receive(:download).once.and_return(archive)
      2.times { installer.install }
      expect(`#{installer.path}`).to eq("hello\n")
      expect(Dir.children(File.dirname(installer.path))).to eq(["blood-browser"])
    end
  end

  it "refuses downloads that aren't HTTPS" do
    expect { described_class.new.send(:download, URI("http://example.com/x")) }
      .to raise_error(Bloodpress::InstallError, /HTTPS/)
  end

  describe "downloading" do
    let(:address) { URI("https://example.com/browser.gz") }

    def response(type, code, body: nil, location: nil)
      type.new("1.1", code, "").tap do |answer|
        answer["location"] = location if location
        allow(answer).to receive(:body).and_return(body)
      end
    end

    def redirect(location) = response(Net::HTTPFound, "302", location:)

    def download(*responses)
      allow(Net::HTTP).to receive(:start).and_return(*responses)
      described_class.new.send(:download, address)
    end

    it "follows redirects" do
      expect(download(redirect("/moved"), response(Net::HTTPOK, "200", body: "program"))).to eq("program")
      expect(Net::HTTP).to have_received(:start).twice
    end

    it "stops at a redirect that isn't HTTPS, or after too many" do
      expect { download(redirect("http://example.com/x")) }.to raise_error(Bloodpress::InstallError, /HTTPS/)
      expect { download(redirect("/again")) }.to raise_error(Bloodpress::InstallError, /Too many redirects/)
    end

    it "reports a failed download" do
      expect { download(response(Net::HTTPNotFound, "404")) }.to raise_error(Bloodpress::InstallError, /404/)
    end
  end
end
