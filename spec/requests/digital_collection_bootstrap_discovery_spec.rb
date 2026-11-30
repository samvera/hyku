# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Digital Collection Bootstrap discovery', type: :request, singletenant: true, clean_repo: true do
  let(:theme) { 'digital_collection' }

  before do
    allow_any_instance_of(ApplicationController).to receive(:home_page_theme).and_return(theme)
  end

  def document
    Nokogiri::HTML(response.body)
  end

  describe 'catalog' do
    before do
      FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Maritime photographs'], keyword: ['harbor'])
      FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Maritime records'], keyword: ['navigation'])
    end

    it 'puts the stock mobile facet toggle before the results in reading order' do
      get '/catalog', params: { search_field: 'all_fields', q: 'Maritime' }

      expect(response).to have_http_status(:ok)
      expect(document.at_css('#sidebar + #content')).to be_present
      expect(document.at_css('#sidebar button[aria-controls="facet-panel-collapse"]')).to be_present
      expect(document.at_css('#content .search-result-title a').text).to include('Maritime')
    end

    it 'keeps Blacklight constraints, sort, view and feed links' do
      get '/catalog', params: { search_field: 'all_fields', q: 'Maritime', f: { keyword_sim: ['harbor'] } }

      expect(response).to have_http_status(:ok)
      expect(document.css('.search-result-title a').map(&:text)).to eq(['Maritime photographs'])
      expect(document.at_css('#appliedParams .remove')).to be_present
      expect(document.at_css('#sort-dropdown')).to be_present
      expect(document.at_css('#per_page-dropdown')).to be_present
      expect(document.at_css('.view-type-group')).to be_present
      expect(document.css('link[rel="alternate"]').map { |link| link['type'] }).to include('application/rss+xml', 'application/atom+xml', 'application/json')
    end

    it 'keeps the inherited zero-results state' do
      get '/catalog', params: { search_field: 'all_fields', q: 'zzzz-no-match' }

      expect(response).to have_http_status(:ok)
      expect(document.at_css('#content').text.squish).to include(I18n.t('blacklight.search.zero_results.title'))
      expect(document.css('.search-result-title')).to be_empty
    end
  end

  describe 'advanced search' do
    it 'renders the inherited labeled fields, match control and tips on /advanced' do
      get '/advanced'

      expect(response).to have_http_status(:ok)
      expect(document.at_css('form.advanced label[for="title"]')).to be_present
      expect(document.css('form.advanced select#op option').map { |option| option['value'] }).to contain_exactly('AND', 'OR')
      expect(document.at_css('form.advanced input#advanced-search-submit')).to be_present
      expect(document.at_css('.card .advanced-help').text).to include('YYYYMMDD')
    end

    it 'carries the requested locale into the advanced search form' do
      get '/advanced', params: { locale: 'fr' }

      expect(response).to have_http_status(:ok)
      expect(document.at_css('html')['lang']).to eq('fr')
      expect(document.at_css('form.advanced input[name="locale"]')['value']).to eq('fr')
    end

    it 'submits the inherited advanced query to Blacklight' do
      FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Maritime photographs'], keyword: ['harbor'])
      FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Navigation records'], keyword: ['navigation'])
      get '/advanced'
      form = document.at_css('form.advanced')
      search_field = form.at_css('input[name="search_field"]')['value']

      get form['action'], params: { search_field:, keyword: 'harbor', op: 'AND' }

      expect(response).to have_http_status(:ok)
      expect(document.css('.search-result-title a').map(&:text)).to eq(['Maritime photographs'])
    end

    it 'keeps the separate Blacklight advanced entry point' do
      get '/catalog/advanced'

      expect(response).to have_http_status(:ok)
      expect(document.at_css('body.catalog-advanced_search')).to be_present
      expect(document.at_css('form.advanced select#op option[value="should"]')).to be_present
      expect(document.at_css('form.advanced input[value="title"][name^="clause"][name$="[field]"]')).to be_present
    end
  end

  context 'with the default home theme' do
    let(:theme) { 'default_home' }

    it 'leaves the catalog layout unchanged' do
      get '/catalog', params: { search_field: 'all_fields', q: 'Maritime' }

      expect(response).to have_http_status(:ok)
      expect(document.at_css('#content + #sidebar')).to be_present
    end
  end
end
