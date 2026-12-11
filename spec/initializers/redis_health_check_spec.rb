# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/initializers/redis_health_check.rb' do
  subject(:check) { OkComputer::Registry.fetch('redis') }

  it 'registers a Redis check using config/redis.yml' do
    expect(check).to be_a(OkComputer::RedisCheck)
    expect(check.redis_config).to include(Rails.application.config_for(:redis).merge(timeout: 2))
  end

  it 'passes when Redis answers' do
    check.run

    expect(check).to be_success
    expect(check.message).to start_with('Connected to redis')
  end

  it 'fails when Redis is unreachable' do
    down = OkComputer::RedisCheck.new(check.redis_config.merge(host: '127.0.0.1', port: 1))
    down.run

    expect(down).not_to be_success
  end
end
