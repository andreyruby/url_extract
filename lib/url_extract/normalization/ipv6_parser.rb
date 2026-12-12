# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # Parses an IPv6 address, the host of a URL in brackets, and serializes it, as the IPv6 parser and
    # the IPv6 serializer of the URL Standard: https://url.spec.whatwg.org/#concept-ipv6-parser
    #
    # Returns the address in its brackets, in lowercase with its longest run of zeros compressed, or nil:
    #
    #   Ipv6Parser.call("[0:0:0:0:0:0:0:1]")  # => "[::1]"
    #   Ipv6Parser.call("[::FFFF:192.0.2.1]") # => "[::ffff:c000:201]"
    #   Ipv6Parser.call("[1::2::3]")          # => nil
    module Ipv6Parser # :nodoc: all
      # The value of each hex digit, by its code point
      HEX_DIGITS = "0123456789abcdefABCDEF".each_char.to_h { |digit| [digit.ord, digit.hex] }.freeze
      COLON = ":".ord
      DOT = ".".ord

      class << self
        # The input is the host in its brackets.
        def call(input)
          address = parse(input.byteslice(1, input.bytesize - 2))
          address && "[#{serialize(address)}]"
        end

        private

        # https://url.spec.whatwg.org/#concept-ipv6-parser
        # Returns the 8 pieces of the address, or nil.
        def parse(input)
          code_points = input.codepoints
          address = Array.new(8, 0)
          piece_index = 0
          compress = nil
          pointer = 0

          if code_points[pointer] == COLON
            return unless code_points[pointer + 1] == COLON

            pointer += 2
            piece_index += 1
            compress = piece_index
          end

          while (c = code_points[pointer])
            return if piece_index == 8

            if c == COLON
              return if compress

              pointer += 1
              piece_index += 1
              compress = piece_index
              next
            end

            value = length = 0
            while (length < 4) && (digit = hex_digit(code_points[pointer]))
              value = (value * 0x10) + digit
              pointer += 1
              length += 1
            end

            c = code_points[pointer]
            if c == DOT
              return if length.zero?

              pointer -= length
              return if piece_index > 6

              piece_index = ipv4_in_ipv6(code_points, pointer, address, piece_index)
              return unless piece_index

              break
            elsif c == COLON
              pointer += 1
              return if code_points[pointer].nil?
            elsif c
              return
            end

            address[piece_index] = value
            piece_index += 1
          end

          if compress
            swaps = piece_index - compress
            piece_index = 7
            while (piece_index != 0) && (swaps > 0)
              address[piece_index], address[compress + swaps - 1] = address[compress + swaps - 1], address[piece_index]
              piece_index -= 1
              swaps -= 1
            end
          elsif piece_index != 8
            return
          end

          address
        end

        # The IPv4 address at the end of an IPv6 address, as in `::ffff:1.2.3.4`. Sets its 2 pieces,
        # and returns the index of the piece after them, or nil.
        def ipv4_in_ipv6(code_points, pointer, address, piece_index)
          numbers_seen = 0
          while (c = code_points[pointer])
            ipv4_piece = nil
            if numbers_seen > 0
              return unless (c == DOT) && (numbers_seen < 4)

              pointer += 1
            end
            return unless decimal_digit(code_points[pointer])

            while (number = decimal_digit(code_points[pointer]))
              return if ipv4_piece == 0

              ipv4_piece = ipv4_piece ? (ipv4_piece * 10) + number : number
              return if ipv4_piece > 255

              pointer += 1
            end
            address[piece_index] = (address[piece_index] * 0x100) + ipv4_piece
            numbers_seen += 1
            piece_index += 1 if (numbers_seen == 2) || (numbers_seen == 4)
          end

          piece_index if numbers_seen == 4
        end

        def hex_digit(code_point)
          HEX_DIGITS[code_point] if code_point
        end

        def decimal_digit(code_point)
          code_point - 0x30 if code_point&.between?(0x30, 0x39)
        end

        # https://url.spec.whatwg.org/#concept-ipv6-serializer
        def serialize(address)
          compress = compressed_piece_index(address)
          output = +""
          ignore0 = false
          address.each_with_index do |piece, index|
            next if ignore0 && piece.zero?

            ignore0 = false
            if compress == index
              output << ((index == 0) ? "::" : ":")
              ignore0 = true
              next
            end
            output << piece.to_s(16)
            output << ":" if index != 7
          end
          output
        end

        # The index of the first of the longest runs of 2 or more zero pieces, or nil.
        def compressed_piece_index(address)
          best_index = nil
          best_size = 1
          index = 0
          while index < 8
            size = 0
            size += 1 while (index + size < 8) && address[index + size].zero?
            if size > best_size
              best_index = index
              best_size = size
            end
            index += [size, 1].max
          end
          best_index
        end
      end
    end
  end
end
