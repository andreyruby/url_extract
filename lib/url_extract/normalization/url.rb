# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # A URL that `UrlParser` parsed, the URL record of the URL Standard, and its serializer:
    # https://url.spec.whatwg.org/#concept-url
    #
    # - scheme: the scheme in lowercase, such as `https`
    # - credentials: the `Credentials`, or nil
    # - host: the serialized host, such as `example.com` or `[::1]`, the empty host of a file URL, or nil
    # - port: the port, or nil for none or the default port of the scheme
    # - path: the `Path`
    # - query, fragment: each percent-encoded, with no `?` or `#`, or nil
    #
    # Its `to_s` is the URL as a browser gives it, such as `https://user@example.com:8080/x?a=1#b`. With no host,
    # it has no `//`, as `mailto:user@example.com`.
    Url = Struct.new(:scheme, :credentials, :host, :port, :path, :query, :fragment) do
      # https://url.spec.whatwg.org/#concept-url-serializer
      def to_s
        output = "#{scheme}:"
        if host
          output << "//"
          credentials&.serialize(output)
          output << host
          output << ":" << port.to_s if port
        end
        path.serialize(output, host)
        output << "?" << query if query
        output << "#" << fragment if fragment
        output
      end
    end
  end
end
