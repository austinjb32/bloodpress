# frozen_string_literal: true

require "socket"
class Site
  attr_reader :requests

  def initialize(pages)
    @pages = pages
    @requests = []
    @socket = TCPServer.new("127.0.0.1", 0)
    @thread = Thread.new { loop { Thread.new(@socket.accept) { |client| answer(client) } } }
    @thread.report_on_exception = false
  end

  def url(path = "/") = "http://127.0.0.1:#{@socket.addr[1]}#{path}"

  def close
    @thread.kill
    @socket.close
  end

  private

  def answer(client)
    head = +""
    while (line = client.gets) && line != "\r\n"
      head << line
    end
    @requests << head
    type, body = @pages.fetch(head.split[1], ["text/html", "missing"])
    client.write("HTTP/1.1 200 OK\r\nContent-Type: #{type}\r\nContent-Length: #{body.bytesize}\r\n" \
                 "Connection: close\r\n\r\n#{body}")
  ensure
    client.close
  end
end
