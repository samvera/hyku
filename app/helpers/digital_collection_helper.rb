# frozen_string_literal: true

module DigitalCollectionHelper
  # Hyrax's HTML formatters need only these values. Do not give them an unfiltered presenter.
  CitationFields = Struct.new(:creator, :date_created, :publisher, :based_near_label, :title, keyword_init: true) do
    alias_method :to_s, :title
  end

  def digital_collection_citations(presenter, profile)
    visible = ->(field) { field_visible?(profile.fetch(field, {}), presenter) }
    return {} unless visible.call(:creator) && presenter.creator.present?

    fields = CitationFields.new(
      creator: presenter.creator,
      date_created: (presenter.date_created if visible.call(:date_created)),
      publisher: (presenter.publisher if visible.call(:publisher)),
      based_near_label: (presenter.based_near_label if visible.call(:based_near) && visible.call(:based_near_label)),
      title: visible.call(:title) ? presenter.to_s : ''
    )
    theme_citations(fields)
  end
end
