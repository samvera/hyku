# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Digital Collection Bootstrap collection show', type: :request, singletenant: true, clean_repo: true do
  include Devise::Test::IntegrationHelpers

  let(:show_theme) { 'digital_collection_show' }
  let(:owner) { create(:user) }
  let(:collection) do
    FactoryBot.valkyrie_create(
      :hyku_collection, :public, user: owner, title: ['Harbor photographs'], description: ['Scenes from the waterfront.']
    )
  end
  let(:path) { hyrax.collection_path(collection.id) }

  before do
    allow_any_instance_of(ApplicationController).to receive(:show_page_theme).and_return(show_theme)
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def add_work(title, member: true, visibility: 'open')
    resource = GenericWorkResource.new(title: [title], member_of_collection_ids: member ? [collection.id] : [])
    resource = Hyrax.persister.save(resource:)
    Hyrax::VisibilityWriter.new(resource:).assign_access_for(visibility:)
    resource.permission_manager.acl.save
    Hyrax.index_adapter.save(resource:)
  end

  def add_subcollection(title, public: true)
    traits = public ? [:public] : []
    FactoryBot.valkyrie_create(:hyku_collection, *traits, title: [title], member_of_collection_ids: [collection.id])
  end

  def save_branding(role, alt:, target_url: nil)
    CollectionBrandingInfo.new(collection_id: collection.id.to_s, role:, filename: "#{role}.png", alt_txt: alt,
                               target_url:).save('unused', false)
  end

  def work_titles
    document.css('#digital-collection-works .media-heading a').map { |link| link.text.squish }
  end

  it 'shows the collection title, a labeled member search, and details without a banner image' do
    get path

    expect(response).to have_http_status(:ok)
    hero = document.at_css('.digital-collection-collection-hero')
    expect(hero.at_css('h1').text).to eq('Harbor photographs')
    expect(hero.css('.badge').map { |badge| badge.text.squish }).to include('Public')
    expect(hero.at_css('.digital-collection-collection-banner')).to be_nil
    expect(hero.at_css('label[for="collection_search"]')).to be_present
    expect(hero.at_css('input#collection_search')['name']).to eq('cq')
    expect(document.at_css('#digital-collection-details').text).to include('Scenes from the waterfront.')
    expect(document.at_css('#digital-collection-details .representative-media')).to be_present
    expect(URI.parse(document.at_css('link[rel="canonical"]')['href']).path).to eq(path)
  end

  it 'uses the saved alternative text for the banner and linked logo' do
    save_branding('banner', alt: 'Steamships in the harbor')
    save_branding('logo', alt: 'Maritime Museum', target_url: 'https://example.org/museum')

    get path

    expect(response).to have_http_status(:ok)
    banner = document.at_css('.digital-collection-collection-banner')
    expect(banner['src']).to end_with('/banner/banner.png')
    expect(banner['alt']).to eq('Steamships in the harbor')
    logo = document.at_css('.digital-collection-collection-logos a[href="https://example.org/museum"] img')
    expect(logo['alt']).to eq('Maritime Museum')
  end

  it 'keeps a banner with no saved alternative text decorative' do
    save_branding('banner', alt: '')

    get path

    expect(response).to have_http_status(:ok)
    expect(document.at_css('.digital-collection-collection-banner')['alt']).to eq('')
  end

  it 'searches only accessible members and keeps the Hyrax sort and view controls' do
    add_work('Harbor ferry')
    add_work('Warehouse')
    add_work('Harbor private log', visibility: 'restricted')
    add_work('Harbor outsider', member: false)
    add_subcollection('Harbor maps')
    add_subcollection('Harbor private maps', public: false)

    get path, params: { cq: 'Harbor' }

    expect(response).to have_http_status(:ok)
    expect(work_titles).to eq(['Harbor ferry'])
    expect(document.at_css('#digital-collection-subcollections').text).to include('Harbor maps')
    expect(document.at_css('#digital-collection-subcollections').text).not_to include('Harbor private maps')
    expect(document.at_css('#digital-collection-works .per_page select[name="sort"]')).to be_present
    expect(document.at_css('#digital-collection-works .view-type-group a.view-type-gallery')).to be_present
    expect(document.at_css('.show-actions-container a[data-method="delete"]')).to be_nil
  end

  it 'keeps work and subcollection paging independent' do
    add_work('A ferry')
    add_work('B ferry')
    add_subcollection('A maps')
    add_subcollection('B maps')

    get path, params: { per_page: 1 }
    expect(response).to have_http_status(:ok)
    first_works = work_titles
    first_subcollections = document.at_css('#digital-collection-subcollections').text
    get document.at_css('#digital-collection-works a[rel="next"]')['href']

    expect(response).to have_http_status(:ok)
    second_works = work_titles
    expect(first_works + second_works).to contain_exactly('A ferry', 'B ferry')
    expect(document.at_css('#digital-collection-subcollections').text).to eq(first_subcollections)
    get document.at_css('#digital-collection-subcollections a[rel="next"]')['href']

    expect(response).to have_http_status(:ok)
    expect(work_titles).to eq(second_works)
    expect(document.at_css('#digital-collection-subcollections').text).not_to eq(first_subcollections)
  end

  it 'shows collection-scoped feedback when no members match' do
    add_work('Harbor ferry')
    get path, params: { cq: 'NoMatchingMember' }

    expect(response).to have_http_status(:ok)
    results = document.at_css('#digital-collection-results')
    expect(results.at_css('h2').text.squish).to eq(I18n.t('hyrax.dashboard.collections.show.search_results'))
    expect(results.text).to include(I18n.t('blacklight.search.zero_results.title'))
    expect(work_titles).to be_empty
  end

  it 'lands above matching subcollections without reporting zero results' do
    add_subcollection('Harbor maps')
    add_work('Warehouse')

    get path, params: { cq: 'Harbor' }

    expect(response).to have_http_status(:ok)
    search = document.at_css('#collection_search').ancestors('form').first
    anchor = URI.parse(search['action']).fragment
    results = document.at_css("##{anchor}")
    expect(results.at_css('#digital-collection-subcollections').text).to include('Harbor maps')
    expect(results.text).not_to include(I18n.t('blacklight.search.zero_results.title'))
    expect(work_titles).to be_empty
  end

  it 'keeps the authorized collection owner actions on the public page' do
    sign_in owner
    get path

    expect(response).to have_http_status(:ok)
    actions = document.at_css('.collection-title-row-wrapper[data-source="show"]')
    expect(actions['data-id']).to eq(collection.id.to_s)
    expect(actions.at_css("a[href='#{hyrax.edit_dashboard_collection_path(collection)}']")).to be_present
  end

  context 'with both Digital Collection themes' do
    before do
      allow_any_instance_of(ApplicationController).to receive(:home_page_theme).and_return('digital_collection')
    end

    it 'keeps repository search and collection search without duplicating navigation' do
      get path

      expect(response).to have_http_status(:ok)
      expect(document.css('.digital-collection-navbar').size).to eq(1)
      expect(document.at_css('nav[aria-label="Root Menu"]')).to be_nil
      expect(document.css('#search-form-header').size).to eq(1)
      expect(URI.parse(document.at_css('#search-form-header')['action']).path).to eq('/catalog')
      expect(document.at_css('#collection_search')['name']).to eq('cq')
    end
  end

  context 'with the default show theme' do
    let(:show_theme) { 'default_show' }

    it 'leaves the stock collection template in place' do
      get path

      expect(response).to have_http_status(:ok)
      expect(document.at_css('.hyc-container .hyc-title h1').text.squish).to eq('Harbor photographs')
      expect(document.at_css('.digital-collection-collection-hero')).to be_nil
    end
  end
end
