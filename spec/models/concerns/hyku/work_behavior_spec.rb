# frozen_string_literal: true

require 'rails_helper'
require 'hyrax/specs/shared_specs/hydra_works'

module Hyku
  module Test
    class Work < Hyrax::Work
      include Hyrax::Schema(:core_metadata) unless Hyrax.config.work_default_metadata
      include Hyku::WorkBehavior
    end
  end
end

RSpec.describe Hyku::WorkBehavior do
  subject(:work) { Hyku::Test::Work.new }

  describe Hyku::Test::Work do
    it_behaves_like 'a Hyrax::Work'
  end

  it 'stores records under its own class name' do
    expect(work.internal_resource).to eq 'Hyku::Test::Work'
    expect(Hyku::Test::Work.to_rdf_representation).to eq 'Hyku::Test::Work'
  end

  it 'accepts the registered work types as children' do
    expect(work).to respond_to :in_works_ids
    expect(Hyku::Test::Work.valid_child_concerns).to eq Hyrax.config.curation_concerns
  end

  it 'is found by id once saved' do
    saved = Hyrax.persister.save(resource: Hyku::Test::Work.new)

    expect(Hyrax.query_service.find_by(id: saved.id)).to eq saved
  end
end
