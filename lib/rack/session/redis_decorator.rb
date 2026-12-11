# frozen_string_literal: true

# OVERRIDE redis-rack 3.0.0 to fall back to an empty session on any Redis connection error, not only ECONNREFUSED.
module Rack
  module Session
    module RedisDecorator
      # The fallback session has no id, which write_session can't handle.
      def find_session(req, sid)
        found_sid, session = super
        [found_sid || generate_sid, session]
      end

      def with_lock(req, default = nil)
        super
      rescue ::Redis::BaseConnectionError => e
        Rails.logger.error("Session store unavailable (Redis), using an empty session: #{e.class}: #{e.message}")
        Rails.error.report(e, handled: true)
        default
      end
    end
  end
end

Rack::Session::Redis.prepend(Rack::Session::RedisDecorator)
