# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Sitemap generation', :clean_repo, singletenant: true, type: :request do
  let(:namespace) { { 'xmlns' => 'http://www.sitemaps.org/schemas/sitemap/0.9' } }

  def locs_at(path)
    get path
    expect(response).to have_http_status(:success)
    expect(response.content_type).to match(%r{application/xml})
    Nokogiri::XML(response.body).xpath('//xmlns:loc', namespace).map(&:text)
  end

  def all_entries
    locs_at('/sitemap').flat_map { |sub_sitemap| locs_at(URI(sub_sitemap).path) }
  end

  let(:collection_id) { 'c0a0cbbd-c7fa-4d5d-b8f6-ad5fddf171fc' }
  let(:private_work_id) { '91d96555-d40f-40e5-9f27-1b20885b066a' }
  let(:public_work_id) { '8d06fd24-e84c-482b-9505-06a37a34dbe2' }
  let(:noid_shaped_work_id) { 'x346dm47c' }

  let!(:collection) { FactoryBot.create(:public_collection, id: collection_id) }
  let!(:private_work) { FactoryBot.valkyrie_create(:generic_work_resource, visibility_setting: 'restricted', id: private_work_id) }
  let!(:public_work) { FactoryBot.valkyrie_create(:generic_work_resource, visibility_setting: 'open', id: public_work_id) }
  let!(:noid_shaped_work) { FactoryBot.valkyrie_create(:generic_work_resource, visibility_setting: 'open', id: noid_shaped_work_id) }

  describe 'GET /sitemap' do
    it 'links 16 sub-sitemaps' do
      expect(locs_at('/sitemap').size).to eq(16)
    end
  end

  describe 'GET /sitemap/:id' do
    it 'lists public works through main_app and collections through the hyrax engine' do
      expect(all_entries).to include(
        match(%r{/concern/generic_works/#{public_work_id}\z}),
        match(%r{/collections/#{collection_id}\z})
      )
    end

    it 'leaves out private works' do
      expect(all_entries).not_to include(match(/#{private_work_id}/))
    end

    context 'with HYKU_SITEMAP_HASHED_IDS on' do
      around do |example|
        config = BlacklightDynamicSitemap::Engine.config
        original = config.hashed_id_field
        config.hashed_id_field = 'hashed_id_ssi'
        example.run
      ensure
        config.hashed_id_field = original
      end

      it 'lists a work whose id is not a UUID' do
        expect(all_entries).to include(match(%r{/concern/generic_works/#{noid_shaped_work_id}\z}))
      end

      it 'lists each public record once' do
        expect(all_entries.size).to eq(3)
      end

      it 'leaves out private works' do
        expect(all_entries).not_to include(match(/#{private_work_id}/))
      end
    end
  end
end
