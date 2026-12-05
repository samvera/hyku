# frozen_string_literal: true

# OVERRIDE Hyrax to sort member works by title by default and to keep
# subcollection pagination independent of the works page.
module Hyrax
  module Collections
    module CollectionMemberSearchServiceDecorator
      DEFAULT_SORT_FIELD = 'title_ssi asc'

      def initialize(params:, user_params: nil, **)
        input = user_params || params || {}
        @subcollection_page = Integer(input[:sub_collection_page] || input['sub_collection_page'], exception: false) || 1
        super
      end

      def available_member_subcollections
        response, _docs = search_results do |builder|
          builder.page(@subcollection_page)
          builder.search_includes_models = :collections
          builder
        end
        response
      end

      def available_member_works
        sort_field = user_params[:sort] || DEFAULT_SORT_FIELD
        response, _docs = search_results do |builder|
          builder.search_includes_models = :works
          builder.merge(sort: sort_field)
          builder
        end
        response
      end
    end
  end
end

Hyrax::Collections::CollectionMemberSearchService.prepend Hyrax::Collections::CollectionMemberSearchServiceDecorator
