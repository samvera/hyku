# frozen_string_literal: true

# Flags jobs descended from a Bulkrax job so bulk work can be routed apart from user-facing work.
#
# @see ValkyrieCreatePluginDerivativesJob
module BulkIngestTracking
  extend ActiveSupport::Concern

  STATE_KEY = :hyku_bulk_ingest

  def self.active?
    ActiveSupport::IsolatedExecutionState[STATE_KEY] ? true : false
  end

  included do
    around_perform do |job, block|
      previous = ActiveSupport::IsolatedExecutionState[STATE_KEY]
      ActiveSupport::IsolatedExecutionState[STATE_KEY] = job.bulk_ingest?
      begin
        block.call
      ensure
        ActiveSupport::IsolatedExecutionState[STATE_KEY] = previous
      end
    end
  end

  # Captured at construction, which happens inside the enqueuing job's perform.
  def initialize(*arguments)
    super
    @bulk_ingest = BulkIngestTracking.active?
  end
  ruby2_keywords(:initialize)

  def bulk_ingest?
    @bulk_ingest || self.class.name.to_s.start_with?('Bulkrax::')
  end

  def serialize
    super.merge('bulk_ingest' => bulk_ingest?)
  end

  def deserialize(job_data)
    super
    @bulk_ingest = job_data['bulk_ingest']
  end
end
