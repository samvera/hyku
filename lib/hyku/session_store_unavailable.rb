# frozen_string_literal: true

module Hyku
  class SessionStoreUnavailable < StandardError
    def initialize(msg = 'Session store unavailable (Redis)')
      super
    end
  end
end
