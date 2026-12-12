# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # Parses a domain that ends in a number as an IPv4 address, and serializes it, as the IPv4 parser of the
    # URL Standard: https://url.spec.whatwg.org/#concept-ipv4-parser
    #
    # Each number can be decimal, hex or octal, and the last number fills the bytes that the others leave:
    #
    #   Ipv4Parser.call("0x7f.1")     # => "127.0.0.1"
    #   Ipv4Parser.call("3232235521") # => "192.168.0.1"
    #   Ipv4Parser.call("1.2.3.256")  # => nil
    module Ipv4Parser # :nodoc: all
      # The last label, before a `.` at the end, is decimal digits, or `0x` and hex digits
      ENDS_IN_NUMBER = /(?:\A|\.)(?:[0-9]+|0[xX]\h*)\.?\z/
      RADIX_DIGITS = {10 => /\A[0-9]+\z/, 16 => /\A\h+\z/, 8 => /\A[0-7]+\z/}.freeze

      class << self
        # Whether the domain ends in a number, and so is an IPv4 address or fails:
        # https://url.spec.whatwg.org/#ends-in-a-number-checker
        def ends_in_number?(domain)
          domain.match?(ENDS_IN_NUMBER)
        end

        # https://url.spec.whatwg.org/#concept-ipv4-parser
        def call(domain)
          parts = domain.split(".", -1)
          parts.pop if parts.last.empty? && (parts.size > 1)
          return if parts.size > 4

          numbers = parts.map { |part| ipv4_number(part) }
          return if numbers.include?(nil) || numbers[0...-1].any? { |number| number > 255 }
          return if numbers.last >= 256**(5 - numbers.size)

          address = numbers[0...-1].each_with_index.sum(numbers.last) { |number, index| number * (256**(3 - index)) }
          [24, 16, 8, 0].map { |shift| (address >> shift) & 0xFF }.join(".")
        end

        private

        # https://url.spec.whatwg.org/#ipv4-number-parser
        def ipv4_number(part)
          return if part.empty?

          radix = 10
          if part.match?(/\A0x/i)
            part = part[2..]
            radix = 16
          elsif (part.size >= 2) && part.start_with?("0")
            part = part[1..]
            radix = 8
          end
          return 0 if part.empty?

          part.to_i(radix) if part.match?(RADIX_DIGITS[radix])
        end
      end
    end
  end
end
