# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'A collection IIIF manifest', type: :request, singletenant: true, clean: true do
  let(:public_work) { FactoryBot.valkyrie_create(:generic_work_resource, :public, title: ['Public work']) }
  let(:private_work) { FactoryBot.valkyrie_create(:generic_work_resource, title: ['Private work']) }
  let(:collection) do
    FactoryBot.valkyrie_create(:hyku_collection, :public, title: ['Listed collection'], members: [public_work, private_work])
  end
  let(:manifest) { JSON.parse(response.body) }
  let(:item_ids) { manifest['items'].pluck('id') }

  it 'lists public members as manifests for an anonymous visitor' do
    get hyrax.manifest_collection_path(collection)

    expect(response).to have_http_status(:ok)
    expect(manifest).to include('type' => 'Collection', 'label' => { 'none' => ['Listed collection'] })
    expect(item_ids).to contain_exactly(a_string_including(public_work.id.to_s))
  end

  it 'never lists a private member to an anonymous visitor' do
    get hyrax.manifest_collection_path(collection)

    expect(item_ids).not_to include(a_string_including(private_work.id.to_s))
    expect(response.body).not_to include('Private work')
  end

  it 'does not serve a private collection to an anonymous visitor' do
    private_collection = FactoryBot.valkyrie_create(:hyku_collection, title: ['Hidden collection'], members: [public_work])

    get hyrax.manifest_collection_path(private_collection)

    expect(response).not_to have_http_status(:ok)
    expect(response.body).not_to include('Hidden collection')
  end
end
