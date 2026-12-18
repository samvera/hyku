# frozen_string_literal: true

RSpec.describe Hyku::SolrPing do
  subject(:solr_ping) { described_class.new }

  let(:connection) { Hyrax::SolrService.new.connection }

  def stub_uri(uri)
    allow(connection).to receive(:uri).and_return(uri)
    allow(Hyrax::SolrService).to receive(:new).and_return(instance_double(Hyrax::SolrService, connection:))
  end

  it 'pings the current collection' do
    expect(solr_ping.ping).to be(true)
  end

  it 'checks Solr itself when there is no collection' do
    stub_uri(URI.join(connection.uri, '../'))

    expect(solr_ping.ping).to be(true)
  end

  context 'when Solr hangs' do
    # Accepts connections into the backlog but never replies.
    let!(:server) { TCPServer.new('127.0.0.1', 0) }

    after { server.close }

    it 'fails the health check within the timeout' do
      stub_uri(URI("http://127.0.0.1:#{server.addr[1]}/solr/hydra-test/"))
      check = Hyrax::HealthChecks::SolrCheck.new(service: solr_ping)

      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      check.run

      expect(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).to be < solr_ping.timeout + 1
      expect(check).not_to be_success
      expect(check.message).to include('Solr connection failed')
    end
  end
end
