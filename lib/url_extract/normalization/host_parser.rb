# frozen_string_literal: true

require_relative "percent_encoding"
require_relative "domain_to_ascii"
require_relative "ipv4_parser"
require_relative "ipv6_parser"
require_relative "opaque_host_parser"

class UrlExtract
  module Normalization # :nodoc: all
    # Parses the host of a URL and serializes it, as the host parser of the URL Standard:
    # https://url.spec.whatwg.org/#host-parsing
    #
    # It gives each kind of host to its own parser, and returns the host as a URL writes it, or nil when
    # the standard fails the host:
    #
    # - a host in brackets goes to `Ipv6Parser`: `[0:0::1]` gives `[::1]`
    # - the host of a scheme that is not special, such as `foo://`, goes to `OpaqueHostParser`
    # - a domain is percent-decoded, and goes to `DomainToAscii`: `EXAMPLE.com` gives `example.com`, and
    #   `bücher.de` gives `xn--bcher-kva.de`
    # - then a domain that ends in a number goes to `Ipv4Parser`: `0x7f.1` gives `127.0.0.1`
    module HostParser # :nodoc: all
      # https://url.spec.whatwg.org/#forbidden-domain-code-point
      FORBIDDEN_DOMAIN = %r{[\u0000-\u001F #%/:<>?@\[\\\]^|\u007F]}

      def self.call(input, opaque)
        return (input.end_with?("]") ? Ipv6Parser.call(input) : nil) if input.start_with?("[")
        return OpaqueHostParser.call(input) if opaque

        ascii_domain = DomainToAscii.call(PercentEncoding.decode(input))
        return if ascii_domain.nil? || ascii_domain.match?(FORBIDDEN_DOMAIN)

        Ipv4Parser.ends_in_number?(ascii_domain) ? Ipv4Parser.call(ascii_domain) : ascii_domain
      end
    end
  end
end
