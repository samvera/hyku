# frozen_string_literal: true

require 'action_dispatch/middleware/session/redis_store'

# Gives sessions with nobody logged in the shorter `anonymous_expire_after`, so crawlers can't fill Redis.
class RedisSessionStore < ActionDispatch::Session::RedisStore
  def write_session(req, sid, new_session, options = {})
    options = options.to_hash
    options = options.merge(expire_after: @default_options[:anonymous_expire_after]) unless logged_in?(new_session)
    super(req, sid, new_session, options)
  end

  private

  # Warden stores each logged-in scope under "warden.user.<scope>.key".
  def logged_in?(session)
    session.to_hash.any? { |key, value| value.present? && key.to_s.match?(/\Awarden\.user\..+\.key\z/) }
  end
end
