# frozen_string_literal: true

module Hyku
  # Answers a proxy's access check (such as nginx's auth_request) before it serves an image from an external IIIF server.
  class IiifAccessController < ::ApplicationController
    PARAMETER = /(?!\.)(?:[\w.,:!^-]|%(?:21|2C|3A|5E))+/

    # Exactly <file set id>/<file id>, plus /v-<timestamp> if versioned, then info.json or the four IIIF parameters.
    IMAGE_REQUEST = %r{\A/iiif/2/(?<file_set_id>[\w-]+)(?:%2F|/)[\w-]+(?:(?:%2F|/)v-\d+)?/
                       (?:info\.json|#{PARAMETER}/#{PARAMETER}/#{PARAMETER}/#{PARAMETER})(?:\?.*)?\z}ix

    def show
      allowed = file_set_id && current_ability.can?(:show, file_set_id)
      head(allowed ? :ok : :unauthorized)
    rescue Blacklight::Exceptions::RecordNotFound
      head :unauthorized
    end

    private

    def file_set_id
      IMAGE_REQUEST.match(request.headers['X-Origin-URI'].to_s)&.[](:file_set_id)
    end
  end
end
