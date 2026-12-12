# frozen_string_literal: true

require "url_extract/normalization/percent_encoding"

RSpec.describe UrlExtract::Normalization::PercentEncoding do
  describe ".decode" do
    it "decodes each percent-encoded byte as UTF-8, and gives U+FFFD for a byte that is no character" do
      expect(described_class.decode("a%41%c3%a9%FFb")).to eq "aAé\u{FFFD}b"
    end

    it "keeps a % that is not before two hex digits" do
      expect(described_class.decode("a%4g%%41%")).to eq "a%4g%A%"
    end

    it "gives back the input itself when it has no %" do
      input = +"example.com"

      expect(described_class.decode(input)).to equal input
    end
  end

  describe ".append_byte" do
    it "percent-encodes a byte of the set and each byte that is not ASCII, and keeps another" do
      output = +""
      [0x61, 0x20, 0x7F, 0xC3].each { |byte| described_class.append_byte(output, byte, described_class::PATH) }

      expect(output).to eq "a%20%7F%C3"
    end
  end
end
