# frozen_string_literal: true

require 'json'
require 'searchworks_client'

# Writes a JSON snapshot of the most recently archived websites in SearchWorks,
# which the SWAP homepage displays. The homepage can't query SearchWorks itself
# because SearchWorks doesn't send CORS headers.
class RecentWebsites
  STACKS_IIIF = 'https://stacks.stanford.edu/image/iiif'
  ARCHIVED_WEBSITES = { 'f[format_hsim][]' => 'Website|Archived website' }.freeze

  # Websites are often cataloged in batches from one collection, so limit how
  # many come from each collection to keep the list varied.
  def initialize(output:, client: SearchWorksClient.new, count: 10, per_collection: 2)
    @output = output
    @client = client
    @count = count
    @per_collection = per_collection
  end

  def run
    write(recent_sites)
  end

  def recent_sites
    sites = []
    per_collection = Hash.new(0)
    each_doc do |doc|
      collection = collection(doc)
      next if collection.nil? || per_collection[collection[:id]] >= @per_collection

      site = site(doc, collection)
      next if site.nil?

      per_collection[collection[:id]] += 1
      sites << site
      break if sites.length == @count
    end
    sites
  end

  # Yields archived website records, most recently captured first.
  def each_doc(&)
    page = 1
    loop do
      docs = @client.get_json('/catalog.json', ARCHIVED_WEBSITES.merge('sort' => 'year', 'per_page' => 100,
                                                                       'page' => page))
                    .dig('response', 'docs')
      break if docs.empty?

      docs.each(&)
      page += 1
    end
  end

  # Only websites with a thumbnail that replay in SWAP are useful on the
  # homepage.
  def site(doc, collection)
    return if doc['file_id'].nil?

    replay_url = replay_url(doc['id'])
    return if replay_url.nil?

    {
      id: doc['id'],
      title: doc['title_display'],
      date: doc['pub_date'],
      url: replay_url,
      thumbnail: "#{STACKS_IIIF}/#{doc['file_id'].first.delete_suffix('.jp2')}/full/!400,400/0/default.jpg",
      collection:
    }
  end

  def collection(doc)
    value = doc.fetch('collection_with_title', []).first
    return if value.nil?

    id, title = value.split('-|-', 2)
    { id:, title:, url: "#{SearchWorksClient::BASE_URL}/view/#{id.sub(/\Aa(\d+)\z/, '\1')}" }
  end

  # The search results don't include the archived website's URL, so it has to
  # be pulled from the full record. Some websites replay elsewhere (e.g.
  # replayweb.page), and those return nil.
  def replay_url(id)
    doc = @client.get_json("/view/#{id}.json").dig('response', 'document')
    cocina = JSON.parse(doc.fetch('cocina_struct', ['{}']).first)
    urls = cocina.dig('description', 'access', 'url') || []
    urls.map { |url| url['value'] }.find { |url| url.start_with?('https://swap.stanford.edu/') }
  end

  private

  # Write to a temporary file first so pywb never serves a partial file.
  def write(sites)
    tmp = "#{@output}.tmp"
    File.write(tmp, JSON.pretty_generate(sites))
    File.rename(tmp, @output)
    sites
  end
end
