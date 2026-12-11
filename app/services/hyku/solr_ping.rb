# frozen_string_literal: true

module Hyku
  # Pings the current tenant's Solr on a short-timeout connection, so a hung Solr can't tie up health checks.
  class SolrPing
    attr_reader :timeout

    def initialize(timeout: 2)
      @timeout = timeout
    end

    def ping
      uri = Hyrax::SolrService.new.connection.uri
      conn = RSolr.connect(url: uri.to_s, timeout:, open_timeout: timeout)
      # Root and admin hosts have no collection to ping.
      return conn.get('admin/info/system')['responseHeader']['status'].zero? if uri.path.end_with?('/solr/')

      conn.get('admin/ping')['status'] == 'OK'
    end
  end
end
