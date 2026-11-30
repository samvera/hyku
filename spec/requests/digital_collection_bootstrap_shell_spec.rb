# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Digital Collection Bootstrap shell', type: :request, singletenant: true, clean_repo: true do
  include Devise::Test::IntegrationHelpers

  let(:theme) { 'digital_collection' }

  before do
    allow_any_instance_of(ApplicationController).to receive(:home_page_theme).and_return(theme)
  end

  it 'uses a Bootstrap navbar and one search form in the homepage hero' do
    get '/'

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('nav.navbar.navbar-light .navbar-collapse')).to be_present
    expect(document.at_css('.digital-collection-hero h1')).to be_present
    expect(document.css('#search-form-header').size).to eq(1)
    expect(document.at_css('.digital-collection-hero #search-form-header')).to be_present
    expect(document.css('h1').size).to eq(1)
  end

  it 'retains the standard search form on the catalog without rendering the hero' do
    get '/catalog'

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.css('#search-form-header').size).to eq(1)
    expect(document.at_css('.digital-collection-hero')).to be_nil
    expect(document.at_css('nav.navbar.navbar-light .navbar-collapse')).to be_present
  end

  it 'keeps the dashboard masthead on the page editor' do
    sign_in create(:admin)
    get hyrax.edit_pages_path

    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('body.dashboard #masthead.fixed-top')).to be_present
    expect(document.at_css('.digital-collection-navbar')).to be_nil
  end

  it 'uses the saved alternative text for a custom banner' do
    site = Site.instance
    allow(Site).to receive(:instance).and_return(site)
    allow(site).to receive_messages(banner_image?: true, banner_image: instance_double(Hyku::AvatarUploader, url: '/test-banner.jpg'))
    ContentBlock.find_or_initialize_by(name: 'banner_image_text').update!(value: 'Ships at the dock')

    get '/'

    expect(response).to have_http_status(:ok)
    banner = Nokogiri::HTML(response.body).at_css('.digital-collection-banner')
    expect(banner['src']).to eq('/test-banner.jpg')
    expect(banner['alt']).to eq('Ships at the dock')
  end

  it 'keeps the fallback banner decorative' do
    ContentBlock.find_or_initialize_by(name: 'banner_image_text').update!(value: 'Old banner description')

    get '/'

    expect(Nokogiri::HTML(response.body).at_css('.digital-collection-banner')['alt']).to eq('')
  end

  it 'renders accessible collections as Bootstrap cards without exposing private collections' do
    public_collection = FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Maritime photographs'])
    FactoryBot.valkyrie_create(:hyku_collection, title: ['Restricted materials'])

    get '/'

    expect(response).to have_http_status(:ok)
    cards = Nokogiri::HTML(response.body).css('section[aria-labelledby="digital-collection-browse"] .card')
    expect(cards.map(&:text).map(&:squish)).to eq(['Maritime photographs'])
    expect(cards.first.at_css('h3 a')['href']).to eq(hyrax.collection_path(public_collection.id))
  end

  context 'with the default home theme' do
    let(:theme) { 'default_home' }

    it 'does not render the Digital Collection shell' do
      get '/'

      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).at_css('.digital-collection-hero')).to be_nil
    end
  end
end
