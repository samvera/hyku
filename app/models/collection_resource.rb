# frozen_string_literal: true

# Generated via
#  `rails generate hyrax:collection_resource CollectionResource`
class CollectionResource < Hyrax::PcdmCollection
  if Hyrax.config.collection_include_metadata?
    include Hyrax::Schema(:basic_metadata)
    include Hyrax::Schema(:bulkrax_metadata)
    include Hyrax::Schema(:collection_resource)
    include Hyrax::Schema(:with_thumbnail)
    # In flexible mode the compounds come from the m3 profile; include the static
    # schema only when the m3 profile is not driving the schema.
    include Hyrax::Schema(:compound_metadata) unless Hyrax.config.flexible?
  end
  include Hyku::CollectionBehavior

  prepend OrderAlready.for(:creator)
end
