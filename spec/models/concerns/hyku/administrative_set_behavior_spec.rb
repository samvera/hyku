# frozen_string_literal: true

require 'rails_helper'

module Hyku
  module Test
    class AdministrativeSet < Hyrax::AdministrativeSet
      include Hyrax::Schema(:core_metadata) unless Hyrax.config.admin_set_include_metadata?
      include Hyku::AdministrativeSetBehavior
    end
  end
end

RSpec.describe Hyku::AdministrativeSetBehavior do
  subject(:admin_set) { Hyku::Test::AdministrativeSet.new }

  describe Hyku::Test::AdministrativeSet do
    it_behaves_like 'a Hyrax::AdministrativeSet'
  end

  it { is_expected.to respond_to :public? }
  it { is_expected.to respond_to :private? }
  it { is_expected.to respond_to :registered? }

  it 'stores records under its own class name while routing as an admin set' do
    expect(admin_set.internal_resource).to eq 'Hyku::Test::AdministrativeSet'
    expect(Hyku::Test::AdministrativeSet.to_rdf_representation).to eq 'Hyku::Test::AdministrativeSet'
    expect(Hyku::Test::AdministrativeSet.model_name.route_key).to eq 'admin_sets'
  end

  context 'once saved' do
    subject(:admin_set) { Hyrax.persister.save(resource: Hyku::Test::AdministrativeSet.new(title: ['An admin set'])) }

    let!(:work) { Hyrax.persister.save(resource: Hyrax::Work.new(admin_set_id: admin_set.id)) }

    it 'is found by id' do
      expect(Hyrax.query_service.find_by(id: admin_set.id)).to eq admin_set
    end

    it 'lists the works it holds' do
      expect(admin_set.member_of.map(&:id).to_a).to eq [work.id]
      expect(admin_set.member_collection_ids.to_a).to eq [work.id]
    end

    it 'finds its permission template' do
      template = Hyrax::PermissionTemplate.create!(source_id: admin_set.id.to_s)

      expect(admin_set.permission_template).to eq template
    end
  end

  describe '#permission_template' do
    it 'is nil before the admin set is saved' do
      expect(admin_set.permission_template).to be_nil
    end
  end
end
