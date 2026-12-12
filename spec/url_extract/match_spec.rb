# frozen_string_literal: true

RSpec.describe UrlExtract::Match do
  subject { described_class.new("http://a.com/я", 4, "See http://a.com/я") }

  specify "#range" do
    expect(subject.range).to eq 4...18
    expect(subject.text[subject.range]).to eq subject.url
  end

  specify "#normalized_url" do
    expect(subject.normalized_url).to be_nil
  end

  context "with a normalized URL" do
    subject { described_class.new("HTTP://a.com/я", 4, "See HTTP://a.com/я", "http://a.com/%D1%8F") }

    it "keeps the URL as the text writes it, and gives the normalized URL as a string" do
      expect(subject.range).to eq 4...18
      expect(subject.url).to eq "HTTP://a.com/я"
      expect(subject.normalized_url).to eq "http://a.com/%D1%8F"
      expect("Open #{subject}").to eq "Open http://a.com/%D1%8F"
      expect(subject.inspect).to eq '#<UrlExtract::Match url="HTTP://a.com/я" normalized_url="http://a.com/%D1%8F" range=4...18>'
    end
  end

  specify "#to_s" do
    expect(subject.to_s).to eq "http://a.com/я"
    expect("Open #{subject}").to eq "Open http://a.com/я"
  end

  specify "#inspect" do
    expect(subject.inspect).to eq '#<UrlExtract::Match url="http://a.com/я" range=4...18>'
  end
end
