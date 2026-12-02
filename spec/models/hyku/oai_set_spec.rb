# frozen_string_literal: true

RSpec.describe Hyku::OaiSet, :clean_repo do
  subject(:sets) { described_class.all.to_h { |set| [set.spec, set.name] } }

  let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

  before do
    test_strategy.switch!(:oai_include_empty_sets, true)
    described_class.controller = double(current_ability: ::Ability.new(nil))
    described_class.fields = CatalogController.blacklight_config.oai[:document][:set_fields]
  end

  after { test_strategy.switch!(:oai_include_empty_sets, false) }

  describe '.all' do
    let!(:admin_set) { FactoryBot.valkyrie_create(:hyku_admin_set, title: ['Theses']) }
    let!(:empty_collection) { FactoryBot.valkyrie_create(:hyrax_collection, :public, title: ['Empty collection']) }
    let!(:hidden_collection) { FactoryBot.valkyrie_create(:hyrax_collection, :public, title: ['Hidden'], hide_from_catalog_search: true) }
    let!(:private_collection) { FactoryBot.valkyrie_create(:hyrax_collection, title: ['Private']) }

    it 'lists admin sets and public collections by title, even with no records in them' do
      expect(sets).to include("admin_set:#{admin_set.id}" => 'Theses',
                              "collection:#{empty_collection.id}" => 'Empty collection')
    end

    it 'leaves out collections hidden from catalog search or not visible to the public' do
      expect(sets.keys).not_to include("collection:#{hidden_collection.id}", "collection:#{private_collection.id}")
    end

    context 'for a harvester who is logged in' do
      let(:user) { create(:user) }
      let!(:private_collection) { FactoryBot.valkyrie_create(:hyrax_collection, title: ['Private'], read_users: [user]) }

      before { described_class.controller = double(current_ability: ::Ability.new(user)) }

      it 'also lists the private collections they can see' do
        expect(sets).to include("collection:#{private_collection.id}" => 'Private')
      end
    end

    context 'with records stored under another model name for the same kind of set' do
      before do
        Hyrax::SolrService.add({ id: 'legacy-admin-set', has_model_ssim: ['Hyrax::AdministrativeSet'], title_tesim: ['Legacy admin set'] })
        Hyrax::SolrService.add({ id: 'legacy-collection', has_model_ssim: ['Hyrax::PcdmCollection'], title_tesim: ['Legacy collection'],
                                 read_access_group_ssim: ['public'] }, commit: true)
      end

      it 'lists them too' do
        expect(sets).to include('admin_set:legacy-admin-set' => 'Legacy admin set',
                                'collection:legacy-collection' => 'Legacy collection')
      end
    end
  end

  describe '#name' do
    it 'falls back to the spec when there is no title' do
      expect(described_class.new('collection:abc').name).to eq 'Collection: Abc'
    end
  end
end
