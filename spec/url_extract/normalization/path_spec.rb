# frozen_string_literal: true

require "url_extract/normalization/path"

RSpec.describe UrlExtract::Normalization::Path do
  let(:file) { false }

  # Builds a path of the segments as the parser does: each segment, then its end at a slash, or at the end
  # of the path.
  def build(*segments)
    path = described_class.new(file)
    segments.each_with_index do |segment, index|
      path.start_segment unless path.segment_open?
      segment.each_byte { |byte| path.add_byte(byte, UrlExtract::Normalization::PercentEncoding::PATH) }
      path.end_segment(index < segments.size - 1)
    end
    path.serialize(+"", "example.com")
  end

  it "writes each segment after its slash, and percent-encodes the bytes of the set" do
    expect(build("a", "b c", "")).to eq "/a/b%20c/"
  end

  it "removes a . segment, and a .. segment with the segment before it, in each spelling" do
    expect(build("a", ".", "b", "..", "c")).to eq "/a/c"
    expect(build("a", "%2E", "b", "%2e%2E", "c")).to eq "/a/c"
  end

  it "leaves an empty segment for a . or .. segment at the end" do
    expect(build("a", "b", "..")).to eq "/a/"
    expect(build("a", ".")).to eq "/a/"
  end

  it "removes nothing past the first segment" do
    expect(build("..", "..", "a")).to eq "/a"
  end

  it "keeps a segment that only starts with a dot" do
    expect(build(".a", "..b", "%2ex")).to eq "/.a/..b/%2ex"
  end

  it "keeps a Windows drive letter as it is in a URL that is not a file URL" do
    expect(build("C|", "..")).to eq "/"
  end

  context "with a file URL" do
    let(:file) { true }

    it "normalizes a Windows drive letter in the first segment, and keeps it at a .." do
      expect(build("C|", "a", "..", "..")).to eq "/C:/"
    end

    it "keeps a drive letter that is not the first segment" do
      expect(build("a", "C|")).to eq "/a/C|"
    end
  end

  it "writes /. before a path that starts with an empty segment, in a URL with no host" do
    path = described_class.new(false)
    path.start_segment
    path.end_segment(true)
    path.add_byte("a".ord, UrlExtract::Normalization::PercentEncoding::PATH)
    path.end_segment(false)

    expect(path.serialize(+"", nil)).to eq "/.//a"
    expect(path.serialize(+"", "")).to eq "//a"
  end

  it "takes the bytes of an opaque path as they are" do
    path = described_class.new(false) << "user@example.com"

    expect(path.serialize(+"", nil)).to eq "user@example.com"
  end

  it "reads a Windows drive letter" do
    expect(%w[C: c| C/ CC C].map { |string| described_class.windows_drive_letter?(string) }).to eq [true, true, false, false, false]
  end
end
