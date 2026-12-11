# frozen_string_literal: true

RSpec.describe UrlExtract::Validations::Options do
  describe ".check" do
    def error(options)
      described_class.check(options)
    rescue ArgumentError => e
      e.message
    end

    it "takes the default options" do
      expect { described_class.check(UrlExtract::DEFAULTS) }.not_to raise_error
    end

    it "takes each kind of value" do
      options = {
        prefixes: %w[https:// mailto: www. a.b+c], max_bytesize: nil, trim: ["...", "»"], trim_html_entities: false,
        trim_brackets: false, normalize: true
      }

      expect { described_class.check(options) }.not_to raise_error
    end

    it "raises an error for an unknown option, with the allowed options" do
      hint = "[hint] Allowed options: :prefixes, :max_bytesize, :trim, :trim_html_entities, :trim_brackets, :normalize, :on_encoding_error"

      expect(error(prefix: %w[www.])).to eq "Unknown option :prefix\n#{hint}"
      expect(error(:format => :html, "tags" => [])).to eq "Unknown options :format, \"tags\"\n#{hint}"
    end

    context "with prefixes" do
      it "raises an error for a value that is no array" do
        expect(error(prefixes: "https://")).to eq "Invalid value for prefixes: \"https://\" provided\n" \
          '[hint] Provide array of strings like ["https://", "http://"]'
      end

      it "cuts a long value" do
        expect(error(prefixes: "a" * 100)).to start_with "Invalid value for prefixes: \"#{"a" * 59}... provided\n"
      end

      it "raises an error for a prefix that is no string, or an empty string" do
        hint = '[hint] Provide a non-empty string like "https://" or "www."'

        expect(error(prefixes: ["https://", :www])).to eq "Invalid prefix: :www provided\n#{hint}"
        expect(error(prefixes: [""])).to eq "Invalid prefix: \"\" provided\n#{hint}"
      end

      it "takes ASCII characters only in another encoding" do
        expect { described_class.check(prefixes: ["https://".b]) }.not_to raise_error
      end

      it "raises an error for a space" do
        expect(error(prefixes: ["https:// "])).to eq "Invalid prefix: \"https:// \" provided\n[hint] Remove the spaces"
      end

      it "raises an error for a prefix with no \"://\" and no \".\"" do
        expect(error(prefixes: ["https"])).to eq "Invalid prefix: \"https\" provided\n" \
          '[hint] End it with "://" or ".", like "https://" or "www."'
      end
    end

    it "raises an error for a max_bytesize that is no positive integer" do
      hint = "[hint] Provide a positive integer like 8000, or nil for no limit"

      expect(error(max_bytesize: 0)).to eq "Invalid value for max_bytesize: 0 provided\n#{hint}"
      expect(error(max_bytesize: "8000")).to eq "Invalid value for max_bytesize: \"8000\" provided\n#{hint}"
      expect(error(max_bytesize: Float::INFINITY)).to eq "Invalid value for max_bytesize: Infinity provided\n#{hint}"
    end

    context "with trim" do
      it "raises an error for a value that is no array" do
        hint = %([hint] Provide array of strings like ["?", "!", ".", ",", ":", ";", "*", "_", "~", "'", "’", "”", "»", "›"])

        expect(error(trim: ".")).to eq "Invalid value for trim: \".\" provided\n#{hint}"
      end

      it "raises an error for a string that is no string, or an empty string" do
        hint = '[hint] Provide a non-empty string like "."'

        expect(error(trim: [".", 1])).to eq "Invalid trim string: 1 provided\n#{hint}"
        expect(error(trim: [""])).to eq "Invalid trim string: \"\" provided\n#{hint}"
      end

      it "raises an error for a string that is not UTF-8, as its bytes would cut a character of a URL" do
        expect(error(trim: ["\xFF"])).to eq "Invalid trim string: \"\\xFF\" provided\n[hint] Provide a UTF-8 string"
        expect(error(trim: ["»".encode(Encoding::Windows_1251)]))
          .to eq "Invalid trim string: \"\\xBB\" provided\n[hint] Provide a UTF-8 string"
      end
    end

    it "raises an error for a trim_html_entities that is no boolean" do
      expect(error(trim_html_entities: "false"))
        .to eq "Invalid value for trim_html_entities: \"false\" provided\n[hint] Provide true or false"
    end

    it "raises an error for an unknown on_encoding_error" do
      expect(error(on_encoding_error: :ignore))
        .to eq "Invalid value for on_encoding_error: :ignore provided\n[hint] Provide :warn, :skip or :raise"
    end

    it "raises an error for a trim_brackets that is not true or false" do
      expect(error(trim_brackets: "none"))
        .to eq "Invalid value for trim_brackets: \"none\" provided\n[hint] Provide true or false"
    end
  end
end
