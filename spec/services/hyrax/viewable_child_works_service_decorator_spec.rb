# frozen_string_literal: true

RSpec.describe Hyrax::ViewableChildWorksService do
  let(:solr_document) { SolrDocument.new('id' => 'viewable-child-works-work', 'member_ids_ssim' => ['viewable-child-works-fs']) }
  let(:test_strategy) { Flipflop::FeatureSet.current.test! }
  let(:default_pdf_viewer_value) { Flipflop::FeatureSet.current.feature(:default_pdf_viewer).default }
  let(:pdf_clause) { 'mime_type_ssi:application\/pdf' }

  before do
    allow(Hyrax.config).to receive(:iiif_image_server?).and_return(true)
    allow(Hyrax::SolrService).to receive(:count).and_return(1)
    test_strategy.switch!(:iiif_pdf, true)
  end

  after do
    test_strategy.switch!(:iiif_pdf, false)
    test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value)
  end

  def viewable_query
    described_class.viewable?(solr_document:, ability: Ability.new(nil))
    query = nil
    expect(Hyrax::SolrService).to have_received(:count) { |sent| query = sent }
    query
  end

  context 'when PDF.js is the default PDF viewer' do
    before { test_strategy.switch!(:default_pdf_viewer, true) }

    it 'leaves PDFs out of the viewable media' do
      query = viewable_query

      expect(query).to include('mime_type_ssi:image')
      expect(query).not_to include(pdf_clause)
    end
  end

  context 'when UV is the default PDF viewer' do
    before { test_strategy.switch!(:default_pdf_viewer, false) }

    it 'counts PDFs as viewable media' do
      expect(viewable_query).to include(pdf_clause)
    end
  end
end
