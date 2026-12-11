# frozen_string_literal: true

require "url_extract/normalize"

RSpec.describe UrlExtract::Normalization::Normalizer do
  subject { described_class.new(schemeless_regexp) }

  let(:schemeless_regexp) { nil }

  it "is frozen, so each Ractor can share it", if: defined?(Ractor) do
    expect(Ractor.shareable?(described_class.new(/\Awww\./i))).to be true
  end

  it "decodes the character references first, as a browser reads an href, then normalizes the URL as a browser" do
    expect(subject.call("HTTP://a.com/?a&amp&copy.&nbsp/", Encoding::UTF_8)).to eq "http://a.com/?a&%C2%A9.%C2%A0/"
  end

  it "keeps a port or a host that a browser fails as written, and normalizes each other part" do
    expect(subject.call("HTTP://Example.com:99999/a/../x?a&amp;b", Encoding::UTF_8)).to eq "http://example.com:99999/x?a&b"
    expect(subject.call("http://[::1/x", Encoding::UTF_8)).to eq "http://[::1/x"
  end

  it "encodes the query in the encoding of the text, as a page in that encoding, and gives the URL in it" do
    url = subject.call("http://example.com/я?я", Encoding::Windows_1251)

    expect(url).to eq "http://example.com/%D1%8F?%FF".encode(Encoding::Windows_1251)
    expect(url.encoding).to eq Encoding::Windows_1251
  end

  it "reads a URL of ASCII characters in another encoding" do
    expect(subject.call("HTTP://example.com/x".encode(Encoding::US_ASCII), Encoding::US_ASCII)).to eq "http://example.com/x"
  end

  it "encodes the query in UTF-8 for a text in UTF-16, US-ASCII or bytes" do
    [Encoding::UTF_16LE, Encoding::US_ASCII, Encoding::BINARY].each do |encoding|
      expect(subject.call("http://example.com/?&#1103;", encoding)).to eq "http://example.com/?%D1%8F".encode(encoding)
    end
  end

  context "with a URL with no scheme" do
    let(:schemeless_regexp) { /\A(?:www\.|localhost:)/i }

    it "adds http:// to it" do
      expect(subject.call("WWW.example.com", Encoding::UTF_8)).to eq "http://www.example.com/"
      expect(subject.call("localhost:3000/x", Encoding::UTF_8)).to eq "http://localhost:3000/x"
      expect(subject.call("https://example.com", Encoding::UTF_8)).to eq "https://example.com/"
    end
  end
end
