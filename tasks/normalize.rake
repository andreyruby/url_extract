# frozen_string_literal: true

# Writes the files of the normalization of URLs, from the standards that browsers follow.
module NormalizeTasks
  # The list of HTML: each name, with its code points
  SOURCE = "https://html.spec.whatwg.org/entities.json"
  # The file of the table
  TABLE_FILE = "lib/url_extract/normalization/named_character_references.rb"
  # The URL tests of the web-platform-tests, which browsers run
  URL_TESTS_SOURCE = "https://raw.githubusercontent.com/web-platform-tests/wpt/master/url/resources/urltestdata.json"
  # The file of the URL tests
  URL_TESTS_FILE = "spec/fixtures/urltestdata.json"

  class << self
    # @param entities [Hash] The parsed entities.json: "&name;" => {"codepoints" => [...]}
    # @return [String] The Ruby file of the table
    def table_file(entities)
      entries = entities.sort.map do |name, entity|
        characters = entity.fetch("codepoints").map { |code_point| format("\\u{%X}", code_point) }.join
        %(      "#{name.delete_prefix("&")}" => "#{characters}")
      end

      <<~RUBY
        # frozen_string_literal: true

        # Written by `rake normalize:entities` from #{SOURCE}: do not edit.
        class UrlExtract
          module Normalization # :nodoc: all
            # The named character references of HTML, and their characters: each name with its `;`, and the names
            # that HTML also reads with no `;`, such as `amp`. A name with no `;` is in the table only if HTML reads it.
            # https://html.spec.whatwg.org/multipage/named-characters.html
            NAMED_CHARACTER_REFERENCES = {
        #{entries.join(",\n")}
            }.freeze
          end
        end
      RUBY
    end
  end
end

namespace :normalize do
  desc "Write the table of the named character references of HTML from #{NormalizeTasks::SOURCE}"
  task :entities do
    require "json"
    require "net/http"

    entities = JSON.parse(Net::HTTP.get(URI(NormalizeTasks::SOURCE)))
    File.write(NormalizeTasks::TABLE_FILE, NormalizeTasks.table_file(entities))
    puts "Wrote #{entities.size} names to #{NormalizeTasks::TABLE_FILE}"
  end

  desc "Write the URL tests of the web-platform-tests, which the specs run, from #{NormalizeTasks::URL_TESTS_SOURCE}"
  task :url_tests do
    require "net/http"

    File.write(NormalizeTasks::URL_TESTS_FILE, Net::HTTP.get(URI(NormalizeTasks::URL_TESTS_SOURCE)))
    puts "Wrote #{NormalizeTasks::URL_TESTS_FILE}"
  end
end
