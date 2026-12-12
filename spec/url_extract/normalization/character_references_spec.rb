# frozen_string_literal: true

require "url_extract/normalization/character_references"

RSpec.describe UrlExtract::Normalization::CharacterReferences do
  def decode(url)
    described_class.decode(url)
  end

  it "gives a URL with no & as it is" do
    url = "http://a.com/x"

    expect(decode(url)).to be url
  end

  it "decodes a named reference with its ;, in each letter case that HTML has" do
    expect(decode("http://a.com/?a=1&amp;b=2&AMP;c=&eacute;&Eacute;")).to eq "http://a.com/?a=1&b=2&c=éÉ"
  end

  it "decodes a reference of two characters" do
    expect(decode("http://a.com/&NotEqualTilde;")).to eq "http://a.com/≂̸"
  end

  it "keeps a name that HTML does not have, and a name in another letter case" do
    expect(decode("http://a.com/&foo;&Amp;&Nbsp;&x")).to eq "http://a.com/&foo;&Amp;&Nbsp;&x"
  end

  it "decodes a name with no ; only if HTML reads it so, and not before = or a letter or a digit, as in an attribute" do
    expect(decode("http://a.com/?a&amp&copy.&nbsp/")).to eq "http://a.com/?a&©. /"
    expect(decode("http://a.com/?a=1&copy=2&ampx&amp1&hellip&eacute")).to eq "http://a.com/?a=1&copy=2&ampx&amp1&hellipé"
    expect(decode("http://a.com/&notit;&notin;")).to eq "http://a.com/&notit;∉" # codespell:ignore notin
  end

  it "decodes a numeric reference, decimal or hex, with or without its ;" do
    expect(decode("http://a.com/&#38;&#x26;&#X26;&#0038;&#38b&#x1F600;")).to eq "http://a.com/&&&&&b😀"
  end

  it "keeps a numeric reference with no digits" do
    expect(decode("http://a.com/&#;&#x;&#xg;&#a")).to eq "http://a.com/&#;&#x;&#xg;&#a"
  end

  it "gives U+FFFD for 0, a surrogate and a number past U+10FFFF, as a browser" do
    expect(decode("http://a.com/&#0;&#xD800;&#xDFFF;&#x110000;&#99999999999999999999;"))
      .to eq "http://a.com/#{"�" * 5}"
  end

  it "gives the characters of Windows-1252 for 0x80 to 0x9F, as a browser, and keeps the others" do
    expect(decode("http://a.com/&#128;&#150;&#x9F;&#x81;&#1;")).to eq "http://a.com/€–Ÿ\u0081\u0001"
  end

  it "decodes each reference one time" do
    expect(decode("http://a.com/&amp;amp;&#38;#38;")).to eq "http://a.com/&amp;&#38;"
  end

  it "reads in linear time" do
    expect(Regexp.linear_time?(described_class::REFERENCE)).to be true
  end

  it "is frozen, so each Ractor can share it", if: defined?(Ractor) do
    expect([UrlExtract::Normalization::NAMED_CHARACTER_REFERENCES, described_class::WINDOWS_1252])
      .to all(satisfy { |value| Ractor.shareable?(value) })
  end

  it "has each name of HTML" do
    expect(UrlExtract::Normalization::NAMED_CHARACTER_REFERENCES.size).to eq 2231
  end
end
