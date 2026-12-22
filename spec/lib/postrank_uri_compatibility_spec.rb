# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'PostRank URI compatibility' do
  it 'normalizes Solr requests through WebMock' do
    uri = WebMock::Util::URI.normalize_uri('http://solr:8983/solr/admin/collections?action=LIST')

    expect(uri.to_s).to eq('http://solr:8983/solr/admin/collections?action=LIST')
  end

  it 'normalizes a URL followed by whitespace and text' do
    expect(PostRank::URI.normalize('https://example.com/path extra').to_s).to eq('https://example.com/path')
  end
end
