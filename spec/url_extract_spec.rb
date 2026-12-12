# frozen_string_literal: true

RSpec.describe UrlExtract do
  subject { described_class.new(text, **options) }

  let(:options) { {} }
  let(:text) { "See https://a.com/x or http://b.com/y" }

  it "gives each URL with its index and its range" do
    expect(subject.to_a).to match [
      have_attributes(url: "https://a.com/x", range: 4...19),
      have_attributes(url: "http://b.com/y", range: 23...37)
    ]
  end

  it "gives a range that replaces the URL in the text" do
    replaced_text = text.dup
    subject.reverse_each { |match| replaced_text[match.range] = "URL" }

    expect(replaced_text).to eq "See URL or URL"
  end

  context "with characters of more than one byte" do
    let(:text) { "Привет, https://a.com/я и http://b.com/y" }

    it "gives the index of each URL in characters" do
      expect(subject.to_a).to match [
        have_attributes(url: "https://a.com/я", range: 8...23),
        have_attributes(url: "http://b.com/y", range: 26...40)
      ]
    end
  end

  context "with a dot after a URL" do
    let(:text) { "See https://a.com/x." }

    it "gives the URL with no dot" do
      expect(subject.map(&:url)).to eq %w[https://a.com/x]
    end
  end

  context "with brackets around a URL" do
    let(:text) { "See (https://a.com/x_(y))" }

    it "gives the URL with its own brackets only" do
      expect(subject.map(&:url)).to eq %w[https://a.com/x_(y)]
    end
  end

  context "with an HTML entity after a URL" do
    let(:text) { "See &quot;https://a.com/x&quot;" }

    it "gives the URL with no entity" do
      expect(subject.map(&:url)).to eq %w[https://a.com/x]
    end
  end

  describe "#each" do
    let(:yielded_urls) { [] }

    it "gives each match to the block in the order of the text, and returns the extractor" do
      expect(subject.each { |match| yielded_urls << match.url }).to be subject
      expect(yielded_urls).to eq %w[https://a.com/x http://b.com/y]
    end

    context "with no block" do
      it "returns an enumerator of the matches" do
        expect(subject.each).to be_an(Enumerator)
        expect(subject.each.map(&:url)).to eq %w[https://a.com/x http://b.com/y]
      end
    end
  end

  context "with a part of the matches" do
    let(:text) { "http://a.com/x http://b.com/y" }

    before { allow(UrlExtract::Match).to receive(:new).and_call_original }

    it "finds no match after the last match that the caller takes" do
      expect(subject.first(1).map(&:url)).to eq %w[http://a.com/x]

      expect(UrlExtract::Match).to have_received(:new).once.with("http://a.com/x", 0, text, nil)
    end
  end

  context "with no URL in the text" do
    let(:text) { "Привет" }

    it "gives no match" do
      expect(subject.first).to be_nil
    end
  end

  context "with a text that changes after the extractor gets it" do
    let(:text) { +"See http://a.com/x and http://b.com/y" }

    it "gives each match one frozen copy of the text, as the extractor got it" do
      extractor = subject
      text.clear
      matches = extractor.to_a

      expect(matches.map(&:text)).to all(eq("See http://a.com/x and http://b.com/y").and(be_frozen))
      expect(matches.first.text).to be matches.last.text
    end
  end

  context "with a frozen text" do
    let(:text) { "Привет, http://a.com/x" }

    it "gives each match the text itself" do
      expect(subject.first.text).to be text
    end
  end

  context "with the default options" do
    let(:options) { {} }

    before { allow(UrlExtract::Rules).to receive(:build) }

    it "uses the rules that the class built when it loaded" do
      expect(subject.map(&:url)).to eq %w[https://a.com/x http://b.com/y]

      expect(UrlExtract::Rules).not_to have_received(:build)
    end
  end

  context "with options" do
    let(:options) { {prefixes: %w[www.], trim: %w[,], trim_brackets: false} }
    let(:text) { "See (www.a.com/x), or http://b.com." }

    it "finds the URLs by the options" do
      expect(subject.to_a).to match [have_attributes(url: "www.a.com/x)", range: 5...17)]
    end

    it "builds the rules of the options, and no rules for the default options" do
      allow(UrlExtract::Rules).to receive(:build).and_call_original

      described_class.new(text, **options)
      described_class.new(text)

      expect(UrlExtract::Rules).to have_received(:build).once
    end
  end

  # The numbers are the numbers of the examples in the "Autolinks (extension)" part of the spec.
  context "with the examples of the GitHub Flavored Markdown Spec" do
    let(:options) { {prefixes: %w[https:// http:// www.]} }
    let(:bracket_url) { "www.google.com/search?q=Markup+(business)" }

    {
      622 => ["www.commonmark.org", %w[www.commonmark.org]],
      623 => ["Visit www.commonmark.org/help for more information.", %w[www.commonmark.org/help]],
      624 => [
        "Visit www.commonmark.org.\n\nVisit www.commonmark.org/a.b.", %w[www.commonmark.org www.commonmark.org/a.b]
      ],
      626 => ["www.google.com/search?q=(business))+ok", %w[www.google.com/search?q=(business))+ok]],
      627 => [
        "www.google.com/search?q=commonmark&hl=en\n\nwww.google.com/search?q=commonmark&hl;",
        %w[www.google.com/search?q=commonmark&hl=en www.google.com/search?q=commonmark]
      ],
      628 => ["www.commonmark.org/he<lp", %w[www.commonmark.org/he]],
      629 => [
        "http://commonmark.org\n\n(Visit https://encrypted.google.com/search?q=Markup+(business))",
        %w[http://commonmark.org https://encrypted.google.com/search?q=Markup+(business)]
      ]
    }.each do |number, (example_text, urls)|
      context "with example #{number}" do
        let(:text) { example_text }

        it "finds the links of the example" do
          expect(subject.map(&:url)).to eq urls
        end
      end
    end

    context "with example 625" do
      let(:text) { "#{bracket_url}\n\n#{bracket_url}))\n\n(#{bracket_url})\n\n(#{bracket_url}" }

      it "finds the links of the example" do
        expect(subject.map(&:url)).to eq [bracket_url] * 4
      end
    end
  end

  context "with the prefixes option" do
    let(:text) { "http://a.com HTTPS://b.com ftp://c.com www.d.com xwww.e.com" }

    context "with the default prefixes" do
      let(:options) { {} }

      it "finds each http and https URL, in each letter case" do
        expect(subject.map(&:url)).to eq %w[http://a.com HTTPS://b.com]
      end
    end

    context "with another prefix" do
      let(:options) { {prefixes: %w[ftp://]} }

      it "finds the URLs of that prefix only" do
        expect(subject.map(&:url)).to eq %w[ftp://c.com]
      end
    end

    context "with a prefix that is no scheme" do
      let(:options) { {prefixes: %w[www.]} }

      it "finds it at the start of a word only" do
        expect(subject.map(&:url)).to eq %w[www.d.com]
      end
    end

    context "with no prefix" do
      let(:options) { {prefixes: []} }

      it "gives no match" do
        expect(subject.to_a).to eq []
      end
    end

    context "with localhost: as a start" do
      let(:options) { {prefixes: %w[localhost:]} }
      let(:text) { "Open localhost:3000/x, LOCALHOST:8080 or http://localhost:3000/y, not mylocalhost:3000/z" }

      it "finds it at the start of a word only, in each letter case" do
        expect(subject.map(&:url)).to eq %w[localhost:3000/x LOCALHOST:8080 localhost:3000/y]
      end
    end
  end

  context "with an IP address or localhost as the host" do
    context "with IPv4" do
      let(:text) { "Open http://127.0.0.1:8080/x?y=1. Or http://user:pass@10.0.0.1:22/path." }

      it "gives the URL with its port, path, query and user" do
        expect(subject.to_a).to match [
          have_attributes(url: "http://127.0.0.1:8080/x?y=1", range: 5...32),
          have_attributes(url: "http://user:pass@10.0.0.1:22/path", range: 37...70)
        ]
      end
    end

    context "with IPv6" do
      let(:text) { "Open http://[::1]:3000/ and http://[2001:db8::1]/a. See (http://[::1]:3000)." }

      it "keeps the brackets of the address, and removes the brackets around the URL" do
        expect(subject.map(&:url)).to eq %w[http://[::1]:3000/ http://[2001:db8::1]/a http://[::1]:3000]
      end
    end

    context "with localhost" do
      let(:text) { "Open http://localhost:3000/admin, or http://localhost." }

      it "gives the URL with no punctuation after it" do
        expect(subject.map(&:url)).to eq %w[http://localhost:3000/admin http://localhost]
      end
    end

    context "with no prefix" do
      let(:text) { "Open localhost:3000/x or 127.0.0.1:8080/x" }

      it "gives no match" do
        expect(subject.to_a).to eq []
      end
    end
  end

  context "with characters that are not ASCII" do
    let(:text) { "http://a.com/путь?я=1 http://b.com/x\xC2\xA0y" }

    it "takes a character that is not ASCII, and ends the URL before a space that is not ASCII" do
      expect(subject.map(&:url)).to eq %w[http://a.com/путь?я=1 http://b.com/x]
    end
  end

  context "with the removed ascii_only option" do
    let(:options) { {ascii_only: true} }

    it "raises an error" do
      expect { subject }.to raise_error ArgumentError, /\AUnknown option :ascii_only\n\[hint\] Allowed options: /
    end
  end

  context "with the max_bytesize option" do
    let(:text) { "See #{url}." }
    let(:url) { "http://a.com/#{"x" * path_size}" }

    context "with the default limit and a URL of 8000 bytes" do
      let(:options) { {} }
      let(:path_size) { 7_987 }

      it "gives the URL" do
        expect(subject.map(&:url)).to eq [url]
      end
    end

    context "with the default limit and a URL of 8001 bytes" do
      let(:options) { {} }
      let(:path_size) { 7_988 }

      it "gives no match" do
        expect(subject.to_a).to eq []
      end
    end

    context "with a larger limit and a URL of 8001 bytes" do
      let(:options) { {max_bytesize: 8_001} }
      let(:path_size) { 7_988 }

      it "gives the URL" do
        expect(subject.map(&:url)).to eq [url]
      end
    end

    context "with no limit" do
      let(:options) { {max_bytesize: nil} }
      let(:path_size) { 100_000 }

      it "gives a URL of each size" do
        expect(subject.map(&:url)).to eq [url]
      end
    end

    context "with a smaller limit" do
      let(:options) { {max_bytesize: 14} }
      let(:text) { "http://a.com/x. http://a.com/xy?u=http://b.com http://c.com" }

      it "counts the size after the trim, and gives no match for a part of a longer URL" do
        expect(subject.map(&:url)).to eq %w[http://a.com/x http://c.com]
      end
    end

    context "with a URL of characters of more than one byte" do
      let(:options) { {max_bytesize: 14} }
      let(:text) { "http://a.com/я http://a.com/x" }

      it "counts the bytes of the URL" do
        expect(subject.map(&:url)).to eq %w[http://a.com/x]
      end
    end
  end

  context "with the trim option" do
    context "with the default list" do
      let(:options) { {} }

      let(:text) do
        "http://a.com/a? http://a.com/b! http://a.com/c. http://a.com/d, http://a.com/e: http://a.com/f; " \
          "http://a.com/g* http://a.com/h_ http://a.com/i~ http://a.com/j?!.. http://a.com/k.l?m=n_o~p"
      end

      it "removes each string of the list from the end of a URL, and none from its middle" do
        expect(subject.map(&:url)).to eq %w[
          http://a.com/a http://a.com/b http://a.com/c http://a.com/d http://a.com/e http://a.com/f
          http://a.com/g http://a.com/h http://a.com/i http://a.com/j http://a.com/k.l?m=n_o~p
        ]
      end
    end

    context "with another list" do
      let(:options) { {trim: %w[! ...]} }
      let(:text) { "http://a.com/x.! http://a.com/y... http://a.com/z.." }

      it "removes the strings of that list only" do
        expect(subject.map(&:url)).to eq %w[http://a.com/x. http://a.com/y http://a.com/z..]
      end
    end

    context "with an empty list" do
      let(:options) { {trim: []} }
      let(:text) { "http://a.com/x." }

      it "removes nothing" do
        expect(subject.map(&:url)).to eq %w[http://a.com/x.]
      end
    end

    context "with a value that is no array" do
      let(:options) { {trim: "."} }

      it "raises an error" do
        expect { subject }.to raise_error ArgumentError, /\AInvalid value for trim: "\." provided\n\[hint\] /
      end
    end
  end

  context "with the trim_html_entities option" do
    let(:text) { "http://a.com/a&quot; http://a.com/b&#39; http://a.com/c&#x27; http://a.com/d?e=1&amp;f=2" }

    context "with true, the default" do
      let(:options) { {} }

      it "removes an HTML entity from the end of a URL, and none from its middle" do
        expect(subject.map(&:url)).to eq %w[http://a.com/a http://a.com/b http://a.com/c http://a.com/d?e=1&amp;f=2]
      end
    end

    context "with false" do
      let(:options) { {trim_html_entities: false} }

      it "keeps each HTML entity whole, with its last character" do
        expect(subject.map(&:url)).to eq %w[
          http://a.com/a&quot; http://a.com/b&#39; http://a.com/c&#x27; http://a.com/d?e=1&amp;f=2
        ]
      end
    end
  end

  context "with the trim_brackets option" do
    let(:text) { "(http://a.com/a) http://a.com/b_(c) http://a.com/d( [http://a.com/e]. http://a.com/f[1]" }

    context "with true, the default" do
      let(:options) { {} }

      it "removes each bracket with no partner from the end of a URL, and keeps a bracket with a partner" do
        expect(subject.map(&:url)).to eq [
          "http://a.com/a", "http://a.com/b_(c)", "http://a.com/d", "http://a.com/e", "http://a.com/f[1]"
        ]
      end
    end

    context "with false" do
      let(:options) { {trim_brackets: false} }

      it "keeps each bracket" do
        expect(subject.map(&:url)).to eq [
          "http://a.com/a)", "http://a.com/b_(c)", "http://a.com/d(", "http://a.com/e]", "http://a.com/f[1]"
        ]
      end
    end

    context "with an unknown value" do
      let(:options) { {trim_brackets: :all} }

      it "raises an error" do
        expect { subject }.to raise_error ArgumentError, /\AInvalid value for trim_brackets: :all provided\n/
      end
    end
  end

  context "with the normalize option" do
    let(:text) { %(<a href="HTTP://A.com/x/../y?b=1&amp;c=&eacute;&#38;d=&quot;">http://a.com\\z&lt;w&gt;</a> www.b.com) }

    context "with false, the default" do
      let(:options) { {prefixes: %w[http:// www.]} }

      it "gives each URL as the text writes it, with no normalized URL, and ends it at a backslash" do
        expect(subject.map(&:url)).to eq %w[HTTP://A.com/x/../y?b=1&amp;c=&eacute;&#38;d= http://a.com www.b.com]
        expect(subject.map(&:normalized_url)).to eq [nil, nil, nil]
      end
    end

    context "with true" do
      let(:options) { {prefixes: %w[http:// www.], normalize: true} }

      it "decodes the character references, then normalizes each URL, and keeps the URL as the text writes it" do
        expect(subject.to_a).to match [
          have_attributes(normalized_url: "http://a.com/y?b=1&c=%C3%A9&d=", range: 9...54),
          have_attributes(normalized_url: "http://a.com/", range: 62...74),
          have_attributes(normalized_url: "http://www.b.com/", range: 90...99)
        ]
        expect(subject.map { |match| match.text[match.range] }).to eq subject.map(&:url)
      end

      it "finds the same URLs as without the option, and ends a URL at a backslash" do
        without = described_class.scan(text, prefixes: %w[http:// www.])

        expect(subject.map { |match| [match.url, match.range] }).to eq(without.map { |match| [match.url, match.range] })
      end

      it "gives a range that replaces the URL in the text" do
        replaced_text = text.dup
        subject.reverse_each { |match| replaced_text[match.range] = match.normalized_url }

        expect(replaced_text).to eq %(<a href="http://a.com/y?b=1&c=%C3%A9&d=&quot;">http://a.com/\\z&lt;w&gt;</a> http://www.b.com/)
      end

      it "reads a backslash from a character reference as a slash, as a browser" do
        expect(described_class.scan("http://a.com&#92;b", normalize: true).first.normalized_url).to eq "http://a.com/b"
      end
    end

    context "with the prefix http:\\\\ listed" do
      let(:text) { "See http:\\\\example.com/x and http:\\\\example.org" }

      it "gives the URLs that start with it, as a browser reads them" do
        expect(described_class.scan(text, normalize: true).to_a).to eq []
        expect(described_class.scan(text, prefixes: ["http://", "http:\\\\"], normalize: true).map(&:normalized_url)).to eq %w[
          http://example.com/x http://example.org/
        ]
      end
    end

    context "with a URL that a browser fails" do
      let(:text) { "HTTP://A.com:99999/a/../x http://[::1/b/./y http://b.com/y" }
      let(:options) { {normalize: true} }

      it "keeps the port or the host that fails as the text writes it, and normalizes each other part" do
        expect(subject.to_a).to match [
          have_attributes(url: "HTTP://A.com:99999/a/../x", normalized_url: "http://a.com:99999/x", range: 0...25),
          have_attributes(url: "http://[::1/b/./y", normalized_url: "http://[::1/b/y", range: 26...43),
          have_attributes(url: "http://b.com/y", normalized_url: "http://b.com/y", range: 44...58)
        ]
      end
    end

    context "with the size limit" do
      let(:text) { "http://a.com/&amp;x" }
      let(:options) { {normalize: true, max_bytesize: 18} }

      it "counts the bytes of the URL as the text writes it" do
        expect(subject.to_a).to eq []
      end
    end

    context "with an unknown value" do
      let(:options) { {normalize: :html} }

      it "raises an error" do
        expect { subject }.to raise_error ArgumentError, /\AInvalid value for normalize: :html provided\n\[hint\] Provide true or false\z/
      end
    end
  end

  context "with ASCII characters only, in another encoding" do
    let(:text) { "See https://a.com/x.".b }

    it "gives each URL in the encoding of the text" do
      expect(subject.map(&:url)).to eq ["https://a.com/x".b]
      expect(subject.first.url.encoding).to eq Encoding::BINARY
    end
  end

  context "with another encoding" do
    let(:text) { "Я https://a.com/я.".encode(Encoding::Windows_1251) }

    it "gives each URL in the encoding of the text, with its index in the text" do
      expect(subject.to_a).to match [have_attributes(url: "https://a.com/я".encode(Encoding::Windows_1251), range: 2...17)]
    end
  end

  context "with the on_encoding_error option" do
    let(:text) { "http://a.com/x \xFF" }
    let(:message) { "Invalid text: can not be read as UTF-8 (encoding UTF-8, index 15)\n[hint] Provide a valid UTF-8 string" }

    context "with :warn, the default" do
      it "warns at the line of the caller, and gives no match" do
        expect { expect(subject.to_a).to eq [] }.to output(
          "#{__FILE__}:4: warning: url_extract: #{message}\n"
        ).to_stderr
      end

      it "warns once, when the extractor is made" do
        expect { subject }.to output(/warning/).to_stderr
        expect { subject.to_a }.not_to output.to_stderr
      end

      it "says nothing when Ruby shows no warning" do
        verbose = $VERBOSE
        $VERBOSE = nil
        expect { subject }.not_to output.to_stderr
      ensure
        $VERBOSE = verbose
      end
    end

    context "with :skip" do
      let(:options) { {on_encoding_error: :skip} }

      it "gives no match, and says nothing" do
        expect { expect(subject.to_a).to eq [] }.not_to output.to_stderr
      end
    end

    context "with :raise" do
      let(:options) { {on_encoding_error: :raise} }

      it "raises an error when the extractor is made" do
        expect { subject }.to raise_error UrlExtract::EncodingError, message
      end
    end

    context "with :skip and a text that is no string" do
      let(:options) { {on_encoding_error: :skip} }
      let(:text) { nil }

      it "raises a type error, and says nothing more" do
        expect { expect { subject }.to raise_error TypeError, "Invalid text: nil provided\n[hint] Provide a string" }
          .not_to output.to_stderr
      end
    end

    context "with the default and a text that is no string" do
      let(:text) { nil }

      it "raises a type error" do
        expect { subject }.to raise_error TypeError
      end
    end

    context "with :skip and a wrong option" do
      let(:options) { {on_encoding_error: :skip, trim: "."} }

      it "raises the error of the option" do
        expect { subject }.to raise_error ArgumentError, /\AInvalid value for trim: /
      end
    end
  end

  context "with an unknown option" do
    let(:options) { {format: :html, tags: %w[a]} }

    it "raises an error" do
      expect { subject }.to raise_error ArgumentError, /\AUnknown options :format, :tags\n/
    end
  end

  it "has a version number" do
    expect(UrlExtract::VERSION).not_to be_nil
  end

  describe "#inspect" do
    it "shows the start of the text, and not the rules" do
      expect(described_class.scan("See https://a.com/x.").inspect).to eq %(#<UrlExtract text="See https://a.com/x.">)
      expect(described_class.scan("x" * 100).inspect).to eq %(#<UrlExtract text="#{"x" * 59}...>)
    end

    it "shows nil for a text that it can not read" do
      expect(described_class.scan("\xFF", on_encoding_error: :skip).inspect).to eq "#<UrlExtract text=nil>"
    end
  end

  # A Ractor stops the coverage of the process that starts it, so each example starts its Ractors
  # in a Ruby process of its own.
  context "when it runs in a Ractor", if: RUBY_ENGINE == "ruby" do
    # Returns the output and the errors of the script.
    def run_in_ruby(script)
      prelude = <<~RUBY
        require "url_extract"
        Warning[:experimental] = false
        def value(ractor) = ractor.respond_to?(:value) ? ractor.value : ractor.take
      RUBY
      lib = File.expand_path("../lib", __dir__)
      output, errors, = Open3.capture3(RbConfig.ruby, "-I", lib, "-e", prelude + script)
      [output, errors]
    end

    it "finds the URLs, with the default options and with others, and reads another encoding" do
      script = <<~'RUBY'
        p value(Ractor.new do
          [
            UrlExtract.scan("See https://a.com/x.").map(&:url),
            UrlExtract.scan("See www.a.com, www.b.com", prefixes: %w[www.]).map(&:url),
            UrlExtract.scan("\u042F https://a.com/\u044F".encode(Encoding::Windows_1251)).map(&:range)
          ]
        end)
      RUBY

      expect(run_in_ruby(script)).to eq [%([["https://a.com/x"], ["www.a.com", "www.b.com"], [2...17]]\n), ""]
    end

    it "normalizes a URL with an ASCII host, with the normalization loaded ahead, as Ruby 3.3 needs" do
      script = <<~RUBY
        require "url_extract/normalize"
        p value(Ractor.new { UrlExtract.scan("HTTPS://A.com/?b=1&amp;c=&eacute;x", normalize: true).map(&:normalized_url) })
      RUBY

      expect(run_in_ruby(script)).to eq [%(["https://a.com/?b=1&c=%C3%A9x"]\n), ""]
    end

    it "raises Ractor::IsolationError for a host that is not ASCII, as Ruby's unicode_normalize does" do
      script = <<~RUBY
        require "url_extract/normalize"
        p value(Ractor.new { UrlExtract.scan("https://b\u00FCcher.example/", normalize: true).map(&:normalized_url) })
      RUBY

      expect(run_in_ruby(script).last).to include "Ractor::IsolationError"
    end

    it "raises an error of the options, and warns at the line of the caller" do
      script = <<~'RUBY'
        puts value(Ractor.new do
          UrlExtract.scan("x", trim: ".")
        rescue ArgumentError => e
          e.message.lines.first
        end)
        p value(Ractor.new { UrlExtract.scan("a\xFF").to_a })
      RUBY

      output, errors = run_in_ruby(script)

      expect(output).to eq %(Invalid value for trim: "." provided\n[]\n)
      expect(errors).to match(/\A-e:\d+: warning: url_extract: Invalid text/)
    end

    it "runs in several Ractors at once, each with other options" do
      script = <<~'RUBY'
        ractors = Array.new(4) do |index|
          Ractor.new(index) do |number|
            Array.new(200) { UrlExtract.scan("See https://a.com/#{number}. www.b.com/#{number}", prefixes: %w[https:// www.]) }
              .map { |extractor| extractor.map(&:url) }.uniq
          end
        end
        p ractors.map { |ractor| value(ractor) }
      RUBY
      urls = Array.new(4) { |index| [["https://a.com/#{index}", "www.b.com/#{index}"]] }

      expect(run_in_ruby(script)).to eq ["#{urls.inspect}\n", ""]
    end

    it "reads the version" do
      expect(run_in_ruby("puts value(Ractor.new { UrlExtract::VERSION })")).to eq ["#{described_class::VERSION}\n", ""]
    end
  end

  describe ".call" do
    it "is the same as .scan, so UrlExtract.(text) works" do
      text = "See https://a.com/x and https://b.com/y"

      expect(described_class.(text, prefixes: %w[https://]).map(&:range)).to eq described_class.scan(text).map(&:range) # standard:disable Style/LambdaCall
      expect(described_class.method(:call)).to eq described_class.method(:scan)
    end
  end

  describe ".scan" do
    let(:text) { "See https://a.com/x. Then www.b.com/y and https://a.com/x" }

    it "returns an extractor of the matches: a UrlExtract" do
      expect(described_class.scan(text)).to be_a(described_class)
      expect(described_class.scan(text).to_a).to match [
        have_attributes(url: "https://a.com/x", range: 4...19), have_attributes(url: "https://a.com/x", range: 42...57)
      ]
    end

    it "takes the options of the extractor" do
      expect(described_class.scan(text, prefixes: %w[www.]).map(&:url)).to eq ["www.b.com/y"]
    end

    it "gives the raw URLs: each URL at each place, as the text writes it" do
      expect(described_class.scan(text).map(&:url)).to eq ["https://a.com/x", "https://a.com/x"]
    end
  end
end
