# frozen_string_literal: true

# OVERRIDE Bulkrax 10.0.1 to flag jobs enqueued from Bulkrax jobs as bulk ingest
module Bulkrax
  module ApplicationJobDecorator
    def self.prepended(base)
      base.include(BulkIngestTracking)
    end
  end
end

Bulkrax::ApplicationJob.prepend(Bulkrax::ApplicationJobDecorator)
