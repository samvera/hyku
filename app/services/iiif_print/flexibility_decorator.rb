# frozen_string_literal: true

# OVERRIDE IiifPrint v3.3.1 to build a collection's presenter from Hyrax::CollectionsController.presenter_class,
# since IiifPrint looks for a show_presenter that only works controllers have
module IiifPrint
  module FlexibilityDecorator
    private

    def build_presenter(document, ability)
      return super unless document.collection?

      Hyrax::CollectionsController.presenter_class.new(document, ability)
    end
  end
end

IiifPrint::Flexibility.singleton_class.prepend(IiifPrint::FlexibilityDecorator)
