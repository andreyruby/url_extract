# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # The first steps of the basic URL parser of the URL Standard: it removes each C0 control and space at the
    # ends of the input, and each tab and newline in it: https://url.spec.whatwg.org/#concept-basic-url-parser
    #
    #   InputTrimmer.call(" \u0001http://exa\tmple.com/\n") # => "http://example.com/"
    #
    # It gives back the input itself when it has nothing to remove.
    module InputTrimmer # :nodoc: all
      TAB_OR_NEWLINE = /[\t\n\r]/
      # The C0 controls and the space are the bytes up to 0x20, in UTF-8 and in ASCII.
      LAST_TRIMMED_BYTE = 0x20

      def self.call(input)
        input = input.delete("\t\n\r") if input.match?(TAB_OR_NEWLINE)
        start = 0
        finish = input.bytesize
        start += 1 while (start < finish) && (input.getbyte(start) <= LAST_TRIMMED_BYTE)
        finish -= 1 while (finish > start) && (input.getbyte(finish - 1) <= LAST_TRIMMED_BYTE)
        (finish - start == input.bytesize) ? input : input.byteslice(start, finish - start)
      end
    end
  end
end
