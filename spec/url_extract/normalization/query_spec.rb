# frozen_string_literal: true

require "url_extract/normalization/query"

RSpec.describe UrlExtract::Normalization::Query do
  describe ".encoding" do
    def encoding(text_encoding, scheme = "https", special: true)
      described_class.encoding(text_encoding, scheme, special)
    end

    it "is the encoding of the text, for a special scheme" do
      expect(encoding(Encoding::Windows_1251)).to eq Encoding::Windows_1251
      expect(encoding(Encoding::Shift_JIS, "file")).to eq Encoding::Shift_JIS
    end

    it "is UTF-8 for ws, wss and a scheme that is not special" do
      expect(encoding(Encoding::Windows_1251, "ws")).to eq Encoding::UTF_8
      expect(encoding(Encoding::Windows_1251, "wss")).to eq Encoding::UTF_8
      expect(encoding(Encoding::Windows_1251, "foo", special: false)).to eq Encoding::UTF_8
    end

    it "is UTF-8 for a text in UTF-16, US-ASCII or bytes, as no page has such an output encoding" do
      [Encoding::UTF_16LE, Encoding::UTF_16BE, Encoding::US_ASCII, Encoding::BINARY].each do |text_encoding|
        expect(encoding(text_encoding)).to eq Encoding::UTF_8
      end
    end
  end

  describe ".encode" do
    def encode(query, special: true, encoding: Encoding::UTF_8)
      described_class.encode("?#{query}#", 1, query.bytesize + 1, special, encoding)
    end

    it "percent-encodes the special-query set, with ', for a special scheme, and the query set for another" do
      expect(encode("a b'\"<>é")).to eq "a%20b%27%22%3C%3E%C3%A9"
      expect(encode("a b'\"<>é", special: false)).to eq "a%20b'%22%3C%3E%C3%A9"
    end

    it "encodes in the encoding, with &#number; for a character that it does not have" do
      expect(encode("я😀", encoding: Encoding::Windows_1251)).to eq "%FF%26%23128512%3B"
    end
  end
end
