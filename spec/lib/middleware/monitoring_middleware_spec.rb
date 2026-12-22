# frozen_string_literal: true

require Rails.root.join('lib', 'middleware', 'monitoring_middleware')
require 'sidekiq/api'

RSpec.describe MonitoringMiddleware do
  subject(:middleware) { described_class.new(->(_env) { [200, {}, ['downstream']] }, token:, queue_adapter: adapter) }

  let(:token) { 'secret' }
  let(:adapter) { 'good_job' }
  let(:puma_stats) { { backlog: 2, running: 5, pool_capacity: 0, max_threads: 5, requests_count: 99 } }
  let(:queued) { class_double(GoodJob::Job, pick: [3, 90.seconds.ago]) }

  before do
    allow(Puma).to receive(:stats_hash).and_return(puma_stats)
    allow(GoodJob::Job).to receive(:queued).and_return(queued)
  end

  def request_path(path, method: 'GET', auth: "Bearer #{token}")
    middleware.call(Rack::MockRequest.env_for(path, method:, 'HTTP_AUTHORIZATION' => auth))
  end

  def metrics
    request_path('/monitoring/metrics').last.join
  end

  it 'passes other paths through to the app' do
    expect(request_path('/catalog').last).to eq ['downstream']
  end

  it 'refuses other methods' do
    expect(request_path('/monitoring/metrics', method: 'POST').first).to eq 405
  end

  context 'with custom paths' do
    subject(:middleware) do
      described_class.new(->(_env) { [200, {}, ['downstream']] }, puma_stats_path: '/ops/puma', metrics_path: '/ops/metrics', token: nil)
    end

    it 'serves those paths and passes the defaults through' do
      expect(request_path('/ops/metrics').first).to eq 200
      expect(request_path('/ops/puma').first).to eq 200
      expect(request_path('/monitoring/metrics').last).to eq ['downstream']
    end
  end

  context 'without a token' do
    let(:token) { nil }

    it 'serves monitoring paths to anyone' do
      expect(request_path('/monitoring/metrics', auth: nil).first).to eq 200
      expect(request_path('/monitoring/puma_stats', auth: nil).first).to eq 200
    end
  end

  describe 'authorization' do
    it 'rejects a missing or wrong token' do
      expect(request_path('/monitoring/metrics', auth: nil).first).to eq 401
      expect(request_path('/monitoring/metrics', auth: 'Bearer wrong!').first).to eq 401
    end

    it 'accepts the token as a query parameter' do
      expect(request_path("/monitoring/metrics?token=#{token}", auth: nil).first).to eq 200
    end
  end

  describe '/monitoring/puma_stats' do
    it 'returns Puma stats as JSON' do
      status, headers, body = request_path('/monitoring/puma_stats')

      expect(status).to eq 200
      expect(headers['content-type']).to eq 'application/json'
      expect(JSON.parse(body.join)).to include('backlog' => 2, 'pool_capacity' => 0)
    end

    it 'is unavailable when Puma has not registered its stats' do
      allow(Puma).to receive(:stats_hash).and_raise(NoMethodError)

      expect(request_path('/monitoring/puma_stats').first).to eq 503
    end
  end

  describe '/monitoring/metrics' do
    it 'reports Puma stats in Prometheus format' do
      _status, headers, = request_path('/monitoring/metrics')

      expect(headers['content-type']).to eq 'text/plain; version=0.0.4'
      expect(metrics).to include("# TYPE puma_backlog gauge\npuma_backlog 2\n", "puma_pool_capacity 0\n",
                                 "# TYPE puma_requests_count counter\npuma_requests_count 99\n")
    end

    it 'skips stats Puma does not report' do
      allow(Puma).to receive(:stats_hash).and_return(backlog: 0)

      expect(metrics).to include 'puma_backlog 0'
      expect(metrics).not_to include 'puma_pool_capacity'
    end

    it 'still reports jobs when Puma has not registered its stats' do
      allow(Puma).to receive(:stats_hash).and_raise(NoMethodError)

      expect(metrics).to include "good_job_queued_jobs 3\n"
      expect(metrics).not_to include 'puma_'
    end

    context 'with GoodJob' do
      it 'reports how many jobs are waiting and for how long' do
        expect(metrics).to include "good_job_queued_jobs 3\n"
        expect(metrics[/^good_job_queue_latency_seconds (.+)$/, 1].to_f).to be_within(5).of(90)
      end

      it 'reports zero latency when no job is waiting' do
        allow(queued).to receive(:pick).and_return([0, nil])

        expect(metrics).to include("good_job_queued_jobs 0\n", "good_job_queue_latency_seconds 0\n")
      end

      it 'still reports Puma stats when the database is unavailable' do
        allow(queued).to receive(:pick).and_raise(ActiveRecord::ConnectionTimeoutError)

        expect(metrics).to include 'puma_backlog 2'
        expect(metrics).not_to include 'good_job'
      end
    end

    context 'with Sidekiq' do
      let(:adapter) { 'sidekiq' }
      let(:queues) { [instance_double(Sidekiq::Queue, size: 4, latency: 12.5), instance_double(Sidekiq::Queue, size: 1, latency: 3.0)] }

      before { allow(Sidekiq::Queue).to receive(:all).and_return(queues) }

      it 'reports jobs across all queues and the oldest wait' do
        expect(metrics).to include("sidekiq_queued_jobs 5\n", "sidekiq_queue_latency_seconds 12.5\n")
      end

      it 'still reports Puma stats when Redis is unavailable' do
        allow(Sidekiq::Queue).to receive(:all).and_raise(RedisClient::CannotConnectError)

        expect(metrics).to include 'puma_backlog 2'
        expect(metrics).not_to include 'sidekiq'
      end
    end

    context 'with another adapter' do
      let(:adapter) { 'async' }

      it 'reports only Puma stats' do
        expect(metrics).to include 'puma_backlog 2'
        expect(metrics).not_to include 'queued_jobs'
      end
    end
  end
end
