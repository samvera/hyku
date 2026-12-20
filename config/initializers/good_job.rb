
# frozen_string_literal: true

if ENV.fetch('HYRAX_ACTIVE_JOB_QUEUE', 'sidekiq') == 'good_job'
  Rails.application.configure do
    # Configure options individually...
    config.good_job.preserve_job_records = true
    config.good_job.retry_on_unhandled_error = false
    config.good_job.on_thread_error = ->(exception) { Sentry.capture_exception(exception) }
    config.good_job.execution_mode = :external
    config.good_job.enable_pauses = true
    # config.good_job.queues = '*'
    config.good_job.shutdown_timeout = 60 # seconds
    config.good_job.poll_interval = 5
    # config.good_job.enable_cron = true
    # config.good_job.cron = { example: { cron: '0 * * * *', class: 'ExampleJob'  } }
  end

  # Wrapping this in an after_initialize block to ensure that all constants are loaded
  Rails.application.config.after_initialize do
    # GoodJob 4+: lower runs sooner (default 0). Interactive work first, bulk imports and activity events last.
    Bulkrax::ScheduleRelationshipsJob.priority = -50
    CreateDerivativesJob.priority = -40
    ValkyrieCreateDerivativesJob.priority = -40
    ValkyrieCreateLargeDerivativesJob.priority = -40
    CharacterizeJob.priority = -30
    ValkyrieCharacterizationJob.priority = -30
    Hyrax::GrantEditToMembersJob.priority = -10
    ImportUrlJob.priority = -10
    IngestJob.priority = -10
    ValkyrieIngestJob.priority = -10
    ApplicationJob.priority = 0
    AttachFilesToWorkJob.priority = 1
    Bulkrax::ImportWorkJob.priority = 5
    Bulkrax::ImportFileSetJob.priority = 15
    Bulkrax::CreateRelationshipsJob.priority = 20
    Bulkrax::ImporterJob.priority = 20
    IiifPrint::Jobs::CreateRelationshipsJob.priority = 20
    ContentDepositEventJob.priority = 50
    ContentUpdateEventJob.priority = 50
    FileSetAttachedEventJob.priority = 50
  end
end
