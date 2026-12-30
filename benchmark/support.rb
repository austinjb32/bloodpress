# frozen_string_literal: true

require "bloodpress"
require "grover"
require "json"
require "net/http"
require "socket"
require "tmpdir"

CHROME = ENV.fetch("CHROME", "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome")

def seconds
  start = Process.clock_gettime(Process::CLOCK_MONOTONIC)
  yield
  Process.clock_gettime(Process::CLOCK_MONOTONIC) - start
end

def median(values) = values.sort[values.size / 2]

def open_chrome(profile)
  port = TCPServer.open("127.0.0.1", 0) { |socket| socket.addr[1] }
  pid = Process.spawn(CHROME, "--headless=new", "--no-first-run", "--disable-extensions", "--user-data-dir=#{profile}",
                      "--remote-debugging-port=#{port}", "about:blank", out: File::NULL, err: File::NULL)
  400.times do
    details = Net::HTTP.get(URI("http://127.0.0.1:#{port}/json/version"))
    return [pid, JSON.parse(details).fetch("webSocketDebuggerUrl")]
  rescue SystemCallError
    sleep 0.05
  end
  abort "Chrome didn't start"
end

def with_chrome
  Dir.mktmpdir do |profile|
    pid, endpoint = open_chrome(profile)
    yield endpoint
  ensure
    if pid
      Process.kill(:TERM, pid)
      Process.wait(pid)
    end
  end
end
