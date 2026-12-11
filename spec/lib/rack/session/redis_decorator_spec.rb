# frozen_string_literal: true

RSpec.describe Rack::Session::RedisDecorator do
  let(:inner_app) do
    lambda do |env|
      env['rack.session'][:visits] = env['rack.session'][:visits].to_i + 1
      [200, {}, [env['rack.session'][:visits].to_s]]
    end
  end
  let(:request) { Rack::MockRequest.new(Rack::Session::Redis.new(inner_app, redis_server:)) }

  context 'when Redis is up' do
    let(:redis) { Rails.application.config_for(:redis) }
    let(:redis_server) { "redis://#{redis[:host]}:#{redis[:port]}/0/redis-decorator-spec" }

    it 'persists the session' do
      cookie = request.get('/').headers['set-cookie']

      expect(request.get('/', 'HTTP_COOKIE' => cookie).body).to eq('2')
    end
  end

  context 'when Redis is down' do
    let(:redis_server) { 'redis://127.0.0.1:1/0/session' }

    before do
      allow(Rails.logger).to receive(:error)
      allow(Rails.error).to receive(:report)
    end

    it 'serves the request with an empty session and reports the error' do
      response = request.get('/', 'HTTP_COOKIE' => 'rack.session=existing-session-id')

      expect(response.status).to eq(200)
      expect(response.body).to eq('1')
      expect(Rails.logger).to have_received(:error).with(/Session store unavailable \(Redis\)/).at_least(:once)
      expect(Rails.error).to have_received(:report).with(an_instance_of(Redis::CannotConnectError), handled: true).at_least(:once)
    end
  end
end
