# frozen_string_literal: true

require Rails.root.join('lib', 'middleware', 'monitoring_middleware')

# First, so a scrape skips Rack::Attack, sessions and tenant lookup.
Rails.application.config.middleware.insert_before 0, MonitoringMiddleware
