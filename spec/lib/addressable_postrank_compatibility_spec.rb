# frozen_string_literal: true

require 'rails_helper'
require 'postrank-uri'
require 'webmock/rspec'

RSpec.describe 'Addressable and PostRank URI compatibility' do
  it 'normalizes a Solr collections request after PostRank is loaded' do
    uri = 'http://solr:8983/solr/admin/collections?action=LIST'

    expect(WebMock::Util::URI.normalize_uri(uri).to_s).to include('/solr/admin/collections?action=LIST')
  end
end
