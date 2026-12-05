# frozen_string_literal: true

RSpec.describe ApplicationJob do
  let(:good_job_adapter) { GoodJob::Adapter.new(execution_mode: :external) }

  before do
    stub_const('InterruptibleTestJob', Class.new(described_class) do
      non_tenant_job

      def perform; end
    end)
    # Stubbed, not assigned: the class stays in ActiveJob::Base.descendants after the example.
    allow(InterruptibleTestJob).to receive(:queue_adapter).and_return(good_job_adapter)
  end

  after { GoodJob::Adapter.instances.delete(good_job_adapter) }

  it 'runs normally when the job was not interrupted' do
    expect(InterruptibleTestJob.perform_now).to be_nil
  end

  context 'when GoodJob keeps finding the job interrupted' do
    let(:good_job) { GoodJob::Job.find(InterruptibleTestJob.perform_later.job_id) }

    # Each pass simulates a worker killed mid-perform, then GoodJob picking the job up again.
    def run_until_finished(max_runs: 10)
      runs = 0
      until good_job.reload.finished_at || runs == max_runs
        good_job.update!(performed_at: Time.current)
        good_job.perform(lock_id: SecureRandom.uuid)
        runs += 1
      end
      runs
    end

    it 'stops after the retry_on attempts and records the error' do
      allow(Rails.logger).to receive(:error)

      expect(run_until_finished).to eq 5
      expect(good_job.error_event).to eq 'retry_stopped'
      expect(good_job.error).to start_with 'GoodJob::InterruptError'
      expect(Rails.logger).to have_received(:error).with(/InterruptibleTestJob .* gave up after 5 attempts: GoodJob::InterruptError/)
    end

    it 'reports the final interrupt to Sentry when it is loaded' do
      sentry = stub_const('Sentry', Module.new { def self.capture_exception(_exception); end })
      allow(sentry).to receive(:capture_exception)

      run_until_finished

      expect(sentry).to have_received(:capture_exception).with(instance_of(GoodJob::InterruptError)).once
    end
  end
end
