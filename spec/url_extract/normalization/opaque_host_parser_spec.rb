# frozen_string_literal: true

require "url_extract/normalization/opaque_host_parser"

RSpec.describe UrlExtract::Normalization::OpaqueHostParser do
  it "percent-encodes only the C0 controls and what is not ASCII, and keeps the case and each %" do
    expect(described_class.call("EX%41é\u0001\u007F")).to eq "EX%41%C3%A9%01%7F"
  end

  it "gives back the host itself when it has nothing to percent-encode" do
    host = +"Example.com"

    expect(described_class.call(host)).to equal host
  end

  it "fails a forbidden host code point" do
    ["a b", "a<b", "a^b", "a|b", "a\u0000b"].each do |host|
      expect(described_class.call(host)).to be_nil, host
    end
  end
end
