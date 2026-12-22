# frozen_string_literal: true

require 'addressable/uri'
require 'postrank-uri'

# OVERRIDE postrank-uri, remove after Rails 8.1 upgrade
# Backport https://github.com/postrank-labs/postrank-uri/pull/50.
# Restore the original method captured before PostRank replaces it globally.
class Addressable::URI
  alias normalized_query hyku_original_normalized_query
  remove_method :hyku_original_normalized_query
end

module PostRank
  module URI
    module HykuNormalizeOverride
      def normalize(uri, opts = {})
        super(uri.to_s.split(' ').first, opts)
      end
    end

    singleton_class.prepend(HykuNormalizeOverride)
  end
end
