# frozen_string_literal: true

module Hyku
  # What Hyku expects of a work model, whatever the class is called.
  #
  # An app that never used Fedora includes this in its own class
  # (`class Book < Hyrax::Work`) rather than subclassing a stock work type such
  # as GenericWorkResource: config/initializers/wings.rb defines class methods on
  # the stock models that a subclass inherits, so the subclass would be indexed
  # and named as the stock type.
  module WorkBehavior
    extend ActiveSupport::Concern

    included do
      include Hyrax::ArResource
      include Hyrax::NestedWorks
    end
  end
end
