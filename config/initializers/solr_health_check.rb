# frozen_string_literal: true

# Replaces Hyrax's Solr check, which pings with no timeout.
Rails.application.reloader.to_prepare do
  OkComputer::Registry.register 'solr', Hyrax::HealthChecks::SolrCheck.new(service: Hyku::SolrPing.new)
end
