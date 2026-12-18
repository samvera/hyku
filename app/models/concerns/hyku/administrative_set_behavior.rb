# frozen_string_literal: true

module Hyku
  # What Hyku expects of an administrative set model, whatever the class is called.
  #
  # An app that never used Fedora includes this in its own class
  # (`class Department < Hyrax::AdministrativeSet`) rather than subclassing
  # AdminSetResource: config/initializers/wings.rb defines class methods on the
  # stock model that a subclass inherits, so the subclass would be indexed and
  # named as AdminSet.
  module AdministrativeSetBehavior
    extend ActiveSupport::Concern

    included do
      include Hyrax::ArResource
      include Hyrax::Permissions::Readable
      include WithPermissionTemplateShim
    end

    def member_of
      Hyrax.query_service.find_inverse_references_by(resource: self, property: :admin_set_id)
    end

    def member_collection_ids
      member_of.map(&:id)
    end
  end
end
