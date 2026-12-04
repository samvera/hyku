# frozen_string_literal: true

RSpec.describe BulkIngestTracking, type: :job do
  before { ActiveJob::Base.queue_adapter = :test }
  after  { clear_enqueued_jobs }

  let!(:grandchild_job) { stub_const('TrackingGrandchildJob', Class.new(ApplicationJob) { def perform; end }) }
  let!(:child_job) do
    stub_const('TrackingChildJob', Class.new(ApplicationJob) { def perform = TrackingGrandchildJob.perform_later })
  end
  let!(:plain_parent_job) do
    stub_const('TrackingParentJob', Class.new(ApplicationJob) { def perform = TrackingChildJob.perform_later })
  end
  let!(:bulkrax_parent_job) do
    stub_const('Bulkrax::TrackingParentJob', Class.new(Bulkrax::ApplicationJob) { def perform = TrackingChildJob.perform_later })
  end

  def last_enqueued(klass)
    enqueued_jobs.reverse.find { |job| job[:job] == klass }
  end

  it 'treats Bulkrax jobs as bulk ingest' do
    expect(bulkrax_parent_job.new).to be_bulk_ingest
    expect(plain_parent_job.new).not_to be_bulk_ingest
  end

  it 'does not flag jobs enqueued outside a bulk job' do
    plain_parent_job.perform_now
    expect(last_enqueued(child_job)['bulk_ingest']).to be false
  end

  it 'flags jobs enqueued from a Bulkrax job, across job hops' do
    bulkrax_parent_job.perform_now
    expect(last_enqueued(child_job)['bulk_ingest']).to be true

    ActiveJob::Base.execute(last_enqueued(child_job))
    expect(last_enqueued(grandchild_job)['bulk_ingest']).to be true
  end

  it 'does not leak the flag past the bulk job' do
    bulkrax_parent_job.perform_now
    expect(described_class).not_to be_active
    expect(child_job.new).not_to be_bulk_ingest
  end
end
