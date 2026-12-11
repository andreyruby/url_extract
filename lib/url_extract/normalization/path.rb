# frozen_string_literal: true

require_relative "percent_encoding"

class UrlExtract
  module Normalization # :nodoc: all
    # The path of a URL, as `UrlParser` reads it: https://url.spec.whatwg.org/#concept-url-path
    #
    # It is one string that the serializer writes as it is, each segment after its `/`: the segments `a` and `b`
    # are `/a/b`. The parser starts a segment, adds its bytes, and ends it at a `/`, `?`, `#` or the end.
    # Then a `.` segment goes, and a `..` segment goes with the segment before it, as the path state of
    # the standard does:
    #
    #   UrlParser.call("http://example.com/a/./b/../c") # => "http://example.com/a/c"
    #
    # An opaque path, such as the `user@example.com` of `mailto:user@example.com`, has no segments: the parser
    # only adds its bytes.
    class Path # :nodoc: all
      # https://url.spec.whatwg.org/#single-dot-path-segment, and the size of the longest, `%2e%2e`
      SINGLE_DOT = /\A(?:\.|%2e)\z/i
      DOUBLE_DOT = /\A(?:\.|%2e){2}\z/i
      MAX_DOT_SEGMENT_SIZE = 6
      DOT = ".".ord
      PERCENT_SIGN = "%".ord
      COLON = ":".ord
      # https://url.spec.whatwg.org/#windows-drive-letter
      WINDOWS_DRIVE_LETTER = /\A[a-zA-Z][:|]\z/
      # A path of one segment that is a Windows drive letter, such as `/C|`, and one that is normalized, `/C:`
      WINDOWS_DRIVE_PATH = %r{\A/[a-zA-Z][:|]\z}
      NORMALIZED_WINDOWS_DRIVE_PATH = %r{\A/[a-zA-Z]:\z}

      # https://url.spec.whatwg.org/#windows-drive-letter
      def self.windows_drive_letter?(string)
        string.match?(WINDOWS_DRIVE_LETTER)
      end

      # The path of a `file:` URL keeps a Windows drive letter, such as `C:`, as its first segment.
      def initialize(file)
        @file = file
        @string = +""
        @segment_start = nil
      end

      def segment_open?
        !@segment_start.nil?
      end

      def start_segment
        @string << "/"
        @segment_start = @string.bytesize
      end

      # Adds the byte to the segment, or to the opaque path, percent-encoded if the set has it.
      def add_byte(byte, set)
        PercentEncoding.append_byte(@string, byte, set)
      end

      # Adds the ASCII string to the segment, or to the opaque path, as it is.
      def <<(string)
        @string << string
        self
      end

      # Ends the segment. A `.` segment goes, and a `..` segment goes with the segment before it. At the end of
      # the path, either leaves an empty segment: `/a/..` gives `/`. Then a `/` starts the next segment.
      def end_segment(slash)
        if (dot = dot_segment)
          @string.bytesplice(@segment_start - 1, @string.bytesize - @segment_start + 1, "")
          shorten if dot == :double_dot
          @string << "/" unless slash
        elsif @file && (@segment_start == 1) && @string.match?(WINDOWS_DRIVE_PATH)
          # A Windows drive letter quirk: the first segment of a file URL, `C|`, gives `C:`.
          @string.setbyte(2, COLON)
        end
        @segment_start = nil
        start_segment if slash
      end

      # Writes the path to the output. With no host, a path that starts with an empty segment gets `/.`, so it
      # does not read as a host: https://url.spec.whatwg.org/#url-path-serializer
      def serialize(output, host)
        output << "/." if host.nil? && @string.start_with?("//")
        output << @string
      end

      private

      # Returns :single_dot or :double_dot for such a segment at the end of the path, or nil. Only a segment that
      # can be one is sliced.
      def dot_segment
        size = @string.bytesize - @segment_start
        first = @string.getbyte(@segment_start)
        return if (size > MAX_DOT_SEGMENT_SIZE) || ((first != DOT) && (first != PERCENT_SIGN))

        segment = @string.byteslice(@segment_start, size)
        if segment.match?(DOUBLE_DOT)
          :double_dot
        elsif segment.match?(SINGLE_DOT)
          :single_dot
        end
      end

      # Removes the last segment, but not the drive letter of a file URL:
      # https://url.spec.whatwg.org/#shorten-a-urls-path
      def shorten
        return if @file && @string.match?(NORMALIZED_WINDOWS_DRIVE_PATH)

        last_slash = @string.rindex("/")
        @string.bytesplice(last_slash, @string.bytesize - last_slash, "") if last_slash
      end
    end
  end
end
