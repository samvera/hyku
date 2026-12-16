# frozen_string_literal: true
#
# OVERRIDE: Hyrax v5.3.0: Count works over time with one Solr request when
# running in Valkyrie-only (no Wings/Fedora) mode. Hyrax's own query there
# ignores the work type and counts at most 10 works per point.
# See https://github.com/samvera/hyrax/issues/7379 and
# https://github.com/samvera/hyrax/issues/6974

module Hyrax
  module Statistics
    module Works
      module OverTimeDecorator
        def points
          return super unless non_wings_valkyrie?

          dates = []
          x = @x_min
          while x <= @x_max
            dates << x
            x += @delta_x.days
          end

          counts = work_counts(dates.map { |date| query(@x_min, date) })
          dates.map { |date| [@x_output.call(date), counts.fetch(query(@x_min, date))] }
        end

        private

        # @return [Hash{String => Integer}] the number of works matching each query
        def work_counts(queries)
          models = query_service.relation.allowable_types.map { |model| "\"#{model}\"" }.join(' OR ')
          Hyrax::SolrService.query_result("has_model_ssim:(#{models})", rows: 0, facet: true, 'facet.query': queries)
                            .dig('facet_counts', 'facet_queries')
        end

        def non_wings_valkyrie?
          Hyrax.config.use_valkyrie? && Hyrax.config.disable_wings
        end
      end
    end
  end
end

Hyrax::Statistics::Works::OverTime.prepend(Hyrax::Statistics::Works::OverTimeDecorator)
