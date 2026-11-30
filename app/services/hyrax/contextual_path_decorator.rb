# frozen_string_literal: true

# OVERRIDE Hyrax 5.3.0: this route helper is used outside a controller/view,
# so there are no request URL options to carry the reader's language.
module Hyrax
  module ContextualPathDecorator
    def url_options
      return super if I18n.locale == I18n.default_locale

      super.merge(locale: I18n.locale)
    end
  end
end

Hyrax::ContextualPath.prepend Hyrax::ContextualPathDecorator
