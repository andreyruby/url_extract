# frozen_string_literal: true

class UrlExtract
  # A URL that the extractor found in a text:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x").first # => #<UrlExtract::Match url="https://example.com/x" range=4...25>
  # ```
  class Match
    # Returns the URL as the text writes it, the part of the text at the range, with each option.
    # In HTML it can hold a character reference, such as `&amp;`:
    #
    # ```ruby
    # UrlExtract.scan("See https://example.com/x").first.url                     # => "https://example.com/x"
    # UrlExtract.scan(%(<a href="https://example.com/x?a=1&amp;b=2">)).first.url # => "https://example.com/x?a=1&amp;b=2"
    # ```
    attr_reader :url

    # Returns the URL as a browser normalizes it, with `normalize: true`:
    #
    # ```ruby
    # match = UrlExtract.scan(%(<a href="HTTPS://Example.com/x?a=1&amp;b=2">), normalize: true).first
    # match.normalized_url # => "https://example.com/x?a=1&b=2"
    # match.url            # => "HTTPS://Example.com/x?a=1&amp;b=2"
    # ```
    #
    # With `normalize: false`, the default, returns nil:
    #
    # ```ruby
    # UrlExtract.scan("See https://example.com/x").first.normalized_url # => nil
    # ```
    attr_reader :normalized_url

    # Returns the place of the URL in the text, in characters:
    #
    # ```ruby
    # match = UrlExtract.scan("See https://example.com/x").first
    # match.range             # => 4...25
    # match.text[match.range] # => "https://example.com/x"
    # ```
    #
    # To replace the URLs of a text, go from the last match to the first: a replacement changes the length
    # of the text, and moves each URL after it:
    #
    # ```ruby
    # text = "See https://example.com/x and https://example.org/y"
    # UrlExtract.scan(text).reverse_each { |match| text[match.range] = "<FILTERED>" }
    # text # => "See <FILTERED> and <FILTERED>"
    # ```
    attr_reader :range

    # Returns a frozen copy of the text, as it was when the extractor read it. The matches of one text share it:
    #
    # ```ruby
    # text = +"See https://example.com/x"
    # match = UrlExtract.scan(text).first
    # text << " More."
    # match.text         # => "See https://example.com/x"
    # match.text.frozen? # => true
    # ```
    attr_reader :text

    # The extractor makes each match, from the index of the URL in the text.
    def initialize(url, index, text, normalized_url = nil)
      @url = url
      @normalized_url = normalized_url
      @range = index...(index + url.length)
      @text = text
    end

    # call-seq:
    #   to_s -> string
    #
    # Returns the URL:
    #
    # ```ruby
    # match = UrlExtract.scan("See https://example.com/x").first
    # "Link: #{match}" # => "Link: https://example.com/x"
    # ```
    #
    # With `normalize: true`, returns the normalized URL:
    #
    # ```ruby
    # match = UrlExtract.scan("See HTTPS://Example.com/x", normalize: true).first
    # "Link: #{match}" # => "Link: https://example.com/x"
    # ```
    def to_s
      normalized_url || url
    end

    # call-seq:
    #   inspect -> string
    #
    # Returns a string that shows the URL and the range, and not the text, which can be large:
    #
    # ```ruby
    # UrlExtract.scan("See https://example.com/x").first # => #<UrlExtract::Match url="https://example.com/x" range=4...25>
    # ```
    #
    # With `normalize: true`, it shows the normalized URL too:
    #
    # ```ruby
    # UrlExtract.scan("See HTTPS://Example.com/x", normalize: true).first
    # # => #<UrlExtract::Match url="HTTPS://Example.com/x" normalized_url="https://example.com/x" range=4...25>
    # ```
    def inspect
      normalized = normalized_url ? " normalized_url=#{normalized_url.inspect}" : ""
      "#<#{self.class} url=#{url.inspect}#{normalized} range=#{range.inspect}>"
    end
  end
end
