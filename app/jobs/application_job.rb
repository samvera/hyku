# frozen_string_literal: true

class ApplicationJob < ActiveJob::Base
  # Raises GoodJob::InterruptError when GoodJob re-runs a job whose worker died mid-perform, so it counts toward retry_on.
  # A no-op under other adapters.
  include GoodJob::ActiveJobExtensions::InterruptErrors

  # limit to 5 attempts
  retry_on StandardError, wait: :polynomially_longer, attempts: 5 do |job, exception|
    Rails.logger.error("#{job.class.name} (#{job.job_id}) gave up after #{job.executions} attempts: #{exception.class}: #{exception.message}")
    Sentry.capture_exception(exception) if defined?(Sentry)
  end
end
