# frozen_string_literal: true

module Hyku
  # What Hyku expects of a collection model, whatever the class is called.
  #
  # An app that never used Fedora includes this in its own class
  # (`class Exhibit < Hyrax::PcdmCollection`) rather than subclassing
  # CollectionResource: config/initializers/wings.rb defines class methods on the
  # stock model that a subclass inherits, so the subclass would be indexed and
  # named as Collection.
  module CollectionBehavior
    extend ActiveSupport::Concern

    included do
      include Hyrax::ArResource
      # Provides #public?, #private? and #registered?. Contributing it back to
      # Hyrax needs an architecture discussion.
      # @see https://samvera.slack.com/archives/C0F9JQJDQ/p1705421588370699
      include Hyrax::Permissions::Readable
      include WithPermissionTemplateShim
    end

    ##
    # @return [Enumerator, Array]
    def members_of
      return [] unless persisted?

      Hyrax.query_service.custom_queries.find_members_of(collection: self)
    end

    ##
    # @return [Array]
    def member_collection_ids
      return [] unless persisted?

      Hyrax.query_service.custom_queries.find_child_collection_ids(resource: self).to_a
    end

    def collection_type
      Hyrax::CollectionType.for(collection: self)
    end
  end
end
