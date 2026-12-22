# frozen_string_literal: true

RSpec.describe Hyku::WorkShowPresenter do
  let(:work) { FactoryBot.valkyrie_create(:generic_work_resource, :with_one_file_set) }
  let(:document) { work.to_solr }
  let(:solr_document) { SolrDocument.new(document) }
  let(:request) { double(base_url: 'http://test.host', host: 'http://test.host') }
  let(:ability) { nil }
  let(:presenter) { described_class.new(solr_document, ability, request) }
  let(:default_pdf_viewer_value) { Flipflop::FeatureSet.current.feature(:default_pdf_viewer).default }

  describe "#manifest_url" do
    subject { presenter.manifest_url }

    let(:document) { { "has_model_ssim" => ['GenericWork'], 'id' => '99' } }

    it { is_expected.to eq 'http://test.host/concern/generic_works/99/manifest' }
  end

  describe "#iiif_viewer?" do
    around do |example|
      RSpec::Mocks.configuration.verify_partial_doubles = false
      example.run
      RSpec::Mocks.configuration.verify_partial_doubles = true
    end

    subject { presenter.iiif_viewer? }

    before do
      allow(solr_document).to receive(:representative_id).and_return(solr_document.member_ids.first)
      allow(ability).to receive(:can?).and_return true
      allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:image?).and_return false
      allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:pdf?).and_return false
      allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:video?).and_return false
      allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:audio?).and_return false
    end

    context 'method owner' do
      # Order, not just ownership: behind the IiifPrint decorator the override still
      # loads and every other expectation here still passes, but never runs.
      it 'resolves the media viewer override ahead of the IiifPrint decorator' do
        ancestors = described_class.ancestors

        expect(presenter.method(:iiif_viewer?).owner).to eq(Hyku::MediaViewerBehavior)
        expect(ancestors.index(Hyku::MediaViewerBehavior))
          .to be < ancestors.index(IiifPrint::TenantConfig::WorkShowPresenterDecorator)
      end
    end

    context "for a PDF file" do
      let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

      before { allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:pdf?).and_return true }
      # Return state of the tenant to the default after test suite
      after { test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value) }

      context 'when the tenant is not configured to use IIIF Print' do
        before do
          test_strategy.switch!(:default_pdf_viewer, true)
          allow(Hyrax::ViewableChildWorksService).to receive(:viewable?).and_return(false)
        end

        it { is_expected.to be false }

        context 'with IIIF PDF Support on' do
          before { test_strategy.switch!(:iiif_pdf, true) }
          after { test_strategy.switch!(:iiif_pdf, false) }

          it { is_expected.to be false }
        end
      end

      context 'when the tenant is configured to use IIIF Print' do
        before { test_strategy.switch!(:default_pdf_viewer, false) }

        it { is_expected.to be true }
      end
    end

    context 'when use_iiif_print? is false and child works are viewable' do
      let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

      before do
        test_strategy.switch!(:default_pdf_viewer, true)
        allow(Hyrax::ViewableChildWorksService).to receive(:viewable?).and_return(true)
      end

      after { test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value) }

      it 'delegates to Hyrax base which checks child_works_viewable?' do
        is_expected.to be true
      end
    end

    context "for an audio file" do
      let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

      before do
        test_strategy.switch!(:default_pdf_viewer, false)
        allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:audio?).and_return true
      end

      after { test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value) }

      it { is_expected.to be true }
    end

    context "for an image file" do
      let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

      before do
        test_strategy.switch!(:default_pdf_viewer, false)
        allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:image?).and_return true
      end

      after { test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value) }

      it { is_expected.to be true }
    end

    context "for a video file" do
      let!(:test_strategy) { Flipflop::FeatureSet.current.test! }

      before do
        test_strategy.switch!(:default_pdf_viewer, false)
        allow_any_instance_of(Hyrax::FileSetPresenter).to receive(:video?).and_return true
      end

      after { test_strategy.switch!(:default_pdf_viewer, default_pdf_viewer_value) }

      it { is_expected.to be true }
    end
  end

  context "when the work has valid doi and isbns" do
    # the values are set in generic_work_resource factory
    describe "#doi" do
      it "extracts the DOI from the identifiers" do
        expect(presenter.doi).to eq('10.1038/nphys1170')
      end
    end

    describe "#isbns" do
      it "extracts ISBNs from the identifiers" do
        expect(presenter.isbns)
          .to match_array(%w[978-83-7659-303-6 978-3-540-49698-4 9790879392788
                             3-921099-34-X 3-540-49698-x 0-19-852663-6])
      end
    end
  end

  context "when the identifier is nil" do
    let(:document) do
      { "identifier_tesim" => nil }
    end

    describe "#doi" do
      it "is nil" do
        expect(presenter.doi).to be_nil
      end
    end

    describe "#isbns" do
      it "is nil" do
        expect(presenter.isbns).to be_nil
      end
    end
  end

  context "when the work has a doi only" do
    let(:document) do
      { "identifier_tesim" => ['10.1038/nphys1170'] }
    end

    describe "#isbns" do
      it "is empty" do
        expect(presenter.isbns).to be_empty
      end
    end
  end

  context "when the work has isbn(s) only" do
    let(:document) do
      { "identifier_tesim" => ['ISBN:978-83-7659-303-6'] }
    end

    describe "#doi" do
      it "is empty" do
        expect(presenter.doi).to be_empty
      end
    end
  end

  context "when the work's identifiers are not valid doi or isbns" do
    # FOR CONSIDERATION: validate format when a user adds an identifier?
    let(:document) do
      { "identifier_tesim" => %w[3207/2959859860 svnklvw24 0470841559.ch1] }
    end

    describe "#doi" do
      it "is empty" do
        expect(presenter.doi).to be_empty
      end
    end

    describe "#isbns" do
      it "is empty" do
        expect(presenter.isbns).to be_empty
      end
    end

    describe "#parent_works" do
      let(:public_doc) { double(SolrDocument, public?: true) }
      let(:non_public_doc) { double(SolrDocument, public?: false) }
      let(:parent_docs) { [public_doc, non_public_doc] }
      let(:current_user) { double(User, ability: double) }

      before do
        allow(solr_document).to receive(:load_parent_docs).and_return(parent_docs)
      end

      it 'returns the parent works of the solr document' do
        parent_docs.each do |doc|
          allow(doc).to receive(:public?).and_return(true) # Assumes all parent docs are public
        end

        expect(presenter.parent_works).to eq(parent_docs)
      end

      context 'when a public doc is not public' do
        it 'excludes non-public documents' do
          allow(non_public_doc).to receive(:public?).and_return(false)

          expect(presenter.parent_works).to eq([public_doc])
        end
      end

      context 'with a current user and their ability' do
        it 'filters based on user ability' do
          allow(current_user.ability).to receive(:can?).with(:read, public_doc).and_return(false)
          allow(current_user.ability).to receive(:can?).with(:read, non_public_doc).and_return(true)

          expect(presenter.parent_works(current_user)).to eq([non_public_doc])
        end
      end
    end
  end

  describe "#show_pdf_viewer?" do
    subject { presenter.show_pdf_viewer? }

    let(:pdf_presenter) { double("IiifFileSetPresenter", pdf?: true) }

    before do
      allow(Flipflop).to receive(:default_pdf_viewer?).and_return(true)
      allow(presenter).to receive(:file_set_presenters).and_return([pdf_presenter])
    end

    context "when show_pdf_viewer returns an empty string" do
      before { allow(presenter).to receive(:show_pdf_viewer).and_return("") }

      it { is_expected.to be_nil }
    end

    context "when show_pdf_viewer returns true" do
      before { allow(presenter).to receive(:show_pdf_viewer).and_return(true) }

      it { is_expected.to be true }
    end

    context "when default_pdf_viewer feature is disabled" do
      before do
        allow(Flipflop).to receive(:default_pdf_viewer?).and_return(false)
        allow(presenter).to receive(:show_pdf_viewer).and_return(true)
      end

      it { is_expected.to be_nil }
    end
  end

  describe "#show_pdf_download_button?" do
    subject { presenter.show_pdf_download_button? }

    let(:pdf_presenter) { double("IiifFileSetPresenter", pdf?: true) }

    before do
      allow(Hyrax.config).to receive(:display_media_download_link?).and_return(true)
      allow(presenter).to receive(:file_set_presenters).and_return([pdf_presenter])
    end

    context "when show_pdf_download_button returns an empty string" do
      before { allow(presenter).to receive(:show_pdf_download_button).and_return("") }

      it { is_expected.to be_nil }
    end

    context "when show_pdf_download_button returns true" do
      before { allow(presenter).to receive(:show_pdf_download_button).and_return(true) }

      it { is_expected.to be true }
    end

    context "when display_media_download_link is disabled" do
      before do
        allow(Hyrax.config).to receive(:display_media_download_link?).and_return(false)
        allow(presenter).to receive(:show_pdf_download_button).and_return(true)
      end

      it { is_expected.to be_nil }
    end
  end

  describe "#valid_child_concerns" do
    let(:enabled_works) { ["GenericWork", "Image"] }
    let(:all_concerns) { [GenericWork, Image, Etd] }

    before do
      account_double = double("Account", cname: nil)
      site_double = double("Site",
                          available_works: enabled_works,
                          default_work_image: double(url: nil),
                          account: account_double,
                          institution_label: nil)
      allow(Site).to receive(:instance).and_return(site_double)
      allow_any_instance_of(Hyrax::WorkShowPresenter).to receive(:valid_child_concerns).and_return(all_concerns)
    end

    it "returns only enabled work types as valid child concerns" do
      result = presenter.valid_child_concerns.map(&:to_s)
      expect(result).to match_array(enabled_works)
    end

    context "when some work types are disabled" do
      let(:enabled_works) { ["GenericWork"] }

      it "excludes disabled work types from child concerns" do
        result = presenter.valid_child_concerns.map(&:to_s)
        expect(result).to eq(["GenericWork"])
        expect(result).not_to include("Image", "Etd")
      end
    end

    context "when all work types are disabled" do
      let(:enabled_works) { [] }

      it "returns empty array when no work types are enabled" do
        result = presenter.valid_child_concerns
        expect(result).to be_empty
      end
    end

    # Stubs flexible mode on top of a non-flexible boot, so it only runs with flexible off.
    context "when flexible metadata is enabled", flexible: false do
      let(:enabled_works) { ["GenericWork", "Image", "Etd"] }

      before do
        allow(Hyrax.config).to receive(:flexible?).and_return(true)
      end

      context "and M3 profile removes some curation concerns" do
        let(:profile_classes) { ["GenericWorkResource", "ImageResource"] }
        let(:profile) { { "classes" => profile_classes.index_with { |_| {} } } }

        before do
          allow(Hyrax::FlexibleSchema).to receive(:current_version).and_return(profile)
          # Simulate that Hyrax only considers GenericWork and Image as valid based on profile
          allow_any_instance_of(Hyrax::WorkShowPresenter).to receive(:valid_child_concerns).and_return([GenericWork, Image])
        end

        it "filters child concerns based on both enabled works and M3 profile" do
          result = presenter.valid_child_concerns.map(&:to_s)
          expect(result).to match_array(["GenericWork", "Image"])
          expect(result).not_to include("Etd")
        end
      end

      context "and M3 profile allows all work types" do
        let(:profile_classes) { ["GenericWorkResource", "ImageResource", "EtdResource"] }
        let(:profile) { { "classes" => profile_classes.index_with { |_| {} } } }

        before do
          allow(Hyrax::FlexibleSchema).to receive(:current_version).and_return(profile)
        end

        it "returns all enabled work types when profile includes them" do
          result = presenter.valid_child_concerns.map(&:to_s)
          expect(result).to match_array(enabled_works)
        end
      end
    end
  end

  describe '#authorized_file_set_ids / #authorized_child_work_ids', :clean_repo do
    subject(:presenter) { described_class.new(parent_doc, ability, nil) }

    let(:user) { FactoryBot.create(:user) }
    let(:ability) { ::Ability.new(user) }

    let(:file_set) do
      resource = Hyrax.persister.save(resource: Hyrax::FileSet.new(title: ['Bound portfolio.pdf']))
      Hyrax.index_adapter.save(resource:)
      resource
    end

    let(:child_work) do
      resource = Hyrax.persister.save(resource: GenericWorkResource.new(title: ['A Machine for Learning']))
      Hyrax.index_adapter.save(resource:)
      resource
    end

    def indexed_parent_doc(member_ids)
      resource = Hyrax.persister.save(
        resource: GenericWorkResource.new(title: ['Primary Space'], member_ids:)
      )
      Hyrax.index_adapter.save(resource:)
      ::SolrDocument.new(Hyrax::SolrService.query("{!field f=id}#{resource.id}", rows: 1).first)
    end

    let(:parent_doc) { indexed_parent_doc([file_set.id, child_work.id]) }

    it 'splits members into file set ids and child work ids' do
      allow(Flipflop).to receive(:hide_private_items?).and_return(false)

      file_sets = presenter.authorized_file_set_ids
      child_works = presenter.authorized_child_work_ids

      expect(file_sets.map(&:to_s)).to eq([file_set.id.to_s])
      expect(child_works.map(&:to_s)).to eq([child_work.id.to_s])
    end

    it 'skips a member id with no indexed document rather than raising' do
      allow(Flipflop).to receive(:hide_private_items?).and_return(false)

      ghost = Valkyrie::ID.new(SecureRandom.uuid)
      doc = indexed_parent_doc([child_work.id, ghost])
      presenter = described_class.new(doc, ability, nil)

      expect(presenter.authorized_child_work_ids.map(&:to_s)).to eq([child_work.id.to_s])
      expect(presenter.authorized_file_set_ids).to be_empty
    end

    it 'drops members the ability cannot read when hide_private_items is on' do
      allow(Flipflop).to receive(:hide_private_items?).and_return(true)

      expect(presenter.authorized_file_set_ids).to be_empty
      expect(presenter.authorized_child_work_ids).to be_empty
    end
  end
end
