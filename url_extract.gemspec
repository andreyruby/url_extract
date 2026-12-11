# frozen_string_literal: true

require_relative "lib/url_extract/version"

Gem::Specification.new do |spec|
  spec.name = "url_extract"
  spec.version = UrlExtract::VERSION
  spec.authors = ["Andrey"]
  spec.email = ["andreyruby@yandex.ru"]

  spec.summary = "Find and extract URLs from plain text"
  spec.description = <<~DESC.tr("\n", " ").strip
    A URL extractor / detector for plain text: finds each URL in a string,
    with its position. Trims the punctuation, unpaired brackets and HTML
    entities around a URL. Reads non-ASCII, localhost and IP URLs, www. links
    as an option, and a text in another encoding. Normalizes each URL as a
    browser does, by the URL Standard, as an option. Linear time.
  DESC
  spec.homepage = "https://github.com/andreyruby/url_extract"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.3.0"

  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["documentation_uri"] = "https://andreyruby.github.io/url_extract/"
  spec.metadata["changelog_uri"] = spec.homepage + "/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = spec.homepage + "/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["lib/**/*.rb", "sig/**/*.rbs"] << "VERSION" << "README.md" << "LICENSE.txt"
  spec.require_paths = ["lib"]

  # The hosts of the URL parser: the domain to ASCII of the WHATWG URL Standard, which browsers run
  spec.add_dependency "uri-idna", "~> 0.3"
  spec.extra_rdoc_files = ["README.md"]
  spec.rdoc_options = ["--markup", "markdown", "--main", "README.md", "--title", "UrlExtract"]
end
