# frozen_string_literal: true

require "strscan"

require_relative "url_extract/version"

# Finds each URL in a plain text, with its place in the text:
#
# ```ruby
# UrlExtract.scan("See https://example.com/x and https://example.com/x").map(&:url)
# # => ["https://example.com/x", "https://example.com/x"]
# ```
#
# The URLs are raw: each URL as the text writes it, at each place, so a URL can come more than one time.
# `UrlExtract.scan` describes the options, and `UrlExtract::Match` describes a match.
class UrlExtract
  include Enumerable

  # The error of a text that the extractor can not read as UTF-8: an invalid byte, a byte that is no character,
  # or an encoding that the extractor can not convert.
  #
  # It raises only with `on_encoding_error: :raise`. With the default, `:warn`, such a text gives no match
  # and warns, and with `:skip` it gives no match and says nothing:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x \xFF", on_encoding_error: :raise)
  # # UrlExtract::EncodingError: Invalid text: can not be read as UTF-8 (encoding UTF-8, index 26)
  # # [hint] Provide a valid UTF-8 string
  # ```
  #
  # It is an `ArgumentError`, as Ruby raises for an invalid byte. It is not Ruby's `::EncodingError`.
  class EncodingError < ArgumentError; end

  # The default options of an extractor. `UrlExtract.scan` describes each option.
  DEFAULTS = {
    prefixes: %w[https:// http://].freeze,
    # RFC 9110 recommends that HTTP software supports a URL of at least 8000 bytes:
    # https://www.rfc-editor.org/rfc/rfc9110#section-4.1
    max_bytesize: 8000,
    # The list of the "Autolinks (extension)" part of the GitHub Flavored Markdown Spec, with `;` and the closing quotes:
    # https://github.github.com/gfm/#autolinks-extension-
    trim: %w[? ! . , : ; * _ ~ ' ’ ” » ›].freeze,
    trim_html_entities: true,
    trim_brackets: true,
    normalize: false,
    on_encoding_error: :warn
  }.freeze

  # The longest part of the text that `inspect` shows.
  INSPECTED_TEXT_SIZE = 60
  private_constant :INSPECTED_TEXT_SIZE

  # call-seq:
  #   scan(text, **options) -> url_extract
  #
  # Returns an extractor of the URLs of the text: a `UrlExtract`, which is enumerable.
  # It reads the text only as far as a method of `Enumerable` asks: `first(2)` reads it up to the second URL:
  #
  # ```ruby
  # extractor = UrlExtract.scan("See https://example.com/x, https://example.org/y and https://example.net/z")
  # extractor.map(&:url)          # => ["https://example.com/x", "https://example.org/y", "https://example.net/z"]
  # extractor.first(2).map(&:url) # => ["https://example.com/x", "https://example.org/y"]
  # ```
  #
  # `UrlExtract.(text)` is the same:
  #
  # ```ruby
  # UrlExtract.("See https://example.com/x").map(&:url) # => ["https://example.com/x"]
  # ```
  #
  # Each option has its default in `DEFAULTS`.
  #
  # With `prefixes:`, what starts a URL. A prefix with `://` starts a URL at each place. Another prefix,
  # such as `www.`, starts a URL only at the start of a word, before a letter or a digit:
  #
  # ```ruby
  # text = "See www.example.com, localhost:3000/x and https://example.com/x"
  # UrlExtract.scan(text, prefixes: %w[www. localhost: https://]).map(&:url)
  # # => ["www.example.com", "localhost:3000/x", "https://example.com/x"]
  # ```
  #
  # With `max_bytesize:`, the largest size of a URL, in bytes. A longer URL gives no match, and no match
  # for a part of it. `nil` sets no limit:
  #
  # ```ruby
  # text = "See https://example.com/x and https://example.com/very/long/path"
  # UrlExtract.scan(text, max_bytesize: 25).map(&:url)  # => ["https://example.com/x"]
  # UrlExtract.scan(text, max_bytesize: nil).map(&:url) # => ["https://example.com/x", "https://example.com/very/long/path"]
  # ```
  #
  # With `trim:`, the strings to remove from the end of a URL. The default list holds punctuation and closing
  # quotes, and `[]` removes nothing:
  #
  # ```ruby
  # UrlExtract.scan("See 'https://example.com/x'").map(&:url)                       # => ["https://example.com/x"]
  # UrlExtract.scan("See https://example.com/x.", trim: []).map(&:url)              # => ["https://example.com/x."]
  # UrlExtract.scan("See https://example.com/x...»", trim: ["...", "»"]).map(&:url) # => ["https://example.com/x"]
  # ```
  #
  # With `trim_html_entities: true`, removes an HTML entity from the end of a URL, such as `&quot;`, `&#39;`
  # or `&#x27;`. An entity is one unit: the `;` of the `trim` list does not cut its end. `false` keeps it:
  #
  # ```ruby
  # text = "<p>&quot;https://example.com/x&quot;</p>"
  # UrlExtract.scan(text).map(&:url)                            # => ["https://example.com/x"]
  # UrlExtract.scan(text, trim_html_entities: false).map(&:url) # => ["https://example.com/x&quot;"]
  # ```
  #
  # With `trim_brackets: true`, removes from the end of a URL a closing bracket that the URL does not open,
  # and an opening bracket that the URL does not close. `false` removes no bracket:
  #
  # ```ruby
  # UrlExtract.scan("(See https://example.com/x) and https://en.wikipedia.org/wiki/Ruby_(programming_language)").map(&:url)
  # # => ["https://example.com/x", "https://en.wikipedia.org/wiki/Ruby_(programming_language)"]
  # UrlExtract.scan("(See https://example.com/x)", trim_brackets: false).map(&:url) # => ["https://example.com/x)"]
  # ```
  #
  # With `normalize: true`, gives each match the normalized URL too, `Match#normalized_url`: the URL after the trim,
  # as a browser gives the URL of a link of an HTML page, by the HTML and URL Standards. It decodes each HTML
  # entity, lowercases the scheme and the host, writes a host that is not ASCII in punycode, resolves `..`,
  # removes the default port, and percent-encodes spaces and characters that are not ASCII. `Match#url` stays
  # the URL as the text writes it:
  #
  # ```ruby
  # match = UrlExtract.scan(%(<a href="HTTPS://Bücher.example:443/a/../b?q=r&eacute;sum&eacute;&amp;c=1">), normalize: true).first
  # match.normalized_url # => "https://xn--bcher-kva.example/b?q=r%C3%A9sum%C3%A9&c=1"
  # match.url            # => "HTTPS://Bücher.example:443/a/../b?q=r&eacute;sum&eacute;&amp;c=1"
  # ```
  #
  # With `normalize: true`, a URL with no scheme, such as from the prefix `www.`, gets `http://`:
  #
  # ```ruby
  # UrlExtract.scan("See www.example.com/x", prefixes: %w[www.], normalize: true).first.normalized_url # => "http://www.example.com/x"
  # ```
  #
  # With `normalize: true`, the extractor finds the same URLs as without it. The README lists each normalization.
  # A normalization that can not be performed, such as of a port past 65535 or of a host with a forbidden
  # character, is skipped: that part stays as the text writes it, and each other part is normalized:
  #
  # ```ruby
  # UrlExtract.scan("See HTTPS://Example.com:99999/a/../x", normalize: true).first.normalized_url # => "https://example.com:99999/x"
  # ```
  #
  # With `normalize: true`, the query is in the encoding of the text, as a page in that encoding sends it.
  # A host that is not ASCII needs `String#unicode_normalize`, which Ruby runs only in the main Ractor.
  # In another Ractor, such a host raises `Ractor::IsolationError`. On Ruby 3.3, a Ractor can not load a gem:
  # there, `require "url_extract/normalize"` in the main Ractor before the first Ractor that normalizes.
  #
  # With `on_encoding_error:`, what a text that the extractor can not read as UTF-8 does. It gives no match,
  # and `:warn` warns at the line of the caller, `:skip` says nothing, and `:raise` raises
  # `UrlExtract::EncodingError` instead:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x \xFF").to_a                           # => []
  # # warning: url_extract: Invalid text: can not be read as UTF-8 (encoding UTF-8, index 26)
  # UrlExtract.scan("See https://example.com/x \xFF", on_encoding_error: :skip).to_a # => []
  # ```
  def self.scan(text, **)
    new(text, **)
  end

  class << self
    # The same as `UrlExtract.scan`, so `UrlExtract.(text)` works too.
    alias_method :call, :scan
  end

  # call-seq:
  #   new(text, **options) -> url_extract
  #
  # The same as `UrlExtract.scan`.
  def initialize(text, **options)
    @reader = Input::Reader.new(text, Rules.from(options))
  end

  # call-seq:
  #   each {|match| ... } -> self
  #   each -> enumerator
  #
  # With a block given, calls the block with each match, when the extractor finds it; returns `self`:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x and https://example.org/y").each { |match| p match.url }
  # # => "https://example.com/x"
  # # => "https://example.org/y"
  # ```
  #
  # With no block given, returns an enumerator:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x and https://example.org/y").each.next.url # => "https://example.com/x"
  # ```
  #
  # Each call reads the text again: call `to_a` to keep the matches.
  def each
    return to_enum(:each) unless block_given?

    text = @reader.text
    @reader.each_url { |url, index, normalized_url| yield Match.new(url, index, text, normalized_url) }
    self
  end

  # call-seq:
  #   inspect -> string
  #
  # Returns a string that shows the start of the text, and not the rules of the options:
  #
  # ```ruby
  # UrlExtract.scan("See https://example.com/x") # => #<UrlExtract text="See https://example.com/x">
  # ```
  #
  # A text that the extractor can not read shows as nil:
  #
  # ```ruby
  # UrlExtract.scan("\xFF", on_encoding_error: :skip) # => #<UrlExtract text=nil>
  # ```
  def inspect
    shown = @reader.text.inspect
    shown = "#{shown[0, INSPECTED_TEXT_SIZE]}..." if shown.length > INSPECTED_TEXT_SIZE
    "#<#{self.class} text=#{shown}>"
  end
end

require_relative "url_extract/match"
require_relative "url_extract/scanner"
require_relative "url_extract/input/encoding_error_policy"
require_relative "url_extract/input/reader"
require_relative "url_extract/trimming/ending_entity_size"
require_relative "url_extract/trimming/ending_string_size"
require_relative "url_extract/trimming/index_after_last_paired_bracket"
require_relative "url_extract/trimming/trim"
require_relative "url_extract/validations/failure"
require_relative "url_extract/validations/options"
require_relative "url_extract/validations/text"

# Last: it builds the rules of the default options with the classes above.
require_relative "url_extract/rules"
