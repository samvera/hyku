# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'The bookmarks feature on search results', type: :request, singletenant: true, clean: true do
  let!(:test_strategy) { Flipflop::FeatureSet.current.test! }
  let!(:work) { FactoryBot.valkyrie_create(:generic_work_resource, :public, title: ['Bookmarkable work']) }
  let!(:collection) { FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Bookmarkable collection']) }

  after { test_strategy.switch!(:bookmarks, false) }

  context 'when bookmarks are off' do
    before { test_strategy.switch!(:bookmarks, false) }

    it 'shows no bookmark control and no bookmarks link' do
      get search_catalog_path(q: 'Bookmarkable')

      expect(response.body).to include('Bookmarkable work')
      expect(response.body).not_to include('bookmark-toggle')
      expect(response.body).not_to include('id="bookmarks_nav"')
    end
  end

  context 'when bookmarks are on' do
    before { test_strategy.switch!(:bookmarks, true) }

    it 'shows a bookmark control on each result and links to the bookmarks page' do
      get search_catalog_path(q: 'Bookmarkable')

      page = Capybara.string(response.body)
      expect(page).to have_css(".search-results-title-row form.bookmark-toggle[data-doc-id='#{work.id}']")
      expect(page).to have_css(".search-results-title-row form.bookmark-toggle[data-doc-id='#{collection.id}']")
      expect(page).to have_link(id: 'bookmarks_nav', href: bookmarks_path)
    end
  end
end
