# frozen_string_literal: true

RSpec.describe Bloodpress::Installer do
  it "picks the program for each supported machine" do
    expect(described_class.asset(os: "darwin24", cpu: "arm64")).to eq("blood-browser-macos-arm64.gz")
    expect(described_class.asset(os: "linux-gnu", cpu: "x86_64")).to eq("blood-browser-linux-x64.gz")
    expect(described_class.asset(os: "linux-gnu", cpu: "aarch64")).to eq("blood-browser-linux-arm64.gz")
    expect { described_class.asset(os: "darwin24", cpu: "x86_64") }.to raise_error(Bloodpress::InstallError)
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
end
