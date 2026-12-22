# frozen_string_literal: true

# OVERRIDE Hyrax 5.3.0 to leave PDFs to PDF.js when it is the tenant's default PDF viewer

module Hyrax
  module ViewableChildWorksServiceDecorator
    private

    def pdf_clause
      super if IiifPrint::TenantConfig.use_iiif_print?
    end
  end
end

Hyrax::ViewableChildWorksService.prepend(Hyrax::ViewableChildWorksServiceDecorator)
