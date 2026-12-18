# frozen_string_literal: true

require 'rails_helper'

module Hyku
  module Test
    class Collection < Hyrax::PcdmCollection
      include Hyrax::Schema(:core_metadata) unless Hyrax.config.collection_include_metadata?
      include Hyku::CollectionBehavior
    end
  end
end

RSpec.describe Hyku::CollectionBehavior do
  subject(:collection) { Hyku::Test::Collection.new }

  describe Hyku::Test::Collection do
    it_behaves_like 'a Hyrax::PcdmCollection'
  end

  it { is_expected.to respond_to :public? }
  it { is_expected.to respond_to :private? }
  it { is_expected.to respond_to :registered? }

  it 'stores records under its own class name while routing as a collection' do
    expect(collection.internal_resource).to eq 'Hyku::Test::Collection'
    expect(Hyku::Test::Collection.to_rdf_representation).to eq 'Hyku::Test::Collection'
    expect(Hyku::Test::Collection.model_name.route_key).to eq 'collections'
  end

  it 'has no members before it is saved' do
    expect(collection.members_of).to eq []
    expect(collection.member_collection_ids).to eq []
  end

  it 'reads its collection type from its collection type gid' do
    collection_type = FactoryBot.create(:collection_type)
    collection.collection_type_gid = collection_type.to_global_id.to_s

    expect(collection.collection_type).to eq collection_type
  end

  context 'once saved' do
    subject(:collection) { Hyrax.persister.save(resource: Hyku::Test::Collection.new(title: ['A collection'])) }

    let!(:child) do
      Hyrax.persister.save(resource: Hyku::Test::Collection.new(title: ['Child'], member_of_collection_ids: [collection.id]))
    end

    it 'is found by id' do
      expect(Hyrax.query_service.find_by(id: collection.id)).to eq collection
    end

    it 'lists its works and child collections as members' do
      work = Hyrax.persister.save(resource: Hyrax::Work.new(member_of_collection_ids: [collection.id]))

      expect(collection.members_of.map(&:id)).to contain_exactly(work.id, child.id)
    end

    it 'lists its child collections' do
      expect(collection.member_collection_ids).to eq [child.id]
    end
  end
end
