# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'The bookmarks feature on search results', type: :request, singletenant: true, clean: true do
  let!(:test_strategy) { Flipflop::FeatureSet.current.test! }
  let!(:work) { FactoryBot.valkyrie_create(:generic_work_resource, :public, title: ['Bookmarkable work']) }
  let!(:collection) { FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Bookmarkable collection']) }
  let(:user) { FactoryBot.create(:user) }
  let(:page) { Capybara.string(response.body) }

  after { test_strategy.switch!(:bookmarks, false) }

  context 'when bookmarks are off' do
    before do
      test_strategy.switch!(:bookmarks, false)
      login_as user
    end

    it 'shows no bookmark control and no bookmarks link' do
      get search_catalog_path(q: 'Bookmarkable')

      expect(response.body).to include('Bookmarkable work')
      expect(page).not_to have_css('form.bookmark-toggle')
      expect(page).not_to have_css('#bookmarks_nav')
    end
  end

  context 'when bookmarks are on' do
    before { test_strategy.switch!(:bookmarks, true) }

    it 'shows a signed-in user a bookmark control on each result and a link to the bookmarks page' do
      login_as user
      get search_catalog_path(q: 'Bookmarkable')

      expect(page).to have_css(".search-results-title-row form.bookmark-toggle[data-doc-id='#{work.id}']")
      expect(page).to have_css(".search-results-title-row form.bookmark-toggle[data-doc-id='#{collection.id}']")
      expect(page).to have_link(id: 'bookmarks_nav', href: bookmarks_path)
    end

    it 'offers an anonymous visitor no bookmarks and makes no guest user for them' do
      expect { get search_catalog_path(q: 'Bookmarkable') }.not_to(change { User.unscoped.where(guest: true).count })

      expect(response.body).to include('Bookmarkable work')
      expect(page).not_to have_css('form.bookmark-toggle')
      expect(page).not_to have_css('#bookmarks_nav')
    end
  end
end
