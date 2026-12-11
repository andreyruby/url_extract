# frozen_string_literal: true

# Writes the files of the normalization of URLs, from the standards that browsers follow.
module NormalizeTasks
  # The URL tests of the web-platform-tests, which browsers run
  URL_TESTS_SOURCE = "https://raw.githubusercontent.com/web-platform-tests/wpt/master/url/resources/urltestdata.json"
  # The file of the URL tests
  URL_TESTS_FILE = "spec/fixtures/urltestdata.json"
end

namespace :normalize do
  desc "Write the URL tests of the web-platform-tests, which the specs run, from #{NormalizeTasks::URL_TESTS_SOURCE}"
  task :url_tests do
    require "net/http"

    File.write(NormalizeTasks::URL_TESTS_FILE, Net::HTTP.get(URI(NormalizeTasks::URL_TESTS_SOURCE)))
    puts "Wrote #{NormalizeTasks::URL_TESTS_FILE}"
  end
end
