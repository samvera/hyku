# frozen_string_literal: true

require 'json'

# Puma and job queue stats (JSON and Prometheus). When a token is set, requests need it as a Bearer token or ?token=.
class MonitoringMiddleware
  PUMA_METRICS = {
    backlog: ['gauge', 'Requests accepted but not yet assigned a thread'],
    running: ['gauge', 'Threads currently spawned'],
    pool_capacity: ['gauge', 'Additional requests this process could accept now (0 = saturated)'],
    max_threads: ['gauge', 'Configured maximum threads'],
    requests_count: ['counter', 'Requests served since boot']
  }.freeze

  def initialize(app, puma_stats_path: '/monitoring/puma_stats', metrics_path: '/monitoring/metrics',
                 token: ENV.fetch('MONITORING_TOKEN', nil), queue_adapter: ENV.fetch('HYRAX_ACTIVE_JOB_QUEUE', 'sidekiq'))
    @app = app
    @puma_stats_path = puma_stats_path
    @metrics_path = metrics_path
    @token = token
    @queue_adapter = queue_adapter
  end

  def call(env)
    return @app.call(env) unless [@puma_stats_path, @metrics_path].include?(env['PATH_INFO'])
    return respond(405, 'application/json', '{"error":"method not allowed"}') unless env['REQUEST_METHOD'] == 'GET'
    return respond(401, 'application/json', '{"error":"unauthorized"}') unless authorized?(env)

    env['PATH_INFO'] == @metrics_path ? metrics : puma_stats_json
  end

  private

  def respond(status, content_type, body)
    [status, { 'content-type' => content_type, 'content-length' => body.bytesize.to_s }, [body]]
  end

  def puma_stats_json
    stats = puma_stats
    return respond(503, 'application/json', '{"error":"puma stats unavailable"}') if stats.empty?

    respond(200, 'application/json', JSON.generate(stats))
  end

  def metrics
    respond(200, 'text/plain; version=0.0.4', (puma_metrics + job_metrics).join)
  end

  def puma_metrics
    stats = puma_stats
    PUMA_METRICS.filter_map do |key, (type, help)|
      metric("puma_#{key}", type, help, stats[key]) if stats[key].is_a?(Numeric)
    end
  end

  # Puma.stats_hash raises NoMethodError until the launcher registers its stats, as under rake or a console.
  def puma_stats
    return {} unless defined?(Puma) && Puma.respond_to?(:stats_hash)

    Puma.stats_hash.transform_keys(&:to_sym)
  rescue NoMethodError
    {}
  end

  def job_metrics
    return [] unless %w[good_job sidekiq].include?(@queue_adapter)

    count, latency = @queue_adapter == 'good_job' ? good_job_queue : sidekiq_queue
    note = '(same on every web pod; use max() across pods)'
    [
      metric("#{@queue_adapter}_queued_jobs", 'gauge', "Jobs due to run that no worker has started #{note}", count),
      metric("#{@queue_adapter}_queue_latency_seconds", 'gauge', "How long the oldest queued job has been due #{note}", latency)
    ]
  rescue ActiveRecord::ActiveRecordError, RedisClient::Error
    # Puma's numbers matter most when the database or Redis is struggling.
    []
  end

  # This runs outside the Rails executor, so the connection has to be returned here.
  def good_job_queue
    count, oldest = GoodJob::Job.connection_pool.with_connection do
      GoodJob::Job.queued.pick(Arel.sql('COUNT(*)'), Arel.sql('MIN(scheduled_at)'))
    end
    [count, oldest ? (Time.current - oldest).round(1) : 0]
  end

  def sidekiq_queue
    require 'sidekiq/api'
    queues = Sidekiq::Queue.all
    [queues.sum(&:size), queues.map(&:latency).max || 0]
  end

  def authorized?(env)
    return true if @token.blank?

    provided = bearer_token(env) || Rack::Utils.parse_query(env['QUERY_STRING'].to_s)['token']
    provided.is_a?(String) && provided.bytesize == @token.bytesize && Rack::Utils.secure_compare(@token, provided)
  end

  def bearer_token(env)
    header = env['HTTP_AUTHORIZATION'].to_s
    header.delete_prefix('Bearer ') if header.start_with?('Bearer ')
  end

  def metric(name, type, help, value)
    "# HELP #{name} #{help}\n# TYPE #{name} #{type}\n#{name} #{value}\n"
  end
end
