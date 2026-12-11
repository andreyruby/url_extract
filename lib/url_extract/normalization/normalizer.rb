# frozen_string_literal: true

require_relative "character_references"
require_relative "url_parser"

class UrlExtract
  module Normalization # :nodoc: all
    # Normalizes each URL that the extractor finds, with `normalize: true`, as a browser gives the URL of a link
    # of an HTML page, its `a.href`:
    #
    # - it decodes the character references, as a browser reads an `href`
    # - a URL with no scheme, such as from the prefixes `www.` and `localhost:`, gets `http://`
    # - `UrlParser` parses the URL and serializes it, with the query in the encoding of the text, as a page
    #   in that encoding encodes it: `Query` says how
    #
    # Returns the URL in the encoding of the text. A normalization that can not be performed is skipped: a host or
    # a port that a browser fails stays as the text writes it, and each other part is normalized. The README lists
    # each normalization.
    # `Rules` builds it, and loads this file, only for the option.
    class Normalizer # :nodoc: all
      HTTP = "http://"

      # The regexp matches the start of a URL with no scheme, or is nil.
      def initialize(schemeless_regexp)
        @schemeless_regexp = schemeless_regexp
        freeze
      end

      # The URL is in UTF-8, or of ASCII characters only.
      def call(url, encoding)
        url = String.new(url, encoding: Encoding::UTF_8) unless url.encoding == Encoding::UTF_8
        url = CharacterReferences.decode(url)
        url = HTTP + url if @schemeless_regexp&.match?(url)

        in_encoding(UrlParser.call(url, encoding), encoding)
      end

      private

      # The normalized URL is ASCII: in an encoding that has ASCII, its bytes stay.
      def in_encoding(normalized, encoding)
        return normalized if encoding == Encoding::UTF_8
        return normalized.force_encoding(encoding) if encoding.ascii_compatible?

        normalized.encode(encoding)
      end
    end
  end
end
