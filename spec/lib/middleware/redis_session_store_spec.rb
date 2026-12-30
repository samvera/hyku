# frozen_string_literal: true

require Rails.root.join('lib', 'middleware', 'redis_session_store').to_s

RSpec.describe RedisSessionStore do
  subject(:store) { described_class.new(->(_env) {}, expire_after: 180.days, anonymous_expire_after: 1.day) }

  let(:redis) { instance_double(Redis::Store, set: 'OK') }
  let(:sid) { store.generate_sid }

  before { allow(store).to receive(:with).and_yield(redis) }

  def write(session)
    store.write_session(nil, sid, session, expire_after: 180.days)
  end

  it 'expires a session with nobody logged in after anonymous_expire_after' do
    write('_csrf_token' => 'abc', 'guest_user_id' => 'guest_1@example.com')

    expect(redis).to have_received(:set).with(sid.private_id, anything, hash_including(expire_after: 1.day))
  end

  it 'keeps expire_after for a logged-in session' do
    write('_csrf_token' => 'abc', 'warden.user.user.key' => [[1], 'salt'])

    expect(redis).to have_received(:set).with(sid.private_id, anything, hash_including(expire_after: 180.days))
  end

  it 'treats leftover Warden data without a user key as anonymous' do
    write('warden.user.user.session' => { 'last_request_at' => 1 })

    expect(redis).to have_received(:set).with(sid.private_id, anything, hash_including(expire_after: 1.day))
  end
end
