# frozen_string_literal: true

RSpec.describe ValkyrieCreatePluginDerivativesJob, type: :job do
  before { ActiveJob::Base.queue_adapter = :test }
  after  { clear_enqueued_jobs }

  let(:file_set_id)   { 'fs1' }
  let(:file_id)       { 'file1' }
  let(:file_metadata) { Hyrax::FileMetadata.new(mime_type: 'image/jp2', file_identifier: 'disk://original.jp2') }
  let(:path)          { Pathname.new('/tmp/original.jp2') }
  let(:stored_file)   { double('stored_file') }
  let(:service)       { double('derivative_service', create_derivatives: true) }

  before do
    allow(Hyrax.custom_queries).to receive(:find_file_metadata_by).with(id: file_id).and_return(file_metadata)
    allow(Hyrax.storage_adapter).to receive(:find_by).and_return(stored_file)
    allow(stored_file).to receive(:disk_path).and_yield(path)
    allow(Hyrax.query_service).to receive(:find_by).and_return(nil)
  end

  describe '#perform' do
    it 'runs only the named plugins' do
      expect(IiifPrint::PluggableDerivativeService).to receive(:new)
        .with(file_metadata, plugins: [IiifPrint::TextExtractionDerivativeService])
        .and_return(service)
      expect(service).to receive(:create_derivatives).with(path)

      ValkyrieCreateTextDerivativesJob.perform_now(file_set_id, file_id, ['IiifPrint::TextExtractionDerivativeService'])
    end

    it 'falls back to Hyrax::DerivativeService without plugin names' do
      expect(Hyrax::DerivativeService).to receive(:for).with(file_metadata).and_return(service)
      expect(service).to receive(:create_derivatives).with(path)

      ValkyrieCreateThumbnailDerivativesJob.perform_now(file_set_id, file_id)
    end

    it 'does not re-dispatch through ValkyrieCreateDerivativesJobDecorator' do
      allow(Hyrax::DerivativeService).to receive(:for).and_return(service)
      ValkyrieCreateThumbnailDerivativesJob.perform_now(file_set_id, file_id)
      expect(enqueued_jobs).to be_empty
    end
  end

  describe 'queue' do
    it 'uses the ingest queue' do
      expect(ValkyrieCreateThumbnailDerivativesJob.new(file_set_id, file_id).queue_name)
        .to eq(Hyrax.config.ingest_queue_name.to_s)
    end

    it 'uses the bulk queue for bulk ingest' do
      job = ValkyrieCreateThumbnailDerivativesJob.new(file_set_id, file_id)
      job.instance_variable_set(:@bulk_ingest, true)
      expect(job.queue_name).to eq('bulk_derivatives')
    end
  end
end
