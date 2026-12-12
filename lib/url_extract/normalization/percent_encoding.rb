# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # The percent-encode sets of the URL Standard, the percent-encode of bytes with them, and the percent-decode:
    # https://url.spec.whatwg.org/#percent-encoded-bytes
    #
    # It works on bytes. The URL Standard percent-encodes a code point as the bytes of its UTF-8 form,
    # so the bytes of a UTF-8 string give the same result, with no string for each code point.
    # A set is a frozen table of the 256 bytes: true for each byte that the set encodes, and for each byte
    # that is not ASCII.
    module PercentEncoding # :nodoc: all
      class << self
        # Returns the table of a set: the C0 controls, U+007F, the bytes that are not ASCII, and the characters given.
        def set(characters)
          Array.new(256) { |byte| (byte < 0x20) || (byte > 0x7E) || characters.include?(byte.chr) }.freeze
        end
      end

      # https://url.spec.whatwg.org/#c0-control-percent-encode-set
      C0_CONTROL = set("")
      # https://url.spec.whatwg.org/#fragment-percent-encode-set
      FRAGMENT = set(" \"<>`")
      # https://url.spec.whatwg.org/#query-percent-encode-set
      QUERY = set(" \"#<>")
      # https://url.spec.whatwg.org/#special-query-percent-encode-set
      SPECIAL_QUERY = set(" \"#<>'")
      # https://url.spec.whatwg.org/#path-percent-encode-set
      PATH = set(" \"#<>?^`{}")
      # https://url.spec.whatwg.org/#userinfo-percent-encode-set
      USERINFO = set(" \"#<>?^`{}/:;=@[\\]|")

      # The percent-encoded form of each byte: "%00" to "%FF".
      BYTES = Array.new(256) { |byte| format("%%%02X", byte).freeze }.freeze
      PERCENT_ENCODED_BYTE = /%(\h\h)/

      class << self
        # Appends the byte to the output, percent-encoded if the set has it. The output is a string of bytes.
        def append_byte(output, byte, set)
          set[byte] ? (output << BYTES[byte]) : (output << byte)
        end

        # Appends the bytes of the input from `start` to `finish` to the output, each byte of the set percent-encoded.
        def append(output, input, start, finish, set)
          while start < finish
            append_byte(output, input.getbyte(start), set)
            start += 1
          end
          output
        end

        # Returns the UTF-8 decode of the percent-decoded bytes of the input, with U+FFFD for each byte that is no
        # character, as the host parser decodes a domain. It gives back the input itself when it has no `%`.
        # https://url.spec.whatwg.org/#string-percent-decode
        def decode(input)
          return input unless input.include?("%")

          input.b.gsub(PERCENT_ENCODED_BYTE) { Regexp.last_match(1).hex.chr }.force_encoding(Encoding::UTF_8).scrub
        end

        # Appends the UTF-8 string to the output in the encoding, as a browser encodes the query of a page in that
        # encoding. A character that the encoding does not have gives `%26%23`, its number and `%3B`, as a browser
        # sends `&#number;`. Only a string with such a character is encoded character by character.
        # https://url.spec.whatwg.org/#string-percent-encode-after-encoding
        def append_encoded(output, string, encoding, set)
          encoded = string.encode(encoding)
          append(output, encoded, 0, encoded.bytesize, set)
        rescue Encoding::UndefinedConversionError
          string.each_char do |character|
            encoded = character.encode(encoding)
            append(output, encoded, 0, encoded.bytesize, set)
          rescue Encoding::UndefinedConversionError
            output << "%26%23" << character.ord.to_s << "%3B"
          end
          output
        end
      end
    end
  end
end
