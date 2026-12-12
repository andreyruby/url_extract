# frozen_string_literal: true

require_relative "percent_encoding"
require_relative "input_trimmer"
require_relative "credentials"
require_relative "host_parser"
require_relative "path"
require_relative "query"
require_relative "url"

class UrlExtract
  module Normalization # :nodoc: all
    # Parses a URL with no base, as the basic URL parser of the URL Standard, which browsers run, and serializes
    # the `Url` that it gives: https://url.spec.whatwg.org/#concept-basic-url-parser
    #
    # Returns the URL as a browser gives it, an ASCII string:
    #
    #   UrlParser.call("HTTP://EXAMPLE.com:80/a/../b c?d e#f g") # => "http://example.com/b%20c?d%20e#f%20g"
    #
    # A host or a port that the standard fails, where a browser fails the whole URL, stays as the input writes it,
    # with only its C0 controls and its characters that are not ASCII percent-encoded, as in an opaque host.
    # Each other part is parsed as the standard parses it, and `valid?` is false:
    #
    #   UrlParser.call("HTTP://EXAMPLE.com:99999/a/../b")        # => "http://example.com:99999/b"
    #
    # An input with no scheme stays as written too: the parser has no base URL to read it with.
    #
    # The state machine follows the states of the standard, and each state keeps its name. The states for a base
    # URL and for a state override are left out: the extractor has neither. The query is encoded as a page in
    # `text_encoding` encodes the query of its links: `Query` says how.
    #
    # It reads the bytes of the UTF-8 input in place. Each character that the standard reads is ASCII, and
    # a character that is not ASCII is percent-encoded as the bytes of its UTF-8 form, so reading bytes gives
    # the result of reading code points. In place of the buffer of the standard, a state keeps the index where
    # its part of the input starts, and each part of the URL is written once:
    #
    # - `InputTrimmer` cleans the input, `Credentials` takes the userinfo, `HostParser` the host, `Path`
    #   the segments of the path, and `Query` the query
    # - the query and the fragment are percent-encoded from the input in one pass
    class UrlParser # :nodoc: all
      # https://url.spec.whatwg.org/#special-scheme, with the default port of each
      SPECIAL_SCHEMES = {"ftp" => 21, "file" => nil, "http" => 80, "https" => 443, "ws" => 80, "wss" => 443}.freeze
      SLASH = "/".ord
      BACKSLASH = "\\".ord
      QUESTION_MARK = "?".ord
      NUMBER_SIGN = "#".ord
      COLON = ":".ord
      AT_SIGN = "@".ord
      LEFT_BRACKET = "[".ord
      RIGHT_BRACKET = "]".ord
      SPACE = " ".ord
      # The bytes of a scheme: a letter, then letters, digits, `+`, `-` and `.`
      ALPHA = Array.new(256) { |byte| byte.chr.match?(/[a-zA-Z]/) }.freeze
      SCHEME_CHARACTERS = Array.new(256) { |byte| byte.chr.match?(/[a-zA-Z0-9+\-.]/) }.freeze

      # The input is in UTF-8, or of ASCII characters only.
      def self.call(input, text_encoding = Encoding::UTF_8)
        new(input, text_encoding).parse
      end

      def initialize(input, text_encoding)
        @input = InputTrimmer.call(input)
        @end = @input.bytesize
        @text_encoding = text_encoding
        @pointer = 0
        @scheme = nil
        @special = false
        @credentials = @host = @port = @path = @query = @fragment = nil
        # The starts of the parts of the input, in place of the buffer
        @authority_start = @at_sign = @host_start = @file_host_start = nil
        @inside_brackets = false
        @port_start = nil
        @valid = true
      end

      def parse
        return as_written(0, @end) unless run

        Url.new(@scheme, @credentials, @host, @port, @path, @query, @fragment).to_s
      end

      # Whether the standard parses the URL, after `parse`: false when a part stays as the input writes it.
      def valid?
        @valid
      end

      private

      # Runs the state machine. Returns false for an input with no scheme.
      # Each state is a method that takes the byte at the pointer, or nil at the end of the input, can move
      # the pointer, and returns the next state, or nil to fail.
      def run
        state = :scheme_start_state
        loop do
          state = send(state, byte_at(@pointer))
          return false unless state
          break if @pointer >= @end

          @pointer += 1
        end
        true
      end

      def byte_at(index)
        @input.getbyte(index) if index < @end
      end

      def scheme_start_state(c)
        :scheme_state if c && ALPHA[c]
      end

      def scheme_state(c)
        return :scheme_state if c && SCHEME_CHARACTERS[c]
        return unless c == COLON

        @scheme = @input.byteslice(0, @pointer)
        @scheme.downcase!
        @special = SPECIAL_SCHEMES.key?(@scheme)
        @path = Path.new(@scheme == "file")
        scheme_end_state
      end

      def scheme_end_state
        return :file_state if @scheme == "file"
        return :special_authority_slashes_state if @special
        return :opaque_path_state unless byte_at(@pointer + 1) == SLASH

        @pointer += 1
        :path_or_authority_state
      end

      def special_authority_slashes_state(c)
        if (c == SLASH) && (byte_at(@pointer + 1) == SLASH)
          @pointer += 1
        else
          @pointer -= 1
        end
        :special_authority_ignore_slashes_state
      end

      def special_authority_ignore_slashes_state(c)
        return :special_authority_ignore_slashes_state if (c == SLASH) || (c == BACKSLASH)

        @pointer -= 1
        @authority_start = @pointer + 1
        :authority_state
      end

      def path_or_authority_state(c)
        unless c == SLASH
          @pointer -= 1
          return :path_state
        end

        @authority_start = @pointer + 1
        :authority_state
      end

      # The credentials end at the last `@`. The part after an earlier `@` starts at that `@`, which the
      # userinfo set encodes as `%40`, as the standard puts `%40` before the buffer.
      def authority_state(c)
        if c == AT_SIGN
          (@credentials ||= Credentials.new).add(@input, @authority_start, @pointer)
          @at_sign = @authority_start = @pointer
        elsif authority_end?(c)
          @host_start = @at_sign ? @at_sign + 1 : @authority_start
          # The standard fails credentials with no host. The host parser fails an empty special host itself.
          @valid = false if @at_sign && (@host_start == @pointer)
          @pointer = @host_start - 1
          return :host_state
        end
        :authority_state
      end

      def host_state(c)
        if (c == COLON) && !@inside_brackets
          # The standard fails a port with no host.
          @valid = false if @pointer == @host_start
          parse_host(@host_start, @pointer)
          @port_start = @pointer + 1
          :port_state
        elsif authority_end?(c)
          parse_host(@host_start, @pointer)
          @pointer -= 1
          :path_start_state
        else
          @inside_brackets = true if c == LEFT_BRACKET
          @inside_brackets = false if c == RIGHT_BRACKET
          :host_state
        end
      end

      # Parses the input from `start` to `finish` as the host, or keeps a host that the standard fails as written.
      def parse_host(start, finish)
        @host = HostParser.call(@input.byteslice(start, finish - start), !@special) || as_written(start, finish)
      end

      # The port ends where the authority ends. An empty port is no port.
      def port_state(c)
        return :port_state unless authority_end?(c)

        set_port(@port_start, @pointer) unless @port_start == @pointer
        @pointer -= 1
        :path_start_state
      end

      # Sets the port, with none for the default port of the scheme. The standard fails a port with a byte that is
      # no digit, or past 65535: then it stays as written.
      def set_port(start, finish)
        number = port_number(start, finish)
        if number.nil?
          @port = as_written(start, finish)
        elsif number != SPECIAL_SCHEMES[@scheme]
          @port = number
        end
      end

      # The number of the port from `start` to `finish`, or nil when the standard fails it.
      def port_number(start, finish)
        number = 0
        while start < finish
          byte = @input.getbyte(start)
          return unless byte.between?(0x30, 0x39)

          number = (number * 10) + (byte - 0x30)
          return if number > 65_535

          start += 1
        end
        number
      end

      # The input from `start` to `finish`, for a part that the standard fails: as written, with only its
      # C0 controls and its bytes that are not ASCII percent-encoded, as the standard writes an opaque host.
      def as_written(start, finish)
        @valid = false
        PercentEncoding.append(+"", @input, start, finish, PercentEncoding::C0_CONTROL)
      end

      def file_state(c)
        @host = ""
        return :file_slash_state if (c == SLASH) || (c == BACKSLASH)

        @pointer -= 1
        :path_state
      end

      def file_slash_state(c)
        unless (c == SLASH) || (c == BACKSLASH)
          @pointer -= 1
          return :path_state
        end

        @file_host_start = @pointer + 1
        :file_host_state
      end

      def file_host_state(c)
        return :file_host_state unless c.nil? || (c == SLASH) || (c == BACKSLASH) || (c == QUESTION_MARK) || (c == NUMBER_SIGN)

        start = @file_host_start
        size = @pointer - start
        @pointer -= 1
        # A Windows drive letter quirk: the input is no host, and starts the path.
        drive_letter = @input.byteslice(start, size) if size == 2
        if drive_letter && Path.windows_drive_letter?(drive_letter)
          @path.start_segment
          @path << drive_letter
          return :path_state
        end
        return :path_start_state if size.zero?

        parse_host(start, start + size)
        @host = "" if @host == "localhost"
        :path_start_state
      end

      def path_start_state(c)
        if @special
          @pointer -= 1 unless (c == SLASH) || (c == BACKSLASH)
          :path_state
        elsif c == QUESTION_MARK
          :query_state
        elsif c == NUMBER_SIGN
          :fragment_state
        elsif c
          # The c is a `/`: with no base, the host and the port end only at `/`, `?`, `#` or the end.
          :path_state
        else
          :path_start_state
        end
      end

      def path_state(c)
        @path.start_segment unless @path.segment_open?
        slash = (c == SLASH) || (@special && (c == BACKSLASH))
        unless c.nil? || slash || (c == QUESTION_MARK) || (c == NUMBER_SIGN)
          @path.add_byte(c, PercentEncoding::PATH)
          return :path_state
        end

        @path.end_segment(slash)
        if c == QUESTION_MARK
          :query_state
        elsif c == NUMBER_SIGN
          :fragment_state
        else
          :path_state
        end
      end

      def opaque_path_state(c)
        if c == QUESTION_MARK
          return :query_state
        elsif c == NUMBER_SIGN
          return :fragment_state
        elsif c == SPACE
          following = byte_at(@pointer + 1)
          @path << (((following == QUESTION_MARK) || (following == NUMBER_SIGN)) ? "%20" : " ")
        elsif c
          @path.add_byte(c, PercentEncoding::C0_CONTROL)
        end
        :opaque_path_state
      end

      # Reads the query up to its `#` or the end, in one pass.
      def query_state(_c)
        finish = @input.byteindex("#", @pointer) || @end
        @query = Query.encode(@input, @pointer, finish, @special, Query.encoding(@text_encoding, @scheme, @special))
        @pointer = finish
        (finish < @end) ? :fragment_state : :query_state
      end

      # Reads the fragment up to the end, in one pass.
      def fragment_state(_c)
        @fragment = PercentEncoding.append(+"", @input, @pointer, @end, PercentEncoding::FRAGMENT)
        @pointer = @end
        :fragment_state
      end

      # Whether the byte ends the authority, the host or the port.
      def authority_end?(c)
        c.nil? || (c == SLASH) || (c == QUESTION_MARK) || (c == NUMBER_SIGN) || (@special && (c == BACKSLASH))
      end
    end
  end
end
