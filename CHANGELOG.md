# CHANGELOG

## [Unreleased]

- `normalize: true` gives each match `normalized_url`: the URL after the trim, as a browser gives the URL
  of a link of an HTML page. It decodes each HTML entity, lowercases the scheme and the host, writes a host that
  is not ASCII in punycode, resolves `..`, removes the default port and percent-encodes, with the query in the
  encoding of the text. A URL with no scheme, such as from `www.`, gets `http://`.
- The option finds the same URLs as without it. A normalization that can not be performed, such as of a port
  past 65535 or of a host with a forbidden character, is skipped: that part stays as the text writes it, and each
  other part is normalized. The README lists each normalization.
- The option is off by default. `match.url` stays the URL as the text writes it, at `match.range`, and
  `match.to_s` gives the normalized URL.
- The gem depends on uri-idna, for the hosts that are not ASCII.
- `url_extract/normalize` loads the normalization ahead. It loads only for an extractor with the option.

## [0.1.1] - 2026-11-26

- The default `trim` list removes the closing quotes `'`, `’`, `”`, `»` and `›` from the end of a URL.
  A quote inside a URL stays, as in `https://en.wikipedia.org/wiki/Hawai'i`.

## [0.1.0] - 2026-11-26

- Initial release: `UrlExtract.scan` (or `UrlExtract.(text)`) and `UrlExtract.new` find each URL
  in a plain text, with its position. They trim punctuation, keep only paired brackets, and read non-ASCII,
  localhost and IP URLs, in linear time with no dependencies.
- `url_extract/encodings` reads a text in an encoding other than UTF-8. It loads only for such a text.
