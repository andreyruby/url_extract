# frozen_string_literal: true

class UrlExtract
  module Normalization # :nodoc: all
    # Gives the ASCII form of a domain, as the domain to ASCII of the URL Standard with beStrict false:
    # https://url.spec.whatwg.org/#concept-domain-to-ascii
    #
    # An ASCII domain only gets lowercased, even with a label such as `xn--pokxncvks` that is not valid punycode,
    # as the web-platform-tests expect. Another domain goes to UTS #46 ToASCII, which the uri-idna gem runs:
    #
    #   DomainToAscii.call("EXAMPLE.com")    # => "example.com"
    #   DomainToAscii.call("Bücher.example") # => "xn--bcher-kva.example"
    #   DomainToAscii.call("\u00AD")         # => nil
    #
    # Returns nil when IDNA fails the domain, or gives an empty one. It is the only part of the normalization
    # that uses uri-idna, and loads it at the first domain that is not ASCII: a text of ASCII hosts never loads it.
    module DomainToAscii # :nodoc: all
      UPPERCASE = /[A-Z]/

      class << self
        def call(domain)
          result = if !domain.ascii_only?
            idna_to_ascii(domain)
          elsif domain.match?(UPPERCASE)
            domain.downcase
          else
            domain
          end
          result unless result.nil? || result.empty?
        end

        private

        # The uri-idna gem loads here, at the first domain that is not ASCII. Its punycode decoder can give a string
        # that is not valid UTF-8 for a label such as `xn--8b9bscx9u`, and then it raises ArgumentError: that is
        # a domain that IDNA fails too.
        def idna_to_ascii(domain)
          defined?(URI::IDNA) || require("uri/idna")
          URI::IDNA.whatwg_to_ascii(domain, be_strict: false)
        rescue URI::IDNA::Error, ArgumentError
          nil
        end
      end
    end
  end
end
