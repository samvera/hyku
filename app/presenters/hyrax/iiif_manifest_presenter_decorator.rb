# frozen_string_literal: true

# OVERRIDE Hyrax v5.2.0 to check the site's ssl_configured when setting protocols
# OVERRIDE Hyrax v5.3.0 to fall back to the hostname for IiifPrint's base_url, which only works controllers set
module Hyrax
  module IiifManifestPresenterDecorator
    attr_writer :iiif_version
    ##
    # @note The #search_service method is to help configure the IIIF Manifest gem
    # @note As of 3.4.2, the Hyrax::IiifManifestPresenter does not implement the
    #    #search_service.
    # @todo Write test when we incorporate the IIIF Print gem
    def search_service
      # When Hyku introduces the IIIF Print gem, we will then have a "super" method
      # which creates a URL based on the IIIF Print gem's implementation.
      # However, the IIIF Print gem has no knowledge of Site.account and so we need
      # to massage the URL to be SSL or non-SSL.
      #
      # The fallback URL is the previous implementation.
      url = if defined?(super)
              super
            else
              Rails.application.routes.url_helpers.solr_document_url(id, host: hostname)
            end
      Site.account&.ssl_configured ? url.sub(/\Ahttp:/, 'https:') : url
    end

    ##
    # OVERRIDE to find child work's filesets for IiifPrint
    # @return [Array<#to_s>]
    def member_ids
      m = model.is_a?(::SolrDocument) ? model.hydra_model : model.class
      m < Hyrax::Resource ? Array.wrap(file_ids) : Hyrax::SolrDocument::OrderedMembers.decorate(model).ordered_member_ids
    end

    def file_ids
      return Array(model.member_ids) if Flipflop.iiif_ranges?
      model["descendent_member_ids_ssim"] || model.member_ids
    end

    ##
    # @return [String] the URL where the manifest can be found
    def manifest_url
      return '' if id.blank?

      protocol = Site.account&.ssl_configured ? 'https' : 'http'
      Rails.application.routes.url_helpers.polymorphic_url([:manifest, model], host: hostname, protocol:)
    end

    def iiif_version
      @iiif_version || 3
    end

    def base_url
      super || hostname
    end

    module DisplayImagePresenterDecorator
      # override Hyrax to keep pdfs from gumming up the v3 manifest
      # in app/presenters/hyrax/iiif_manifest_presenter.rb if Flipflop.iiif_pdf? is false
      def file_set?
        super && (image? || audio? || video? || (Flipflop.iiif_pdf? && pdf?))
      end
    end
  end
end

Hyrax::IiifManifestPresenter.prepend(Hyrax::IiifManifestPresenterDecorator)
Hyrax::IiifManifestPresenter.prepend(Hyku::Ranges)
Hyrax::IiifManifestPresenter.prepend(Hyku::FileSetMetadata)
Hyrax::IiifManifestPresenter.prepend(Hyku::ViewingHint)
Hyrax::IiifManifestPresenter::DisplayImagePresenter
  .prepend(Hyrax::IiifManifestPresenterDecorator::DisplayImagePresenterDecorator)
Hyrax::IiifManifestPresenter::DisplayImagePresenter
  .include(Hyku::DisplaysItemMetadata)

# OVERRIDE IiifPrint 3.1.0 - IiifPrint's Factory decorator flattens child work
# members into their file sets, which drops the work/file-set distinction Ranges
# needs to build the table of contents. Bypass it when the feature is active.
module Hyrax
  module IiifManifestPresenterFactoryRangesDecorator
    def build
      return super unless Flipflop.iiif_ranges?

      ids.map do |id|
        solr_doc = load_docs.find { |doc| doc.id == id.to_s }
        presenter_class.for(solr_doc) if solr_doc
      end.compact
    end
  end
end

Hyrax::IiifManifestPresenter::Factory
  .prepend(Hyrax::IiifManifestPresenterFactoryRangesDecorator)
