# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'

# A minimal client for the SearchWorks JSON API.
class SearchWorksClient
  BASE_URL = 'https://searchworks.stanford.edu'

  def initialize(delay: 0.25)
    @delay = delay
  end

  def get_json(path, params = {})
    # be polite to SearchWorks when making a run of requests
    sleep(@delay)
    uri = URI("#{BASE_URL}#{path}")
    uri.query = URI.encode_www_form(params) unless params.empty?
    response = Net::HTTP.get_response(uri)
    raise "#{uri} returned #{response.code}" unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end
end
