# frozen_string_literal: true

require "url_extract/normalization/ipv4_parser"

RSpec.describe UrlExtract::Normalization::Ipv4Parser do
  it "reads a domain that ends in a number, before a dot at the end" do
    expect(%w[1.2.3.4 a.1 a.0x a.0X1f 1. a.1.].map { |domain| described_class.ends_in_number?(domain) }).to all be true
    expect(%w[a 1.a a.1a a.0x1g 1.. .].map { |domain| described_class.ends_in_number?(domain) }).to all be false
  end

  it "parses decimal, hex and octal numbers, and fills the bytes left with the last number" do
    expect(described_class.call("192.168.0.1")).to eq "192.168.0.1"
    expect(described_class.call("0xC0.0250.0.1")).to eq "192.168.0.1"
    expect(described_class.call("0x7f.1")).to eq "127.0.0.1"
    expect(described_class.call("3232235521")).to eq "192.168.0.1"
    expect(described_class.call("1.2.3.4.")).to eq "1.2.3.4"
    expect(described_class.call("0x.0")).to eq "0.0.0.0"
  end

  it "fails a number past its bytes, more than 4 numbers, and a part that is no number" do
    expect(%w[1.2.3.256 256.1 4294967296 1.2.3.4.5 1.09 1..2 a.1].map { |domain| described_class.call(domain) }).to all be_nil
  end
end
