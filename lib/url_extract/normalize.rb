# frozen_string_literal: true

# Loads the normalization of `normalize: true` ahead, such as before a fork, with the uri-idna gem.
# `UrlExtract.new` loads the normalization when it first gets the option, and uri-idna loads at the first host
# that is not ASCII. `UrlExtract::Normalization::Normalizer` describes it.
require_relative "../url_extract"
require_relative "normalization/normalizer"
require "uri/idna"
