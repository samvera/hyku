# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/initializers/solr_health_check.rb' do
  it 'registers a Solr check using Hyku::SolrPing' do
    check = OkComputer::Registry.fetch('solr')

    expect(check).to be_a(Hyrax::HealthChecks::SolrCheck)
    expect(check.instance_variable_get(:@service)).to be_a(Hyku::SolrPing)
  end
end
