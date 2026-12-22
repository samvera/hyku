# frozen_string_literal: true

RSpec.describe Hyrax::Collections::CollectionMemberSearchService do
  subject(:service) { described_class.new(scope:, collection: nil, params: user_params) }

  let(:config) { Blacklight::Configuration.new }
  let(:scope) { instance_double(Hyrax::CollectionsController, blacklight_config: config, current_ability: nil) }
  let(:user_params) { ActionController::Parameters.new(page: '4', per_page: '10') }
  let(:builder_class) do
    Class.new(Blacklight::SearchBuilder) do
      attr_accessor :search_includes_models
    end
  end
  let(:builder) { builder_class.new(scope).with(user_params) }
  let(:response) { Object.new }

  before do
    allow(service).to receive(:search_results) do |&build_query|
      build_query.call(builder)
      [response, []]
    end
  end

  it 'uses page one for subcollections even when works are on a later page' do
    expect(service.available_member_subcollections).to eq(response)
    expect(builder.search_includes_models).to eq(:collections)
    expect(builder.page).to eq(1)
    expect(builder.start).to eq(0)
    expect(user_params[:page]).to eq('4')
  end

  context 'with a dedicated subcollection page' do
    let(:user_params) { super().merge(sub_collection_page: '2') }

    it 'uses the requested subcollection page' do
      service.available_member_subcollections

      expect(builder.page).to eq(2)
      expect(builder.start).to eq(10)
    end
  end

  context 'with a malformed subcollection page' do
    let(:user_params) { super().merge(sub_collection_page: ['2']) }

    it 'falls back to the first subcollection page' do
      service.available_member_subcollections

      expect(builder.page).to eq(1)
    end
  end

  it 'still uses the works page for works' do
    expect(service.available_member_works).to eq(response)
    expect(builder.search_includes_models).to eq(:works)
    expect(builder.page).to eq(4)
  end
end
