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
          return [] if dates.empty?

          total = 0
          dates.zip([0, *new_work_counts(dates)]).map { |date, count| [@x_output.call(date), total += count] }
        end

        private

        # @return [Array<Integer>] the number of works created between each date and the next
        def new_work_counts(dates)
          models = query_service.relation.allowable_types.map { |model| "\"#{model}\"" }.join(' OR ')
          Hyrax::SolrService.query_result("has_model_ssim:(#{models})",
                                          fq: query(dates.first, dates.last),
                                          rows: 0,
                                          facet: true,
                                          'facet.range': 'system_create_dtsi',
                                          'facet.range.start': dates.first.utc.xmlschema,
                                          'facet.range.end': dates.last.utc.xmlschema,
                                          'facet.range.gap': "+#{@delta_x}DAYS",
                                          # A work created exactly on a date counts toward that date's point.
                                          'facet.range.include': %w[upper edge])
                            .dig('facet_counts', 'facet_ranges', 'system_create_dtsi', 'counts').each_slice(2).map(&:last)
        end

        def non_wings_valkyrie?
          Hyrax.config.use_valkyrie? && Hyrax.config.disable_wings
        end
      end
    end
  end
end

Hyrax::Statistics::Works::OverTime.prepend(Hyrax::Statistics::Works::OverTimeDecorator)
