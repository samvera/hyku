# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'config/initializers/good_job.rb' do
  let(:ui_jobs) do
    [ValkyrieIngestJob, ValkyrieCharacterizationJob, ValkyrieCreateDerivativesJob, Hyrax::GrantEditToMembersJob]
  end
  let(:import_jobs) do
    [Bulkrax::ImporterJob, Bulkrax::ImportWorkJob, Bulkrax::ImportFileSetJob, Bulkrax::CreateRelationshipsJob]
  end
  let(:job_classes) { ui_jobs + import_jobs }

  around do |example|
    original = ActiveJob::Base.descendants.index_with(&:priority)
    example.run
    original.each { |klass, priority| klass.priority = priority unless klass.priority == priority }
  end

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with('HYRAX_ACTIVE_JOB_QUEUE', 'sidekiq').and_return('good_job')
    load Rails.root.join('config', 'initializers', 'good_job.rb')
  end

  it 'dequeues UI-triggered jobs before Bulkrax import jobs enqueued earlier' do
    jobs = job_classes.reverse.map { |klass| GoodJob::Job.build_for_enqueue(klass.new).tap(&:save!) }

    ordered = GoodJob::Job.where(id: jobs.map(&:id)).priority_ordered.pluck(:job_class)

    expect(ordered.first(ui_jobs.size)).to match_array(ui_jobs.map(&:name))
  end
end
