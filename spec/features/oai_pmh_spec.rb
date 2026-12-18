# frozen_string_literal: true

RSpec.describe "OAI PMH Support", type: :feature do
  let(:user) { create(:user) }
  let(:work) { create(:work, user:) }
  let(:identifier) { work.id }

  before do
    # We use Site.instance.account.cname to build the download links.
    # In the test ENV, Site.instance.account is nil.
    account = Account.create(name: 'test', cname: 'test.example.com')
    account.sites << Site.instance
    account.save

    login_as(user, scope: :user)
    work
  end

  context 'oai interface with works present' do
    it 'lists metadata prefixes' do
      visit oai_catalog_path(verb: 'ListMetadataFormats')
      expect(page).to have_content('oai_dc')
      expect(page).to have_content('oai_hyku')
    end

    %w[oai_dc oai_hyku].each do |metadata_prefix|
      context "with the #{metadata_prefix} prefix" do
        it 'retrieves a list of records' do
          visit oai_catalog_path(verb: 'ListRecords', metadataPrefix: metadata_prefix)
          expect(page).to have_content("#{Site.account.oai_prefix}:#{identifier}")
          expect(page).to have_content(work.title.first)
        end

        it 'retrieves a single record' do
          visit oai_catalog_path(verb: 'GetRecord', metadataPrefix: metadata_prefix, identifier:)
          expect(page).to have_content("#{Site.account.oai_prefix}:#{identifier}")
          expect(page).to have_content(work.title.first)
        end

        it 'retrieves a list of identifiers' do
          visit oai_catalog_path(verb: 'ListIdentifiers', metadataPrefix: metadata_prefix)
          expect(page).to have_content("#{Site.account.oai_prefix}:#{identifier}")
          expect(page).not_to have_content(work.title.first)
        end
      end
    end
  end

  context 'with the mods prefix' do
    let!(:test_strategy) { Flipflop::FeatureSet.current.test! }
    let(:mods_namespace) { 'http://www.loc.gov/mods/v3' }

    after { test_strategy.switch!(:oai_mods, false) }

    context 'when the oai_mods feature is on' do
      before { test_strategy.switch!(:oai_mods, true) }

      it 'lists the format' do
        visit oai_catalog_path(verb: 'ListMetadataFormats')
        expect(page.body).to include(mods_namespace)
      end

      it 'retrieves a single record as MODS' do
        visit oai_catalog_path(verb: 'GetRecord', metadataPrefix: 'mods', identifier:)
        record = Nokogiri::XML(page.body).at_xpath('//m:mods', 'm' => mods_namespace)
        expect(record.at_xpath('m:titleInfo/m:title', 'm' => mods_namespace).text).to eq work.title.first
      end

      it 'retrieves a list of records as MODS' do
        visit oai_catalog_path(verb: 'ListRecords', metadataPrefix: 'mods')
        expect(page.body).to include("#{Site.account.oai_prefix}:#{identifier}", mods_namespace)
      end

      context 'when a flexible metadata profile maps nothing to MODS' do
        around do |example|
          profile = YAML.load_file(Rails.root.join('spec', 'fixtures', 'files', 'm3_profile.yaml'))
          profile['properties'].each_value { |property| property['mappings']&.delete('mods_oai_pmh') }
          original_value = Hyrax.config.flexible
          Hyrax.config.flexible = true
          schema = Hyrax::FlexibleSchema.create(profile:)
          example.run
          schema.destroy
          Hyrax.config.flexible = original_value
        end

        it 'does not offer the format' do
          visit oai_catalog_path(verb: 'ListMetadataFormats')
          expect(page.body).not_to include(mods_namespace)
        end
      end
    end

    context 'when the oai_mods feature is off' do
      it 'does not list the format' do
        visit oai_catalog_path(verb: 'ListMetadataFormats')
        expect(page.body).not_to include(mods_namespace)
      end

      it 'refuses to disseminate records in it' do
        visit oai_catalog_path(verb: 'GetRecord', metadataPrefix: 'mods', identifier:)
        expect(page.body).to include('cannotDisseminateFormat')
      end
    end
  end

  context 'with a public collection that holds no records' do
    let!(:test_strategy) { Flipflop::FeatureSet.current.test! }
    let!(:empty_collection) { FactoryBot.valkyrie_create(:hyrax_collection, :public, title: ['Empty collection']) }
    let(:set_spec) { "collection:#{empty_collection.id}" }

    after { test_strategy.switch!(:oai_include_empty_sets, false) }

    context 'when the oai_include_empty_sets feature is off' do
      it 'leaves it out of the list of sets' do
        visit oai_catalog_path(verb: 'ListSets')
        expect(page.body).not_to include(set_spec)
      end
    end

    context 'when the oai_include_empty_sets feature is on' do
      before { test_strategy.switch!(:oai_include_empty_sets, true) }

      it 'lists it as a set named by its title' do
        visit oai_catalog_path(verb: 'ListSets')
        expect(page.body).to include("<setSpec>#{set_spec}</setSpec>", '<setName>Empty collection</setName>')
      end

      %w[ListRecords ListIdentifiers].each do |verb|
        it "answers #{verb} for the set with noRecordsMatch" do
          visit oai_catalog_path(verb:, metadataPrefix: 'oai_dc', set: set_spec)
          expect(page.body).to include('code="noRecordsMatch"')
        end
      end
    end
  end

  # `uri` is immutable once saved and `label` is not, so the id is the stable
  # half of a term for a harvester to key on.
  context 'for a work with a controlled vocabulary value' do
    let(:admin_set) { FactoryBot.valkyrie_create(:hyku_admin_set, with_permission_template: true) }
    let(:valkyrie_work) do
      FactoryBot.valkyrie_create(:generic_work_resource,
                                 depositor: user.user_key,
                                 visibility_setting: 'open',
                                 admin_set_id: admin_set.id,
                                 license: ['http://creativecommons.org/licenses/by/3.0/us/'])
    end

    it 'indexes the label, so its absence from the feed means the id won' do
      indexed = Hyrax::SolrService.query("id:#{valkyrie_work.id}", fl: 'license_label_tesim').first

      expect(indexed['license_label_tesim']).to eq ['Attribution 3.0 United States']
    end

    %w[oai_dc oai_hyku].each do |metadata_prefix|
      it "emits the stored id rather than the term label with the #{metadata_prefix} prefix" do
        visit oai_catalog_path(verb: 'GetRecord', metadataPrefix: metadata_prefix,
                               identifier: valkyrie_work.id)

        expect(page).to have_content('http://creativecommons.org/licenses/by/3.0/us/')
        expect(page).to have_no_content('Attribution 3.0 United States')
      end
    end
  end

  context 'when using the oai_hyku prefix' do
    let(:metadata_prefix) { 'oai_hyku' }

    it 'includes non-DC fields' do
      work.keyword = ['asdf']
      work.abstract = ['fdsa']
      work.save

      visit oai_catalog_path(verb: 'ListRecords', metadataPrefix: metadata_prefix)

      expect(page).to have_content("#{Site.account.oai_prefix}:#{identifier}")
      expect(page).to have_content(work.title.first)
      expect(page).to have_content('asdf')
      expect(page).to have_content('fdsa')
    end

    describe '#add_public_file_urls' do
      let(:record) { { member_ids_ssim: ['my-file-set-id-1', 'my-file-set-id-2'] } }
      let(:xml) { Builder::XmlMarkup.new }

      # We use Site.instance.account.cname to build the download links.
      # In the test ENV, Site.instance.account is nil.
      before do
        account = Account.create(name: 'test', cname: 'test.example.com')
        account.sites << Site.instance
        account.save
      end

      context 'when the work has public file sets' do
        before do
          # Mock two public file set ids returned by Solr
          allow(Hyrax::SolrService)
            .to receive(:query)
            .and_return([{ 'id' => 'my-file-set-id-1' }, { 'id' => 'my-file-set-id-2' }])
        end

        it 'adds download links' do
          expect(xml.to_s).not_to include('my-file-set-id-1', 'my-file-set-id-2')

          Oai::Provider::MetadataFormat::HykuDublinCore
            .send(:new)
            .add_public_file_urls(xml, record)

          expect(xml.to_s).to include('<file_url>https://test.example.com/downloads/my-file-set-id-1</file_url>')
          expect(xml.to_s).to include('<file_url>https://test.example.com/downloads/my-file-set-id-2</file_url>')
        end
      end

      context 'when the work has non-public file sets' do
        before do
          # Mock zero public file set ids returned by Solr
          allow(Hyrax::SolrService)
            .to receive(:query)
            .and_return([])
        end

        it 'does not add download links' do
          expect(xml.to_s).not_to include('my-file-set-id-1', 'my-file-set-id-2')

          Oai::Provider::MetadataFormat::HykuDublinCore
            .send(:new)
            .add_public_file_urls(xml, record)

          expect(xml.to_s).not_to include('<file_url>https://test.example.com/downloads/my-file-set-id-1</file_url>')
          expect(xml.to_s).not_to include('<file_url>https://test.example.com/downloads/my-file-set-id-2</file_url>')
        end
      end

      context 'when the work has public and non-public file sets' do
        before do
          # Mock one public file set ids returned by Solr
          allow(Hyrax::SolrService)
            .to receive(:query)
            .and_return([{ 'id' => 'my-file-set-id-1' }])
        end

        it 'adds public download links' do
          expect(xml.to_s).not_to include('my-file-set-id-1', 'my-file-set-id-2')

          Oai::Provider::MetadataFormat::HykuDublinCore
            .send(:new)
            .add_public_file_urls(xml, record)

          expect(xml.to_s).to include('<file_url>https://test.example.com/downloads/my-file-set-id-1</file_url>')
          expect(xml.to_s).not_to include('<file_url>https://test.example.com/downloads/my-file-set-id-2</file_url>')
        end
      end
    end
  end
end
