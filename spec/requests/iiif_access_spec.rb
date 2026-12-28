# frozen_string_literal: true

RSpec.describe 'IIIF access checks for an external image server', type: :request, clean: true, multitenant: true do
  let(:account) { create(:account) }
  let(:read_groups) { ['public'] }
  let(:tile) { 'full/200,/0/default.jpg' }
  let(:file_set) { FactoryBot.valkyrie_create(:hyrax_file_set, read_groups:) }

  before do
    WebMock.disable!
    Apartment::Tenant.create(account.tenant)
    Apartment::Tenant.switch(account.tenant) do
      Site.update(account:)
      # Hyku drops grants to groups the tenant doesn't have.
      RolesService.create_default_hyrax_groups_with_roles!
      file_set
    end
  end

  after do
    WebMock.enable!
    Apartment::Tenant.drop(account.tenant)
  end

  def check(uri)
    get "http://#{account.cname}/check-iiif", headers: { 'X-Origin-URI' => uri }
    response.status
  end

  def sign_in_new_user
    attributes = attributes_for(:user).slice(:email, :password)
    post "http://#{account.cname}/users", params: { user: attributes.merge(password_confirmation: attributes[:password]) }
    login_as User.last
  end

  context 'with an open file set' do
    it 'allows tiles and info.json' do
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/#{tile}")).to eq 200
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/info.json")).to eq 200
    end

    it 'allows the plain slashes the image server writes in info.json' do
      expect(check("/iiif/2/#{file_set.id}/file-1/#{tile}")).to eq 200
      expect(check("/iiif/2/#{file_set.id}/file-1/v-20261209120000000/#{tile}")).to eq 200
    end

    it 'allows the key of a versioned file' do
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1%2Fv-20261209120000000/#{tile}")).to eq 200
    end

    it 'denies anything but a well-formed image request', :aggregate_failures do
      ["/iiif/2/#{file_set.id}%2Ffile-1/../../other%2Ffile/#{tile}",
       "/iiif/2/#{file_set.id}%2Ffile-1/%2e%2e/%2E%2E/other%2Ffile/#{tile}",
       "/iiif/2/#{file_set.id}%2F..%2Fother%2Ffile/#{tile}",
       "/iiif/2/#{file_set.id}%2Ffile-1%2Fother/#{tile}",
       "/iiif/2/#{file_set.id}/#{tile}",
       "/iiif/2/#{file_set.id}/file-1/../../other/file/#{tile}",
       "/iiif/2/#{file_set.id}/file-1/../../other/info.json",
       "/iiif/2/#{file_set.id}/file-1/iiif/2/other/file/#{tile}",
       "/iiif/2/#{file_set.id}%252Ffile-1/#{tile}",
       "/iiif/2/other/../#{file_set.id}/file-1/#{tile}",
       "/foo/../iiif/2/#{file_set.id}/file-1/#{tile}",
       "/iiif/3/#{file_set.id}%2Ffile-1/#{tile}",
       ''].each { |uri| expect(check(uri)).to eq(401), uri }
    end
  end

  it 'denies a file set that does not exist' do
    expect(check("/iiif/2/missing%2Ffile-1/#{tile}")).to eq 401
  end

  context 'with an institution-only file set' do
    let(:read_groups) { ['registered'] }

    it 'allows signed-in users only' do
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/#{tile}")).to eq 401
      sign_in_new_user
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/#{tile}")).to eq 200
    end
  end

  context 'with a private file set' do
    let(:read_groups) { [] }

    it 'denies visitors and users without access' do
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/#{tile}")).to eq 401
      sign_in_new_user
      expect(check("/iiif/2/#{file_set.id}%2Ffile-1/#{tile}")).to eq 401
    end
  end
end
