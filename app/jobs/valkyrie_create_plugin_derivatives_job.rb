# frozen_string_literal: true

# Creates derivatives for one file with a subset of IiifPrint derivative plugins,
# or with Hyrax::DerivativeService when no plugins are given.
#
# @see ValkyrieCreateDerivativesJobDecorator
class ValkyrieCreatePluginDerivativesJob < ValkyrieCreateDerivativesJob
  BULK_QUEUE = :bulk_derivatives

  queue_as { bulk_ingest? ? BULK_QUEUE : Hyrax.config.ingest_queue_name }

  def perform(file_set_id, file_id, plugin_names = nil)
    file_metadata = Hyrax.custom_queries.find_file_metadata_by(id: file_id)
    service = derivative_service(file_metadata, plugin_names)
    Hyrax.storage_adapter.find_by(id: file_metadata.file_identifier).disk_path do |path|
      service.create_derivatives(path)
    end
    reindex_parent(file_set_id)
  end

  private

  def derivative_service(file_metadata, plugin_names)
    return Hyrax::DerivativeService.for(file_metadata) if plugin_names.nil?

    IiifPrint::PluggableDerivativeService.new(file_metadata, plugins: plugin_names.map(&:constantize))
  end
end
