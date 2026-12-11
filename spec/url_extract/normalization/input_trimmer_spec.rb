# frozen_string_literal: true

require "url_extract/normalization/input_trimmer"

RSpec.describe UrlExtract::Normalization::InputTrimmer do
  it "removes the C0 controls and spaces at the ends, and each tab and newline" do
    expect(described_class.call(" \u0000\u001Fhttp://exa\tm\nple.com/ \r\n")).to eq "http://example.com/"
  end

  it "keeps a space and a C0 control inside the input, and what is past 0x20 at its ends" do
    expect(described_class.call("\u007Fa b\u0001c ")).to eq "\u007Fa b\u0001c "
  end

  it "gives an empty input for one of only such characters" do
    expect(described_class.call(" \t\u0001 ")).to eq ""
  end

  it "gives back the input itself when it has nothing to remove, and changes no input" do
    input = +"http://example.com/"
    padded = +" http://example.com/\t"

    expect(described_class.call(input)).to equal input
    expect(described_class.call(padded)).to eq input
    expect(padded).to eq " http://example.com/\t"
  end
end
