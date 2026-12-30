# frozen_string_literal: true

RSpec.describe Bloodpress::Server do
  def alive?(pid)
    Process.kill(0, pid)
    true
  rescue Errno::ESRCH
    false
  end

  def current_server = Bloodpress.pool.instance_variable_get(:@server)

  it "leaves nothing running after a oneshot document, even a failed one" do
    Bloodpress.configure { |c| c.mode = :oneshot }
    pids = []
    allow(Process).to(receive(:spawn).and_wrap_original do |spawn, *args, **opts|
      spawn.call(*args, **opts).tap { |pid| pids << pid }
    end)
    Bloodpress.new("x").to_pdf
    expect { Bloodpress.new("x", execute_script: "nope()").to_pdf }.to raise_error(Bloodpress::RenderError)
    expect(pids.size).to eq(2)
    expect(pids).to all(satisfy { |pid| !alive?(pid) })
  end

  it "keeps document contents and app secrets away from the browser's command and environment" do
    ENV["APP_SECRET"] = "hunter2"
    seen = nil
    allow(Process).to(receive(:spawn).and_wrap_original do |spawn, *args, **opts|
      seen = [args, opts]
      spawn.call(*args, **opts)
    end)
    Bloodpress.new("CUSTOMER-DATA").to_pdf
    expect(seen.to_s).not_to include("CUSTOMER-DATA")
    expect(seen.to_s).not_to include("hunter2")
    expect(seen.last[:unsetenv_others]).to be(true)
  ensure
    ENV.delete("APP_SECRET")
  end

  context "with server mode" do
    before { Bloodpress.configure { |c| c.mode = :server } }

    it "shares one server between threads without mixing documents" do
      texts = Array.new(24) { |i| Thread.new { Bloodpress.new("<p>doc-#{i}-end").to_text.strip } }.map(&:value)
      expect(texts).to eq(Array.new(24) { |i| "doc-#{i}-end" })
    end

    it "starts again after each of many crashes, for every thread" do
      10.times do |round|
        Array.new(4) { Thread.new { Bloodpress.new("x").to_text } }.each(&:join)
        pid = current_server.pid
        Process.kill(:KILL, pid)
        texts = Array.new(4) { Thread.new { Bloodpress.new("back #{round}").to_text.strip } }.map(&:value)
        expect(texts).to all(eq("back #{round}"))
        expect(current_server.pid).not_to eq(pid)
      end
    end

    it "gives a forked process its own server and leaves the parent's alone" do
      Bloodpress.new("x").to_text
      parent = current_server.pid
      reader, writer = IO.pipe
      child = fork do
        Bloodpress.new("child").to_text
        writer.write(current_server.pid.to_s)
        Bloodpress.shutdown
        exit!(0)
      end
      writer.close
      Process.wait(child)
      child_server = reader.read.to_i
      expect(child_server).to be_positive
      expect(child_server).not_to eq(parent)
      expect(alive?(child_server)).to be(false)
      expect(alive?(parent)).to be(true)
    end

    it "reuses connections" do
      Bloodpress.new("x").to_text
      allow(Net::HTTP).to receive(:new).and_call_original
      3.times { Bloodpress.new("x").to_text }
      expect(Net::HTTP).not_to have_received(:new)
    end

    it "carries on after a connection has gone stale" do
      Bloodpress.new("x").to_text
      current_server.instance_variable_get(:@idle).each do |connection|
        connection.instance_variable_get(:@socket).close
      end
      expect(Bloodpress.new("still here").to_text).to include("still here")
    end

    it "stops when Ruby is killed" do
      reader, writer = IO.pipe
      child = fork do
        Bloodpress.new("x").to_text
        writer.puts(current_server.pid)
        sleep
      end
      server = Integer(reader.gets)
      expect(alive?(server)).to be(true)
      Process.kill(:KILL, child)
      Process.wait(child)
      50.times { alive?(server) ? sleep(0.02) : break }
      expect(alive?(server)).to be(false)
    end

    it "stops on shutdown" do
      Bloodpress.new("x").to_text
      pid = current_server.pid
      Bloodpress.shutdown
      expect(alive?(pid)).to be(false)
    end
  end
end
