# frozen_string_literal: true

RSpec.describe UrlExtract::Rules do
  subject { described_class.build(**UrlExtract::DEFAULTS, **options) }

  let(:options) { {} }

  it "builds the rules" do
    expect(subject).to have_attributes(
      prefix_regexp: %r{https://|http://}i, max_bytesize: 8000, trim: an_instance_of(UrlExtract::Trimming::Trim),
      normalizer: nil
    )
  end

  context "with normalize" do
    let(:options) { {prefixes: %w[https:// http:\\\\ mailto: www. localhost: 127.0.0.1:], normalize: true} }

    it "builds the normalizer, with the start of a URL with no scheme: each prefix that does not start with a scheme" do
      expect(subject.normalizer).to be_an_instance_of(UrlExtract::Normalization::Normalizer)
      expect(subject.normalizer.instance_variable_get(:@schemeless_regexp)).to eq(/\A(?:www\.|localhost:|127\.0\.0\.1:)/i)
    end
  end

  context "with normalize and only schemes as prefixes" do
    let(:options) { {normalize: true} }

    it "adds http:// to no URL" do
      expect(subject.normalizer.instance_variable_get(:@schemeless_regexp)).to be_nil
    end
  end

  it "loads the normalization only for an extractor that normalizes, and uri-idna only for a host that is not ASCII" do
    script = <<~RUBY
      require "url_extract"
      loaded = ->(file) { $LOADED_FEATURES.any? { |path| path.end_with?(file) } }
      UrlExtract.scan("See https://a.com/?b=1&amp;c=2", trim_html_entities: false).to_a
      print loaded.call("/url_extract/normalization/normalizer.rb")
      UrlExtract.scan("See https://a.com/?b=1&amp;c=2", normalize: true).to_a
      print " ", loaded.call("/url_extract/normalization/normalizer.rb"), " ", loaded.call("/uri/idna.rb")
      UrlExtract.scan("See https://bücher.example/x", normalize: true).to_a
      print " ", loaded.call("/uri/idna.rb")
    RUBY
    output, status = Open3.capture2e(RbConfig.ruby, "-I", File.expand_path("../../lib", __dir__), "-e", script)

    expect([output, status.success?]).to eq ["false true false true", true]
  end

  context "with no size limit" do
    let(:options) { {max_bytesize: nil} }

    it "takes each size" do
      expect(subject.max_bytesize).to eq Float::INFINITY
    end
  end

  context "with each kind of prefix" do
    let(:options) { {prefixes: %w[https:// http:// ftp:// www. a.b+c]} }

    it "builds a regexp that Ruby runs in linear time" do
      expect(Regexp.linear_time?(subject.prefix_regexp)).to be true
    end
  end

  context "with a prefix with no \"://\"" do
    let(:options) { {prefixes: %w[www.]} }

    it "builds a regexp that matches only at the start of a word, before a letter or a digit" do
      expect(subject.prefix_regexp).to eq(/(?<![[:alnum:]])www\.(?=[a-z0-9])/i)
    end
  end

  context "with no prefix" do
    let(:options) { {prefixes: []} }

    it "builds no regexp" do
      expect(subject.prefix_regexp).to be_nil
    end
  end

  describe ".from" do
    it "gives the rules of the default options, built one time" do
      expect(described_class.from({})).to be described_class::DEFAULT
      expect(described_class::DEFAULT).to have_attributes(prefix_regexp: %r{https://|http://}i, max_bytesize: 8000)
    end

    it "builds the rules of other options, for each call" do
      rules = described_class.from(prefixes: %w[www.])

      expect(rules.prefix_regexp).to eq(/(?<![[:alnum:]])www\.(?=[a-z0-9])/i)
      expect(described_class.from(prefixes: %w[www.])).not_to be rules
    end

    it "checks the options" do
      expect { described_class.from(trim: ".") }.to raise_error(ArgumentError, /Invalid value for trim/)
    end

    it "builds frozen rules, which each thread can share" do
      rules = described_class.from(trim: ["!", "x" * 20])

      expect([rules, rules.prefix_regexp, rules.trim, described_class::DEFAULT]).to all(be_frozen)
    end

    it "builds rules that each Ractor can share", if: defined?(Ractor) do
      rules = described_class.from(trim: ["!", "x" * 20], prefixes: %w[www.], normalize: true)

      expect([rules, described_class::DEFAULT]).to all(satisfy { |value| Ractor.shareable?(value) })
    end
  end
end
