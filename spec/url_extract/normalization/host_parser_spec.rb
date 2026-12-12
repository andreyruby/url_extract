# frozen_string_literal: true

require "url_extract/normalization/host_parser"

RSpec.describe UrlExtract::Normalization::HostParser do
  def parse(host, opaque: false) = described_class.call(host, opaque)

  it "gives a host in brackets to the IPv6 parser, and fails one that does not close" do
    expect(parse("[0::1]")).to eq "[::1]"
    expect(parse("[0::1]", opaque: true)).to eq "[::1]"
    expect(parse("[::1")).to be_nil
  end

  it "gives the host of a scheme that is not special to the opaque-host parser" do
    expect(parse("EX%41é", opaque: true)).to eq "EX%41%C3%A9"
  end

  it "percent-decodes a domain, and gives it to the domain to ASCII" do
    expect(parse("EX%41mple.com")).to eq "example.com"
    expect(parse("b%C3%BCcher.example")).to eq "xn--bcher-kva.example"
    expect(parse("\u00AD")).to be_nil
  end

  it "fails a domain with a forbidden domain code point, after the domain to ASCII" do
    ["a b", "a%20b", "a<b", "%00", "a%25b", "a\u007Fb"].each do |host|
      expect(parse(host)).to be_nil, host
    end
  end

  it "gives a domain that ends in a number to the IPv4 parser" do
    expect(parse("0x7f.1")).to eq "127.0.0.1"
    expect(parse("1.2.3.256")).to be_nil
  end
end
