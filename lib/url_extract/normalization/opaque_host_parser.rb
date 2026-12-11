# frozen_string_literal: true

require_relative "percent_encoding"

class UrlExtract
  module Normalization # :nodoc: all
    # Parses the host of a scheme that is not special, such as `foo://`, as the opaque-host parser of the
    # URL Standard: https://url.spec.whatwg.org/#concept-opaque-host-parser
    #
    # The host stays as it is, with only its C0 controls and its characters that are not ASCII percent-encoded.
    # A forbidden host code point fails it:
    #
    #   OpaqueHostParser.call("EX%41é") # => "EX%41%C3%A9"
    #   OpaqueHostParser.call("a b")    # => nil
    #
    # It gives back the host itself when it has nothing to percent-encode.
    module OpaqueHostParser # :nodoc: all
      # https://url.spec.whatwg.org/#forbidden-host-code-point
      FORBIDDEN_HOST = %r{[\u0000\t\n\r #/:<>?@\[\\\]^|]}
      # The bytes that the C0 control percent-encode set encodes
      C0_CONTROL_ENCODED = /[^\x20-\x7E]/

      def self.call(input)
        return if input.match?(FORBIDDEN_HOST)
        return input unless input.match?(C0_CONTROL_ENCODED)

        PercentEncoding.append(+"", input, 0, input.bytesize, PercentEncoding::C0_CONTROL)
      end
    end
  end
end
