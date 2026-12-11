# frozen_string_literal: true

# OVERRIDE redis-rack 3.0.0 to serve requests without a session when Redis is down, instead of raising.
module Rack
  module Session
    module RedisDecorator
      def find_session(req, sid)
        super
      rescue ::Redis::BaseConnectionError => e
        report_unavailable(e)
        req.session.options[:skip] = true
        # Same as redis-rack's own skip path; with :skip set, Rack never saves it or sends a cookie.
        [generate_sid, {}]
      end

      # Rack treats false as "failed to save session" and sends no cookie.
      def write_session(...)
        super
      rescue ::Redis::BaseConnectionError => e
        report_unavailable(e)
        false
      end

      # Sign-out can't be completed without Redis, so it fails with a 503.
      def delete_session(...)
        super
      rescue ::Redis::BaseConnectionError
        raise Hyku::SessionStoreUnavailable
      end

      private

      def report_unavailable(error)
        Rails.logger.error("Session store unavailable (Redis), not using a session: #{error.class}: #{error.message}")
        Rails.error.report(error, handled: true)
      end
    end
  end
end

Rack::Session::Redis.prepend(Rack::Session::RedisDecorator)
