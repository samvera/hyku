# frozen_string_literal: true

module Hyku
  ##
  # With the oai_include_empty_sets feature on, OAI-PMH sets are drawn from the repository's admin
  # sets and collections rather than from facet counts on the harvestable records, so ListSets
  # includes sets with nothing in them yet and names each one by its title.
  #
  # Each entry in the catalog's `set_fields` names a `model_type` of `:admin_set` or `:collection`;
  # Hyrax::ModelRegistry resolves that to every model stored under it, mapped classes included.
  class OaiSet < BlacklightOaiProvider::SolrSet
    class << self
      def all
        return super unless Flipflop.oai_include_empty_sets?
        return if @fields.nil?

        sets = @fields.flat_map { |field| sets_for_field(field) }
        sets.empty? ? nil : sets
      end

      private

      def sets_for_field(field)
        sets = []
        Hyrax::SolrService.query_in_batches(query_for(field[:model_type]), fl: 'id,title_tesim', sort: 'title_ssi asc, id asc') do |hit|
          sets << new("#{field[:label]}:#{hit.id}", title: Array(hit['title_tesim']).first)
        end
        sets
      end

      # Admin sets are listed whatever their permissions, because their read groups describe who
      # may deposit into them, not who may discover them.
      def query_for(model_type)
        models = { has_model_ssim: rdf_representations_for(model_type).join(',') }
        return Hyrax::SolrQueryService.new.with_field_pairs(field_pairs: models, type: 'terms').build if model_type == :admin_set

        Hyrax::SolrQueryService.new(query: ['-hide_from_catalog_search_bsi:true'])
                               .with_field_pairs(field_pairs: models, type: 'terms')
                               .accessible_by(ability: @controller.current_ability)
                               .build
      end

      def rdf_representations_for(model_type)
        Hyrax::ModelRegistry.public_send(:"#{model_type}_rdf_representations")
      end
    end

    def initialize(spec, title: nil)
      super(spec)
      @title = title
    end

    def name
      @title.presence || super
    end
  end
end
