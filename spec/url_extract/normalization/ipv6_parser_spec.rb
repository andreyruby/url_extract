# frozen_string_literal: true

require "url_extract/normalization/ipv6_parser"

RSpec.describe UrlExtract::Normalization::Ipv6Parser do
  def parse(address) = described_class.call(address)

  it "compresses the first of the longest runs of zeros, and writes hex digits in lowercase" do
    expect(parse("[0:0:0:0:0:0:0:1]")).to eq "[::1]"
    expect(parse("[1:0:0:2:0:0:0:3]")).to eq "[1:0:0:2::3]"
    expect(parse("[1:0:0:2:0:0:3:4]")).to eq "[1::2:0:0:3:4]"
    expect(parse("[1:0:2:3:4:5:6:7]")).to eq "[1:0:2:3:4:5:6:7]"
    expect(parse("[ABCD::]")).to eq "[abcd::]"
  end

  it "reads an IPv4 address at the end" do
    expect(parse("[::FFFF:192.0.2.1]")).to eq "[::ffff:c000:201]"
  end

  it "fails an address with two compressions, too many or too few pieces, or a bad IPv4 part" do
    %w[[1::2::3] [1:2:3:4:5:6:7:8:9] [1:2:3] [::1.2.3] [::1.2.3.256] [::01.2.3.4] [12345::] [:1]].each do |address|
      expect(parse(address)).to be_nil, address
    end
  end
end
