# frozen_string_literal: true

require_relative "named_character_references"

class UrlExtract
  module Normalization # :nodoc: all
    # Decodes the character references of a URL, as a browser reads the value of an attribute, such as `href`:
    # https://html.spec.whatwg.org/multipage/parsing.html#character-reference-state
    #
    # - A named reference with its `;`, such as `&amp;` or `&eacute;`, gives its characters.
    # - A named reference with no `;`, such as `&amp`, gives its characters only for a name that HTML reads
    #   with no `;`, and not before `=`: the `&copy` of `?a=1&copy=2` stays, as in an attribute.
    # - A numeric reference, such as `&#38;` or `&#x26;`, gives its character, with or without its `;`.
    #   As in a browser, 0, a surrogate and a number past U+10FFFF give U+FFFD, and 0x80 to 0x9F give
    #   the characters of Windows-1252: `&#150;` gives `–`.
    # - Each other `&` stays.
    module CharacterReferences # :nodoc: all
      # A reference: `&#x` and hex digits, `&#` and decimal digits, or `&` and a name. A name with no `;`
      # is not before `=`, and the possessive quantifiers keep the regexp from reading a shorter name.
      REFERENCE = /&(?:#[xX](\h++);?|#(\d++);?|([A-Za-z][A-Za-z0-9]*+)(?:(;)|(?!=)))/
      REPLACEMENT_CHARACTER = "\u{FFFD}"
      MAX_CODE_POINT = 0x10FFFF
      SURROGATES = (0xD800..0xDFFF)
      # https://html.spec.whatwg.org/multipage/parsing.html#numeric-character-reference-end-state
      WINDOWS_1252 = {
        0x80 => "\u{20AC}", 0x82 => "\u{201A}", 0x83 => "\u{0192}", 0x84 => "\u{201E}", 0x85 => "\u{2026}",
        0x86 => "\u{2020}", 0x87 => "\u{2021}", 0x88 => "\u{02C6}", 0x89 => "\u{2030}", 0x8A => "\u{0160}",
        0x8B => "\u{2039}", 0x8C => "\u{0152}", 0x8E => "\u{017D}", 0x91 => "\u{2018}", 0x92 => "\u{2019}",
        0x93 => "\u{201C}", 0x94 => "\u{201D}", 0x95 => "\u{2022}", 0x96 => "\u{2013}", 0x97 => "\u{2014}",
        0x98 => "\u{02DC}", 0x99 => "\u{2122}", 0x9A => "\u{0161}", 0x9B => "\u{203A}", 0x9C => "\u{0153}",
        0x9E => "\u{017E}", 0x9F => "\u{0178}"
      }.freeze

      class << self
        # Returns the URL, a UTF-8 string, with each reference decoded.
        def decode(url)
          return url unless url.include?("&") && url.match?(REFERENCE)

          url.gsub(REFERENCE) do
            reference = Regexp.last_match
            characters(reference) || reference[0]
          end
        end

        private

        # Returns the characters of the reference, or nil for a name that HTML does not have.
        def characters(reference)
          if (hex_digits = reference[1])
            numeric(hex_digits.to_i(16))
          elsif (decimal_digits = reference[2])
            numeric(decimal_digits.to_i)
          else
            NAMED_CHARACTER_REFERENCES["#{reference[3]}#{reference[4]}"]
          end
        end

        def numeric(code_point)
          return REPLACEMENT_CHARACTER if code_point.zero? || (code_point > MAX_CODE_POINT) || SURROGATES.cover?(code_point)

          WINDOWS_1252.fetch(code_point) { code_point.chr(Encoding::UTF_8) }
        end
      end
    end
  end
end
