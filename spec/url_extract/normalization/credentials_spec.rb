# frozen_string_literal: true

require "url_extract/normalization/credentials"

RSpec.describe UrlExtract::Normalization::Credentials do
  subject(:credentials) { described_class.new }

  def serialize = credentials.serialize(+"")

  it "ends the username at the first colon, and percent-encodes the userinfo set" do
    credentials.add("us er:pa:ss@", 0, 12)

    expect(serialize).to eq "us%20er:pa%3Ass%40@"
  end

  it "adds each part of the input to the same username or password" do
    credentials.add("a@b:c", 0, 1)
    credentials.add("a@b:c", 1, 5)

    expect(serialize).to eq "a%40b:c@"
  end

  it "writes no password that is empty" do
    credentials.add("user:", 0, 5)

    expect(serialize).to eq "user@"
  end

  it "writes nothing with no username and no password" do
    credentials.add(":", 0, 1)

    expect(serialize).to eq ""
  end
end
