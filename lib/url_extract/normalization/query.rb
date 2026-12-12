# frozen_string_literal: true

require_relative "percent_encoding"

class UrlExtract
  module Normalization # :nodoc: all
    # The query of a URL, as the query state of the URL Standard reads it, in the encoding of the page:
    # https://url.spec.whatwg.org/#query-state
    #
    # A page encodes the query of its links in its own encoding, so a text in Windows-1251 gives the bytes of
    # Windows-1251. The query of a URL that is not special, or of ws or wss, is in UTF-8, as is the query of
    # a page in UTF-16, by the get an output encoding of the Encoding Standard:
    # https://encoding.spec.whatwg.org/#get-an-output-encoding
    #
    #   Query.encoding(Encoding::Windows_1251, "http", true)  # => #<Encoding:Windows-1251>
    #   Query.encoding(Encoding::Windows_1251, "wss", true)   # => #<Encoding:UTF-8>
    #   Query.encoding(Encoding::UTF_16LE, "http", true)      # => #<Encoding:UTF-8>
    module Query # :nodoc: all
      # The encodings in which a query is in UTF-8: a string of ASCII characters or of bytes has no encoding
      # of a page, and the output encoding of a page in an encoding that does not have ASCII is UTF-8.
      UTF8_ENCODINGS = [Encoding::UTF_8, Encoding::US_ASCII, Encoding::BINARY].freeze

      class << self
        # The encoding of the query of a URL of the scheme, in a text in the encoding.
        def encoding(text_encoding, scheme, special)
          return Encoding::UTF_8 unless special && (scheme != "ws") && (scheme != "wss")
          return Encoding::UTF_8 if !text_encoding.ascii_compatible? || UTF8_ENCODINGS.include?(text_encoding)

          text_encoding
        end

        # Returns the query: the UTF-8 input from `start` to `finish` in the encoding, percent-encoded with the
        # special-query set for a special scheme, which adds `'`, or the query set.
        def encode(input, start, finish, special, encoding)
          set = special ? PercentEncoding::SPECIAL_QUERY : PercentEncoding::QUERY
          return PercentEncoding.append(+"", input, start, finish, set) if encoding == Encoding::UTF_8

          PercentEncoding.append_encoded(+"", input.byteslice(start, finish - start), encoding, set)
        end
      end
    end
  end
end
