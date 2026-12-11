# UrlExtract

Find and extract URLs from plain text:

- Trims punctuation
- Reads non-ASCII URLs, such as `https://ru.wikipedia.org/wiki/Привет`
- Keeps only paired brackets
- Gives the position of each URL
- Normalizes each URL as a browser does, by the URL Standard (an option)
- Reads localhost and IP URLs
- Thread-safe and Ractor-ready
- Linear time, and one dependency: [uri-idna](https://github.com/skryukov/uri-idna), for the hosts of `normalize`

## Usage

```ruby
UrlExtract.scan("See https://example.com/x").map(&:url)
# => ["https://example.com/x"]
```

`UrlExtract.scan` returns an enumerable of the matches, so each `Enumerable` method works:
`each`, `map`, `first(3)`, `to_a`, `count`, `all?` and the others. It reads the text only as far as it needs:
`first(3)` stops at the third URL.

`UrlExtract.(text)` is short for `UrlExtract.scan(text)`:

```ruby
UrlExtract.("See https://example.com/x, https://example.org/y and https://example.net/z").first(2).map(&:url)
# => ["https://example.com/x", "https://example.org/y"]
```

```ruby
UrlExtract.scan("See https://example.com/x").each do |match|
  match.url   # => "https://example.com/x"
  match.range # => 4...25
  match.text  # => "See https://example.com/x"
end
```

To replace URLs, always use `reverse_each`. A replacement changes the length of the text and moves each match
after it; from the last match to the first, each range still points at its URL:

```ruby
text = "See https://example.com/x and https://example.org/y"
UrlExtract.scan(text).reverse_each do |match|
  text[match.range] = %(<a href="#{match.url}">#{match.url}</a>)
end
puts text
# See <a href="https://example.com/x">https://example.com/x</a> and <a href="https://example.org/y">https://example.org/y</a>
```

## Options

The defaults are a great start: try them first, and change an option only when a text needs it.

```ruby
default_options = {
  prefixes: %w[https:// http://],         # what starts a URL
  max_bytesize: 8000,                     # the largest URL, in bytes
  trim: %w[? ! . , : ; * _ ~ ' ’ ” » ›],  # the strings to remove from the end of a URL
  trim_html_entities: true,               # remove an HTML entity from the end of a URL
  trim_brackets: true,                    # remove a bracket with no partner from the end of a URL
  normalize: false,                       # give each URL as a browser gives a link of an HTML page too
  on_encoding_error: :warn                # a text not readable as UTF-8 gives no match, and a warning
}

UrlExtract.scan(text)

# same as
UrlExtract.scan(text, **default_options)
```

Each option, with examples:

```ruby
# :prefixes - what starts a URL; www. and localhost: only at the start of a word
text = "See www.example.com, localhost:3000/x and https://example.com/x"
UrlExtract.scan(text).map(&:url)
# => ["https://example.com/x"]

UrlExtract.scan(text, prefixes: %w[https:// http:// www. localhost:]).map(&:url)
# => ["www.example.com", "localhost:3000/x", "https://example.com/x"]

# :max_bytesize - the largest URL, in bytes; a longer URL gives no match, and nil sets no limit
UrlExtract.scan("https://example.com/x https://example.com/very/long/path", max_bytesize: 25).map(&:url)
# => ["https://example.com/x"]

UrlExtract.scan("https://example.com/x https://example.com/very/long/path", max_bytesize: nil).map(&:url)
# => ["https://example.com/x", "https://example.com/very/long/path"]

# :trim - the strings to remove from the end of a URL
UrlExtract.scan("See https://example.com/x.", trim: []).map(&:url)
# => ["https://example.com/x."]

UrlExtract.scan("See https://example.com/x...", trim: %w[...]).map(&:url)
# => ["https://example.com/x"]

# :trim_html_entities - false keeps an HTML entity at the end of a URL
UrlExtract.scan("&quot;https://example.com/x&quot;", trim_html_entities: false).map(&:url)
# => ["https://example.com/x&quot;"]

# :trim_brackets - false keeps a bracket with no partner at the end of a URL
UrlExtract.scan("(https://example.com/x)", trim_brackets: false).map(&:url)
# => ["https://example.com/x)"]

# :normalize - true gives each match the URL as a browser gives a link of an HTML page, its a.href
UrlExtract.scan(%(<a href="HTTPS://Bücher.example:443/a/../b?q=r&eacute;sum&eacute;&amp;c=1">), normalize: true).map(&:normalized_url)
# => ["https://xn--bcher-kva.example/b?q=r%C3%A9sum%C3%A9&c=1"]

# :on_encoding_error - a text not readable as UTF-8 gives no match; :warn also warns
UrlExtract.scan("https://example.com/\xFF").to_a
# => []

UrlExtract.scan("https://example.com/\xFF", on_encoding_error: :skip).to_a
# => []

UrlExtract.scan("https://example.com/\xFF", on_encoding_error: :raise)
# raises UrlExtract::EncodingError
```

## Raised errors

A text that can not be read as UTF-8 gives no match, and a warning:

```ruby
UrlExtract.scan("https://example.com/\xFF").to_a
# => []
# warning: url_extract: Invalid text: can not be read as UTF-8 (encoding UTF-8, index 20)
# [hint] Provide a valid UTF-8 string
```

To get an error instead, set `on_encoding_error: :raise`:

```ruby
UrlExtract.scan("https://example.com/\xFF", on_encoding_error: :raise)
# UrlExtract::EncodingError: Invalid text: can not be read as UTF-8 (encoding UTF-8, index 20)
# [hint] Provide a valid UTF-8 string
```

## Corner cases

```ruby
# Punctuation after a URL
UrlExtract.scan("Is it https://example.com/x?!").map(&:url)
# => ["https://example.com/x"]

# Brackets around a URL, and the URL's own brackets
UrlExtract.scan("(See https://en.wikipedia.org/wiki/Ruby_(programming_language))").map(&:url)
# => ["https://en.wikipedia.org/wiki/Ruby_(programming_language)"]

# Quotes around a URL, and the URL's own quote
UrlExtract.scan("See 'https://example.com/x' and «https://en.wikipedia.org/wiki/Hawai'i»").map(&:url)
# => ["https://example.com/x", "https://en.wikipedia.org/wiki/Hawai'i"]

# An HTML entity around a URL
UrlExtract.scan("&quot;https://example.com/x&quot;").map(&:url)
# => ["https://example.com/x"]

# A character reference in a URL, as in an HTML attribute
UrlExtract.scan('<a href="https://example.com/x?a=1&amp;b=2">').map(&:url)
# => ["https://example.com/x?a=1&amp;b=2"]

# The same reference, normalized as a browser reads it: the URL stays as the text writes it
match = UrlExtract.scan('<a href="https://example.com/x?a=1&amp;b=2">', normalize: true).first
match.normalized_url # => "https://example.com/x?a=1&b=2"
match.url            # => "https://example.com/x?a=1&amp;b=2"
"Link: #{match}"     # => "Link: https://example.com/x?a=1&b=2"

# An entity name with no ";" decodes only if HTML reads it so, and not before "=", as in an attribute
UrlExtract.scan("https://example.com/a&#150;b?x=1&copy=2", normalize: true).map(&:normalized_url)
# => ["https://example.com/a%E2%80%93b?x=1&copy=2"]

# Normalized: a URL with no scheme gets http://
UrlExtract.scan("See www.example.com/x", prefixes: %w[www.], normalize: true).map(&:normalized_url)
# => ["http://www.example.com/x"]

# Normalized: a browser reads http:\\ as http://, and a listed prefix matches it
UrlExtract.scan("See http:\\\\example.com/x", prefixes: ["http://", "http:\\\\"], normalize: true).map(&:normalized_url)
# => ["http://example.com/x"]

# Normalized: in a URL that a browser fails, the port or the host that fails stays as the text writes it
UrlExtract.scan("See HTTPS://Example.com:99999/a/../x", normalize: true).map(&:normalized_url)
# => ["https://example.com:99999/x"]

# Non-ASCII characters
UrlExtract.scan("https://ru.wikipedia.org/wiki/Привет").map(&:url)
# => ["https://ru.wikipedia.org/wiki/Привет"]

# A space that is not ASCII ends a URL
UrlExtract.scan("https://example.com/x\u00A0y").map(&:url)
# => ["https://example.com/x"]

# An IP address or localhost as the host
UrlExtract.scan("Open http://127.0.0.1:8080/x, http://[::1]:3000/ or http://localhost:3000").map(&:url)
# => ["http://127.0.0.1:8080/x", "http://[::1]:3000/", "http://localhost:3000"]

# A scheme in capital letters
UrlExtract.scan("HTTPS://EXAMPLE.COM/x").map(&:url)
# => ["HTTPS://EXAMPLE.COM/x"]

# A URL in a URL is one URL
UrlExtract.scan("https://example.com/x?u=https://example.org/y").map(&:url)
# => ["https://example.com/x?u=https://example.org/y"]

# www. at the start of a word only
UrlExtract.scan("www.example.com xwww.example.org", prefixes: %w[www.]).map(&:url)
# => ["www.example.com"]

# Each URL at each place, with repeats
UrlExtract.scan("https://example.com/x and https://example.com/x").map(&:url)
# => ["https://example.com/x", "https://example.com/x"]

# The first URLs only: reads the text up to the second
UrlExtract.scan("https://example.com https://example.org https://example.net").first(2).map(&:url)
# => ["https://example.com", "https://example.org"]

# A text in another encoding: the range in that text
UrlExtract.scan("Привет https://example.com/путь".encode(Encoding::Windows_1251)).first.range
# => 7...31
```

## Normalize

`normalize: true` gives each URL as a browser gives the URL of a link of an HTML page, its `a.href`:
it decodes each HTML entity as the [HTML Standard][html-references] reads an `href`, and then parses the URL
by the [URL Standard](https://url.spec.whatwg.org/), which Chrome, Firefox and Safari follow. The parser passes
each URL test of the [web-platform-tests](https://github.com/web-platform-tests/wpt/tree/master/url) that has
no base URL. The query is in the encoding of the text, as a page in that encoding sends it.

Each match keeps `url`, the URL as the text writes it at `range`, and gets `normalized_url`, which `to_s` gives.
A plain text reads as HTML too: a URL that holds `&amp;` gets `&`. The option finds the same URLs as without it.

```ruby
UrlExtract.scan(%(<a href="HTTPS://Bücher.example:443/a/./b/../c?q=r&eacute;sum&eacute;&amp;x=1#top">), normalize: true).first.normalized_url
# => "https://xn--bcher-kva.example/a/c?q=r%C3%A9sum%C3%A9&x=1#top"
```

### What it normalizes

In this order, as a browser reads a link:

1. **HTML entities** are decoded, as the HTML Standard reads an `href`: `&amp;` gives `&`, `&eacute;` gives `é`,
   and `&#38;` gives `&`. A name with no `;`, such as `&amp`, is decoded only where HTML reads it so.
2. **`http://`** is added to a URL with no scheme, such as from the prefixes `www.` and `localhost:`.
3. **Control characters and spaces** at the ends are removed, and so are tabs and newlines inside.
4. **The scheme** is lowercased: `HTTPS:` gives `https:`.
5. **The username and the password** are percent-encoded.
6. **The host**: a domain is percent-decoded and lowercased, and a domain that is not ASCII is written in punycode:
   `Bücher.example` gives `xn--bcher-kva.example`. An IPv4 address in any form gives its four decimal numbers:
   `0x7f.1` gives `127.0.0.1`. An IPv6 address is lowercased and compressed: `[0:0::1]` gives `[::1]`.
7. **The port**: the default port of the scheme is removed, as `:443` of `https:`, and so are leading zeros.
8. **The path**: the `.` and `..` segments are resolved, so `/a/./b/../c` gives `/a/c`, and an empty path gets `/`.
   A control character, a space, `"`, `<`, `>`, `^`, `` ` ``, `{`, `}` and each character that is not ASCII
   are percent-encoded.
9. **The query**: a control character, a space, `"`, `<`, `>`, `'` and each character that is not ASCII are
   percent-encoded, in the encoding of the text, as a page in that encoding sends it: `я` gives `%D1%8F` in
   UTF-8, and `%FF` in Windows-1251.
10. **The fragment**: a control character, a space, `"`, `<`, `>`, `` ` `` and each character that is not ASCII
    are percent-encoded.

### What it skips

A normalization that can not be performed is skipped: the part it is for stays as the text writes it, and each
other normalization is still performed. A browser fails such a URL, and gives no link. Only the host and the port
can fail:

- a port that is not a number, or is past 65535, such as `:99999`
- a host with a forbidden character, such as a space or `%` after its percent-decoding: `a%20b.example`
- an IPv4 address with a number out of range, such as `1.2.3.256`, or a broken IPv6 address, such as `[::1`
- a domain that IDNA fails, such as one with a punycode label that decodes to no valid label
- an empty host, as in `https://user@/x`

A part that stays gets only its control characters and its characters that are not ASCII percent-encoded, so
`normalized_url` is ASCII:

```ruby
UrlExtract.scan("See HTTPS://Ex%41mple.com:99999/a/../b and https://1.2.3.256/a/../b", normalize: true).map(&:normalized_url)
# => ["https://example.com:99999/b", "https://1.2.3.256/b"]
```

A `\` ends a URL, as without the option, though a browser reads it as `/` in a link: in a text, a `\` is far
more often an escape, as the `\n` of JSON. A `\` that an entity gives, `&#92;`, reads as `/`.

### Hosts that are not ASCII

A host that is not ASCII goes to [uri-idna](https://github.com/skryukov/uri-idna), which loads at the first such
host. Its tables are of Unicode 15.1, so a host with a character that Unicode 16 or later changed, such as
a capital Georgian letter, can differ from a browser. The conversion needs `String#unicode_normalize`, which Ruby
runs only in the main Ractor: in another Ractor, such a host raises `Ractor::IsolationError`. On Ruby 3.3,
a Ractor can not load a gem: there, `require "url_extract/normalize"` in the main Ractor before the first Ractor
that normalizes.

[html-references]: https://html.spec.whatwg.org/multipage/parsing.html#character-reference-state

## Security

The gem finds URLs and does not check where they lead. Before your server fetches a URL from untrusted
user-generated text, protect it from [SSRF](https://owasp.org/www-community/attacks/Server_Side_Request_Forgery):
a URL can lead to `localhost`, a private network, or a cloud metadata address.

## Development

Run `bin/setup` to install the dependencies, and `bundle exec rake` to run the specs and Standard.

## License

The gem is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
