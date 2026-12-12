# frozen_string_literal: true

require "json"
require "url_extract/normalization/url_parser"

RSpec.describe UrlExtract::Normalization::UrlParser do
  # The URL as the standard parses it, or nil when the standard fails it.
  def parse(url, text_encoding = Encoding::UTF_8)
    parser = described_class.new(url, text_encoding)
    url = parser.parse
    url if parser.valid?
  end

  # The URL tests that browsers run, from https://github.com/web-platform-tests/wpt/tree/master/url.
  # The extractor has no base URL, so the tests with a base are left out. `rake normalize:url_tests` updates them.
  describe "the URL tests of the web-platform-tests" do
    def self.tests
      JSON.parse(File.read(File.expand_path("../../fixtures/urltestdata.json", __dir__)))
        .grep(Hash).select { |test| test["base"].nil? }
    end

    it "has the tests with no base" do
      expect(self.class.tests.size).to be > 600
    end

    tests.each do |test|
      if test["failure"]
        it "fails #{test["input"].inspect}" do
          expect(parse(test["input"])).to be_nil
        end
      else
        it "parses #{test["input"].inspect} as #{test["href"].inspect}" do
          expect(parse(test["input"])).to eq test["href"]
        end
      end
    end
  end

  it "serializes the URL as a browser" do
    expect(parse("HTTP://EXAMPLE.com:80/a/../b c?d e#f g")).to eq "http://example.com/b%20c?d%20e#f%20g"
    expect(parse("http:\\\\example.com\\a\\b?c\\d")).to eq "http://example.com/a/b?c\\d"
    expect(parse("http://0x7f.1/")).to eq "http://127.0.0.1/"
  end

  it "parses each kind of host and port, and the path of a Windows drive" do
    expect(parse("http://[1:2:3:4:5:6:7:8:9]/")).to be_nil
    expect(parse("http://[::1.a.3.4]/")).to be_nil
    expect(parse("http://example.com:/x")).to eq "http://example.com/x"
    expect(parse("http://example.com:65536/x")).to be_nil
    expect(parse("file:///C:/..")).to eq "file:///C:/"
  end

  it "converts a host that is not ASCII to its ASCII form" do
    expect(parse("https://Bücher.example/")).to eq "https://xn--bcher-kva.example/"
    expect(parse("https://пример。рф/")).to eq "https://xn--e1afmkfd.xn--p1ai/"
  end

  it "fails a host that IDNA fails" do
    expect(parse("https://a‍b.example/")).to be_nil
  end

  context "with a host or a port that the standard fails" do
    def normalize(url) = described_class.call(url)

    it "keeps the host as written, and parses each other part" do
      expect(normalize("HTTP://1.2.3.256:80/a/../b?c d")).to eq "http://1.2.3.256/b?c%20d"
      expect(normalize("http://[::1/x")).to eq "http://[::1/x"
      expect(normalize("http://A%20B/")).to eq "http://A%20B/"
      expect(normalize("file://xn--a.bü/C|/x")).to eq "file://xn--a.b%C3%BC/C:/x"
    end

    it "keeps the port as written, and parses each other part" do
      expect(normalize("HTTP://EXAMPLE.com:99999/a/../b")).to eq "http://example.com:99999/b"
      expect(normalize("http://example.com:8o/x")).to eq "http://example.com:8o/x"
    end

    it "keeps an empty host, after credentials or before a port" do
      expect(normalize("http://user@/x")).to eq "http://user@/x"
      expect(normalize("foo://user@/x")).to eq "foo://user@/x"
      expect(normalize("http://:8080/x")).to eq "http://:8080/x"
    end

    it "keeps an input with no scheme as written" do
      expect(normalize(" //Example.com/a b\u0001é")).to eq "//Example.com/a b%01%C3%A9"
    end
  end

  context "with a query encoding" do
    it "encodes the query of a special scheme in it, and the rest of the URL in UTF-8" do
      expect(parse("http://example.com/я?я#я", Encoding::Windows_1251)).to eq "http://example.com/%D1%8F?%FF#%D1%8F"
    end

    it "gives the number of a character that the encoding does not have, as a browser" do
      expect(parse("http://example.com/?яÿ😀", Encoding::Windows_1251)).to eq "http://example.com/?%FF%26%23255%3B%26%23128512%3B"
    end

    it "percent-encodes the ASCII characters of the set in it" do
      expect(parse("http://example.com/?a b'я", Encoding::Windows_1251)).to eq "http://example.com/?a%20b%27%FF"
    end

    it "encodes the query of ws, wss and a scheme that is not special in UTF-8" do
      expect(parse("ws://example.com/?я", Encoding::Windows_1251)).to eq "ws://example.com/?%D1%8F"
      expect(parse("foo://example.com/?я", Encoding::Windows_1251)).to eq "foo://example.com/?%D1%8F"
    end
  end
end
