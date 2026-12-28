# frozen_string_literal: true

module Hyku
  # Answers a proxy's access check (such as nginx's auth_request) before it serves an image from an external IIIF server.
  class IiifAccessController < ::ApplicationController
    # A file's storage key, <file set id>/<file id>, plus /v-<timestamp> if versioned. A looser match could name one file set here and another to the image server.
    IMAGE_REQUEST = %r{\A/iiif/2/(?<file_set_id>[\w-]+)%2F[\w-]+(?:%2Fv-\d+)?/(?!.*(?:\.\.|%2e))}i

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
