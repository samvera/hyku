# frozen_string_literal: true

# OVERRIDE Hyrax v5.2.0
# @see ValkyrieCreateLargeDerivativesJob
# @see ValkyrieCreatePluginDerivativesJob
module ValkyrieCreateDerivativesJobDecorator
  # OVERRIDE: Divert audio and video derivative creation to ValkyrieCreateLargeDerivativesJob,
  # and split the rest into a thumbnail job and an OCR job.
  def perform(file_set_id, file_id, *args)
    return super if is_a?(ValkyrieCreateLargeDerivativesJob)

    file_metadata = Hyrax.custom_queries.find_file_metadata_by(id: file_id)
    if file_metadata.video? || file_metadata.audio?
      ValkyrieCreateLargeDerivativesJob.perform_later(file_set_id, file_id, *args)
      return true
    end

    enqueue_derivative_jobs(file_set_id, file_id, iiif_print_plugins(file_metadata))
    true
  end

  private

  def enqueue_derivative_jobs(file_set_id, file_id, plugins)
    return ValkyrieCreateThumbnailDerivativesJob.perform_later(file_set_id, file_id) if plugins.nil?

    text, other = plugins.partition { |plugin| plugin <= IiifPrint::TextExtractionDerivativeService }
    ValkyrieCreateThumbnailDerivativesJob.perform_later(file_set_id, file_id, other.map(&:name)) if other.any?
    ValkyrieCreateTextDerivativesJob.perform_later(file_set_id, file_id, text.map(&:name)) if text.any?
  end

  # @return [Array<Class>, nil] nil when IiifPrint derivatives are off for this file
  def iiif_print_plugins(file_metadata)
    service = Hyrax::DerivativeService.for(file_metadata)
    return unless service.is_a?(IiifPrint::TenantConfig::DerivativeService)

    pluggable = service.iiif_print_service_instance
    return unless pluggable.respond_to?(:services)

    pluggable.services(:create_derivatives).map(&:class)
  end
end

ValkyrieCreateDerivativesJob.prepend(ValkyrieCreateDerivativesJobDecorator)
