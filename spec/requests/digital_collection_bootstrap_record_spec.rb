# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Digital Collection Bootstrap records', type: :request, singletenant: true, clean_repo: true do
  include Devise::Test::IntegrationHelpers

  let(:show_theme) { 'digital_collection_show' }
  let(:file_set) { FactoryBot.valkyrie_create(:hyrax_file_set, :public, title: ['harbor-scan.jpg']) }
  let(:work) do
    indexed_work(title: ['The Harbor'], description: ['Piers at dawn.'], creator: ['Detroit Publishing Co.'],
                 date_created: ['1905'], member_ids: [file_set.id])
  end

  before do
    allow_any_instance_of(ApplicationController).to receive(:show_page_theme).and_return(show_theme)
  end

  def indexed_work(resource_class = GenericWorkResource, visibility: 'open', **attributes)
    resource = Hyrax.persister.save(resource: resource_class.new(**attributes))
    Hyrax::VisibilityWriter.new(resource: resource).assign_access_for(visibility:)
    resource.permission_manager.acl.save
    Hyrax.index_adapter.save(resource:)
    resource
  end

  def document
    Nokogiri::HTML(response.body)
  end

  def sign_in_admin
    Hyrax::Group.create(name: 'admin')
    sign_in FactoryBot.create(:admin)
  end

  describe 'work show' do
    it 'puts the title and media above the detail and citation columns' do
      get "/concern/generic_works/#{work.id}"

      expect(response).to have_http_status(:ok)
      expect(document.css('.digital-collection-work h1').map { |node| node.text.squish }).to eq(['The Harbor'])
      expect(document.at_css('.digital-collection-work-byline').text).to include('Detroit Publishing Co.', '1905')
      expect(document.at_css('.digital-collection-work-viewer + .digital-collection-work-details')).to be_present
      expect(document.at_css('.digital-collection-work-viewer img.canonical-image')).to be_present
      expect(document.at_css('#digital-collection-item-details').text).to include('Piers at dawn.', 'Detroit Publishing Co.')
      expect(document.at_css('aside #digital-collection-citation')).to be_present
      expect(document.at_css('link[rel="canonical"]')['href']).to include("/concern/generic_works/#{work.id}")
    end

    it 'renders literal title characters as text when Markdown is disabled' do
      allow(Flipflop).to receive(:treat_some_user_inputs_as_markdown?).and_return(false)
      titled = indexed_work(title: ['C++: vector<int>'])
      get "/concern/generic_works/#{titled.id}"

      expect(response).to have_http_status(:ok)
      heading = document.at_css('.digital-collection-work h1')
      expect(heading.text).to eq('C++: vector<int>')
      expect(heading.element_children).to be_empty
    end

    it 'retains inline title formatting when Markdown is enabled' do
      allow(Flipflop).to receive(:treat_some_user_inputs_as_markdown?).and_return(true)
      titled = indexed_work(title: ['A **harbor** view'])
      get "/concern/generic_works/#{titled.id}"

      expect(response).to have_http_status(:ok)
      expect(document.at_css('.digital-collection-work h1 strong').text).to eq('harbor')
    end

    it 'uses the common picker, copy status and EndNote export' do
      get "/concern/generic_works/#{work.id}"

      rail = document.at_css('aside #digital-collection-citation')
      expect(rail.css('[data-citation-picker] option').map { |node| node['value'] }).to eq(%w[apa mla chicago])
      expect(rail.css('[data-citation-text]:not([hidden])').size).to eq(1)
      expect(rail.css('[data-citation-text]').map(&:text)).to all(include('Harbor'))
      expect(rail.at_css('button[data-citation-copy]')).to be_present
      expect(rail.at_css('[data-citation-copied][hidden][aria-live="polite"]')).to be_present
      expect(rail.at_css('a[href*=".endnote"]')).to be_present
      expect(document.at_css('.Z3988')['title']).to be_present
    end

    it 'keeps the EndNote export for a work with no creator' do
      uncited = indexed_work(title: ['Untitled harbor'])
      get "/concern/generic_works/#{uncited.id}"

      rail = document.at_css('#digital-collection-citation')
      expect(rail.at_css('[data-citation-picker]')).to be_nil
      expect(rail.at_css('a[href*=".endnote"]')).to be_present
    end

    it 'omits metadata hidden by the active view profile from all three citation formats' do
      record = indexed_work(title: ['A harbor view'], creator: ['Sally Green'],
                            publisher: ['Local Reading Room'], date_created: ['1927'])
      loader_name = record.flexible? ? :m3_schema_loader : :simple_schema_loader
      loader = Hyrax::Schema.public_send(loader_name)
      allow(Hyrax::Schema).to receive(loader_name).and_return(loader)
      allow(loader).to receive(:view_definitions_for).and_wrap_original do |original, **arguments|
        original.call(**arguments).with_indifferent_access.merge(publisher: { show_page: false }, date_created: { editor_only: true })
      end

      get "/concern/generic_works/#{record.id}"

      expect(response).to have_http_status(:ok)
      citations = document.css('#digital-collection-citation [data-citation-text]')
      expect(citations.size).to eq(3)
      citations.each do |citation|
        expect(citation.text).to include('Green')
        expect(citation.text).not_to include('Local Reading Room', '1927')
      end
    end

    it 'does not publish restricted M3 fields that have no display entry', flexible: true do
      schema = Hyrax::FlexibleSchema.current_record
      profile = schema.profile.deep_dup
      properties = profile.fetch('properties')
      properties.fetch('publisher').delete('view')
      properties.fetch('publisher')['admin_only'] = true
      properties.fetch('date_created').delete('view')
      properties.fetch('date_created')['editor_only'] = true
      schema.update!(profile: profile)
      record = indexed_work(title: ['Harbor sketch'], creator: ['Sally Green'],
                            publisher: ['Local Reading Room'], date_created: ['1927'], schema_version: schema.id)

      get "/concern/generic_works/#{record.id}"

      expect(response).to have_http_status(:ok)
      citations = document.css('#digital-collection-citation [data-citation-text]').map(&:text)
      expect(citations.size).to eq(3)
      expect(citations).to all(include('Harbor', 'Green'))
      expect(citations.join).not_to include('Local Reading Room', '1927')
      expect(document.at_css('.digital-collection-work-byline').text).to eq('Sally Green')
    end

    it 'keeps the work, file and locale context in member links' do
      get "/concern/generic_works/#{work.id}", params: { locale: 'fr' }

      expect(response).to have_http_status(:ok)
      link = document.at_css('#digital-collection-items a[href*="/file_sets/"]')
      expect(link.text.squish).to eq('harbor-scan.jpg')
      expect(URI.parse(link['href']).path).to end_with("/parent/#{work.id}/file_sets/#{file_set.id}")
      expect(Rack::Utils.parse_query(URI.parse(link['href']).query)).to include('locale' => 'fr')
    end

    it 'does not link to unreadable child works' do
      child = indexed_work(title: ['Restricted child'], visibility: 'restricted')
      parent = indexed_work(title: ['Public parent'], member_ids: [file_set.id, child.id])
      get "/concern/generic_works/#{parent.id}"

      items = document.at_css('#digital-collection-items')
      expect(items.text).to include('harbor-scan.jpg')
      expect(items.text).not_to include('Restricted child')
      expect(items.at_css("a[href*='#{child.id}']")).to be_nil
    end

    it 'links to the readable parent work in the Part of card' do
      parent = indexed_work(title: ['Harbor photographs'], member_ids: [work.id])
      indexed_work(title: ['Restricted parent'], member_ids: [work.id], visibility: 'restricted')
      get "/concern/generic_works/#{work.id}"

      expect(response).to have_http_status(:ok)
      links = document.css('#digital-collection-part-of a')
      expect(links.map { |link| link.text.squish }).to eq(['Harbor photographs'])
      expect(links.first['href']).to include("/concern/generic_works/#{parent.id}")
    end

    it 'shows the administrative set to signed-in readers, not guests' do
      Hyrax::Group.create!(name: 'admin')
      admin_set = Hyrax::AdminSetCreateService.find_or_create_default_admin_set
      record = indexed_work(title: ['Work in the default set'], admin_set_id: admin_set.id)
      path = "/concern/generic_works/#{record.id}"

      get path
      expect(document.at_css('#digital-collection-part-of')).to be_nil

      sign_in create(:user)
      get path
      expect(response).to have_http_status(:ok)
      expect(document.at_css('#digital-collection-part-of').text).to include(admin_set.title.first)
      expect(document.at_css('.digital-collection-work .show-actions a[href$="/edit"]')).to be_nil
    end

    it 'keeps member paging on the current work and locale' do
      children = %w[First Second].map { |name| indexed_work(title: ["#{name} child"]) }
      parent = indexed_work(title: ['Paged parent'], member_ids: children.map(&:id))
      get "/concern/generic_works/#{parent.id}", params: { rows: 1, locale: 'fr' }

      items = document.at_css('#digital-collection-items')
      expect(items.text).to include('First child')
      expect(items.text).not_to include('Second child')
      next_page = items.at_css('a[href*="page=2"]')['href']
      expect(Rack::Utils.parse_query(URI.parse(next_page).query)).to include('rows' => '1', 'locale' => 'fr')
      get next_page
      expect(document.at_css('#digital-collection-items').text).to include('Second child')
    end

    it 'keeps editor controls above the title and out of the guest view' do
      get "/concern/generic_works/#{work.id}"
      expect(document.at_css('.digital-collection-work .show-actions a[href$="/edit"]')).to be_nil

      sign_in_admin
      get "/concern/generic_works/#{work.id}"
      expect(document.at_css('.digital-collection-work .show-actions a[href$="/edit"]')).to be_present
      expect(document.at_css('.digital-collection-work > header').at_css('h1')).to be_present
    end
  end

  describe 'OER show' do
    it 'uses the themed work layout and retains the existing version relationships' do
      previous = indexed_work(OerResource, title: ['Harbor Maps, first edition'])
      current = indexed_work(OerResource, title: ['Harbor Maps'], previous_version_id: [previous.id.to_s])

      get "/concern/oers/#{current.id}"

      expect(response).to have_http_status(:ok)
      article = document.at_css('.digital-collection-work')
      expect(article).to be_present
      expect(article.at_css('h1').text).to eq('Harbor Maps')
      related = article.at_css('.related-files')
      expect(related.at_css(".attribute-filename a[href*='#{previous.id}']").text.squish).to eq('Harbor Maps, first edition')
      expect(related.text).to include('previous version')
    end
  end

  describe 'file set show' do
    let(:file_path) { "/concern/parent/#{work.id}/file_sets/#{file_set.id}" }

    it 'keeps the stock file details, metadata and activity alongside the preview' do
      get file_path

      expect(response).to have_http_status(:ok)
      expect(document.at_css('.digital-collection-file-record h1').text).to include('harbor-scan.jpg')
      expect(document.at_css('.digital-collection-file-preview #file_download')['href']).to include("/downloads/#{file_set.id}")
      expect(document.at_css('.digital-collection-file-details .file-show-details dt').text).to include('Depositor')
      expect(document.at_css('.digital-collection-file-details .table-responsive #activity')).to be_present
    end

    it 'keeps single-use links and file actions limited to editors' do
      link = SingleUseLink.create!(item_id: file_set.id.to_s, path: "/downloads/#{file_set.id}")
      get file_path
      expect(document.at_css('.single-use-links')).to be_nil

      sign_in_admin
      get file_path
      expect(document.at_css('.digital-collection-file-record .form-actions a[data-method="delete"]')).to be_present
      expect(document.at_css('.single-use-links button.copy-single-use-link')['data-clipboard-text']).to include(link.download_key)
      expect(document.at_css('a.generate-single-use-link')).to be_present
    end

    it 'keeps Hyrax authorization and copy hooks when refreshing single-use links' do
      link = SingleUseLink.create!(item_id: file_set.id.to_s, path: "/downloads/#{file_set.id}")
      get "/single_use_link/generated/#{file_set.id}"

      expect(response).to have_http_status(:redirect)
      expect(response.body).not_to include(link.download_key)

      sign_in_admin
      get "/single_use_link/generated/#{file_set.id}"

      expect(response).to have_http_status(:ok)
      expect(document.at_css('button.copy-single-use-link')['data-clipboard-text']).to include(link.download_key)
      expect(document.at_css('a.delete-single-use-link')).to be_present
    end

    it 'honors the existing downloads and social buttons settings' do
      allow(Hyrax.config).to receive(:display_media_download_link?).and_return(false)
      allow(Flipflop).to receive(:hide_social_buttons?).and_return(true)
      get file_path

      expect(response).to have_http_status(:ok)
      expect(document.at_css('.digital-collection-file-preview #file_download')).to be_nil
      expect(document.at_css('.digital-collection-file-record .social-media')).to be_nil
    end

    it 'does not expose a restricted file through its public parent' do
      restricted = FactoryBot.valkyrie_create(:hyrax_file_set, title: ['restricted-scan.jpg'], visibility_setting: 'restricted')
      parent = indexed_work(title: ['Public harbor'], member_ids: [restricted.id])
      get "/concern/parent/#{parent.id}/file_sets/#{restricted.id}"

      expect(response).not_to have_http_status(:ok)
      expect(document.at_css('.digital-collection-file-record')).to be_nil
      expect(response.body).not_to include('restricted-scan.jpg')
    end
  end

  context 'with both Digital Collection themes' do
    before do
      allow_any_instance_of(ApplicationController).to receive(:home_page_theme).and_return('digital_collection')
    end

    it 'uses one primary navigation and keeps the repository search on work pages' do
      get "/concern/generic_works/#{work.id}"

      expect(response).to have_http_status(:ok)
      expect(document.css('.digital-collection-navbar').size).to eq(1)
      expect(document.at_css('nav[aria-label="Root Menu"]')).to be_nil
      expect(document.css('#search-form-header').size).to eq(1)
    end
  end

  context 'with the default show theme' do
    let(:show_theme) { 'default_show' }

    it 'does not add the record wrappers' do
      get "/concern/generic_works/#{work.id}"
      expect(response).to have_http_status(:ok)
      expect(document.at_css('.digital-collection-work')).to be_nil

      get "/concern/parent/#{work.id}/file_sets/#{file_set.id}"
      expect(response).to have_http_status(:ok)
      expect(document.at_css('.digital-collection-file-record')).to be_nil
    end
  end
end
