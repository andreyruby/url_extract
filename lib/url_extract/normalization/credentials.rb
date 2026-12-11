# frozen_string_literal: true

require_relative "percent_encoding"

class UrlExtract
  module Normalization # :nodoc: all
    # The username and the password of a URL, as `UrlParser` reads them, and their serialization:
    # https://url.spec.whatwg.org/#concept-url-username
    #
    # The parser adds the input before each `@` of the authority. The first `:` ends the username,
    # and each byte of the userinfo percent-encode set is percent-encoded:
    #
    #   credentials = Credentials.new
    #   credentials.add("user:pa ss", 0, 10)
    #   credentials.serialize(+"") # => "user:pa%20ss@"
    #
    # The parser makes them only for a URL with a `@` in its authority.
    class Credentials # :nodoc: all
      COLON = ":".ord

      def initialize
        @username = +""
        @password = nil
      end

      # Adds the bytes of the input from `start` to `finish`.
      def add(input, start, finish)
        start.upto(finish - 1) do |index|
          byte = input.getbyte(index)
          if (byte == COLON) && @password.nil?
            @password = +""
          else
            PercentEncoding.append_byte(@password || @username, byte, PercentEncoding::USERINFO)
          end
        end
      end

      # Writes `username:password@` to the output: with no password, `username@`, and with neither, nothing.
      # https://url.spec.whatwg.org/#concept-url-serializer
      def serialize(output)
        password = @password.to_s
        return output if @username.empty? && password.empty?

        output << @username
        output << ":" << password unless password.empty?
        output << "@"
      end
    end
  end
end
