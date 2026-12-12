# frozen_string_literal: true

require "url_extract/normalization/domain_to_ascii"

RSpec.describe UrlExtract::Normalization::DomainToAscii do
  it "lowercases an ASCII domain, and gives back a lowercase one itself" do
    domain = +"example.com"

    expect(described_class.call("EXAMPLE.com")).to eq "example.com"
    expect(described_class.call(domain)).to equal domain
  end

  it "only lowercases an ASCII domain with a label that is not valid punycode, as the web-platform-tests expect" do
    expect(described_class.call("a.b.c.XN--pokxncvks")).to eq "a.b.c.xn--pokxncvks"
  end

  it "writes a domain that is not ASCII in punycode, by UTS #46" do
    expect(described_class.call("Bücher.example")).to eq "xn--bcher-kva.example"
    expect(described_class.call("ＥＸＡＭＰＬＥ.com")).to eq "example.com"
  end

  it "fails a domain that IDNA fails or empties" do
    expect(described_class.call("xn--a.bü")).to be_nil
    expect(described_class.call("\u00AD")).to be_nil
  end

  it "fails a punycode label that uri-idna decodes to a string that is not valid UTF-8" do
    expect(described_class.call("é.xn--8b9bscx9u")).to be_nil
  end
end
