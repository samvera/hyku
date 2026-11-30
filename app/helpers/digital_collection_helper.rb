# frozen_string_literal: true

module DigitalCollectionHelper
  # Hyrax's HTML formatters need only these values. Do not give them an unfiltered presenter.
  CitationFields = Struct.new(:creator, :date_created, :publisher, :based_near_label, :title, keyword_init: true) do
    alias_method :to_s, :title
  end

  # The view loader can omit restricted or out-of-context metadata entirely.
  def digital_collection_field_visible?(presenter, profile, field)
    options = profile[field]
    options && field_visible?(options, presenter)
  end

  def digital_collection_citations(presenter, profile)
    visible = ->(field) { digital_collection_field_visible?(presenter, profile, field) }
    return {} unless visible.call(:creator) && presenter.creator.present?

    # based_near_label is normally a renderer alias, not a separate profile entry.
    show_place = visible.call(:based_near) && (!profile.key?(:based_near_label) || visible.call(:based_near_label))
    # The required title is already public in the heading and may have no YAML view entry.
    show_title = !profile.key?(:title) || visible.call(:title)
    fields = CitationFields.new(
      creator: presenter.creator,
      date_created: (presenter.date_created if visible.call(:date_created)),
      publisher: (presenter.publisher if visible.call(:publisher)),
      based_near_label: (presenter.based_near_label if show_place),
      title: show_title ? presenter.title.first.to_s : ''
    )
    theme_citations(fields)
  end
end
