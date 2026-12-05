# frozen_string_literal: true

RSpec.describe RecentWebsites do
  subject(:recent) { described_class.new(output:, client:) }

  let(:client) { instance_double(SearchWorksClient) }
  let(:temp_dir) { Dir.mktmpdir }
  let(:output) { "#{temp_dir}/recent-websites.json" }

  def search_request(page)
    ['/catalog.json', RecentWebsites::ARCHIVED_WEBSITES.merge('sort' => 'year', 'per_page' => 100, 'page' => page)]
  end

  def search_results
    JSON.parse(File.read('spec/fixtures/recent_websites/search_results.json'))
  end

  def full_record(url)
    cocina = { 'description' => { 'access' => { 'url' => [{ 'value' => url }] } } }
    { 'response' => { 'document' => { 'cocina_struct' => [cocina.to_json] } } }
  end

  # Stubs the client with a table of [path, params] => response.
  def stub_searchworks(responses)
    allow(client).to receive(:get_json) { |path, params = {}| responses.fetch([path, params]) }
  end

  before do
    stub_searchworks(
      search_request(1) => search_results,
      search_request(2) => { 'response' => { 'docs' => [] } },
      ['/view/bc123df4567.json', {}] => full_record('https://swap.stanford.edu/*/https://newest.example.com/'),
      ['/view/cd234fg5678.json', {}] => full_record('https://swap.stanford.edu/*/https://second.example.com/'),
      ['/view/fg456hj7890.json', {}] => full_record('https://replayweb.page/?source=example.wacz')
    )
  end

  after do
    FileUtils.rm_rf(temp_dir)
  end

  it 'writes the most recent websites that replay in SWAP' do
    recent.run

    sites = JSON.parse(File.read(output))
    expect(sites.map { |site| site['title'] }).to eq(['Newest Site', 'Second Site'])
  end

  it 'describes each website and its collection' do
    expect(recent.run.first).to eq(
      id: 'bc123df4567',
      title: 'Newest Site',
      date: 'June 4, 2025',
      url: 'https://swap.stanford.edu/*/https://newest.example.com/',
      thumbnail: 'https://stacks.stanford.edu/image/iiif/bc123df4567%2Fthumbnail/full/!400,400/0/default.jpg',
      collection: {
        id: 'a12345',
        title: 'Example Collection',
        url: 'https://searchworks.stanford.edu/view/12345'
      }
    )
  end

  it 'stops paging once it has enough websites' do
    described_class.new(output:, client:, count: 1).run

    expect(client).not_to have_received(:get_json).with(*search_request(2))
  end
end
