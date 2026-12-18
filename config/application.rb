# frozen_string_literal: true
require_relative 'boot'

require 'rails/all'
require 'i18n/debug' if ENV['I18N_DEBUG']

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
groups = Rails.groups
Bundler.require(*groups)

module Hyku # rubocop:disable Metrics/ModuleLength
  # Providing a common method to ensure consistent UTF-8 encoding.  Also removing the tricksy Byte
  # Order Marker character which is an invisible 0 space character.
  #
  # @note In testing, we encountered errors with the file's character encoding
  #       (e.g. `Encoding::UndefinedConversionError`).  The following will force the encoding to
  #       UTF-8 and replace any invalid or undefined characters from the original encoding with a
  #       "?".
  #
  #       Given that we still have the original, and this is a derivative, the forced encoding
  #       should be acceptable.
  #
  # @param [String]
  # @return [String]
  #
  # @see https://sentry.io/organizations/scientist-inc/issues/3773392603/?project=6745020&query=is%3Aunresolved&referrer=issue-stream
  # @see https://github.com/samvera-labs/bulkrax/pull/689
  # @see https://github.com/samvera-labs/bulkrax/issues/688
  # @see https://github.com/notch8/adventist-dl/issues/179
  def self.utf_8_encode(string)
    string
      .encode(Encoding.find('UTF-8'), invalid: :replace, undef: :replace, replace: "?")
      .delete("\xEF\xBB\xBF")
  end

  def self.bulkrax_enabled?
    ActiveModel::Type::Boolean.new.cast(ENV.fetch('HYKU_BULKRAX_ENABLED', true))
  end

  def self.default_bulkrax_field_mappings=(value)
    err_msg = 'Hyku.default_bulkrax_field_mappings must respond to #with_indifferent_access'
    raise err_msg unless value.respond_to?(:with_indifferent_access)

    @default_bulkrax_field_mappings = value.with_indifferent_access
  end

  # This represents the default Bulkrax field mappings that new Accounts will be initialized with.
  # Bulkrax field mappings should not be configured within the Bulkrax initializer in Hyku.
  # @see lib/bulkrax/bulkrax_decorator.rb
  # @see https://github.com/samvera/bulkrax/wiki/Configuring-Bulkrax#field-mappings
  def self.default_bulkrax_field_mappings
    return @default_bulkrax_field_mappings if @default_bulkrax_field_mappings.present?

    default_bulkrax_fm = {}
    defaults = {
      'abstract' => { from: ['abstract'], split: true },
      'access_right' => { from: ['access_right'], split: '\|' },
      'accessibility_feature' => { from: ['accessibility_feature'], split: '\|' },
      'accessibility_hazard' => { from: ['accessibility_hazard'], split: '\|' },
      'accessibility_summary' => { from: ['accessibility_summary'] },
      'additional_information' => { from: ['additional_information'], split: '\|' },
      'admin_note' => { from: ['admin_note'] },
      'admin_set_id' => { from: ['admin_set_id'], generated: true },
      'advisor' => { from: ['advisor'], split: '\|' },
      'alt_text' => { from: ['alt_text'], split: '\|' },
      'alternate_version' => { from: ['alternate_version'], split: '\|' },
      'alternate_version_id' => { from: ['alternate_version_id'], split: '\|', generated: true },
      'alternative_title' => { from: ['alternative_title'], split: '\|' },
      'arkivo_checksum' => { from: ['arkivo_checksum'], split: '\|', generated: true },
      'audience' => { from: ['audience'], split: '\|' },
      'based_near' => { from: ['location'], split: '\|' },
      'bibliographic_citation' => { from: ['bibliographic_citation'], split: true },
      'bulkrax_identifier' => { from: ['source_identifier'], source_identifier: true, generated: true, search_field: 'bulkrax_identifier_tesim' },
      'contributor' => { from: ['contributor'], split: true },
      'create_date' => { from: ['create_date'], split: true },
      'children' => { from: ['children'], related_children_field_mapping: true, split: '\|' },
      'committee_member' => { from: ['committee_member'], split: '\|' },
      'course' => { from: ['course'] },
      'creator' => { from: ['creator'], split: true },
      'date' => { from: ['date'], split: '\|' },
      'date_created' => { from: ['date_created'], split: true },
      'date_modified' => { from: ['date_modified'], generated: true },
      'date_uploaded' => { from: ['date_uploaded'], generated: true },
      'degree_discipline' => { from: ['discipline'], split: '\|' },
      'degree_grantor' => { from: ['grantor'], split: '\|' },
      'degree_level' => { from: ['level'], split: '\|' },
      'degree_name' => { from: ['degree'], split: '\|' },
      'department' => { from: ['department'] },
      'depositor' => { from: ['depositor'], split: '\|', generated: true },
      'description' => { from: ['description'], split: true },
      'dimensions' => { from: ['dimensions'], split: '\|' },
      'discipline' => { from: ['discipline'], split: '\|' },
      'education_level' => { from: ['education_level'], split: '\|' },
      'embargo_id' => { from: ['embargo_id'], generated: true },
      'extent' => { from: ['extent'], split: true },
      'file' => { from: ['file'], split: /\s*[|]\s*/ },
      'format' => { from: ['format'], split: '\|' },
      'hide_from_catalog_search' => { from: ['hide_from_catalog_search'] },
      'identifier' => { from: ['identifier'], split: true },
      'import_url' => { from: ['import_url'], split: '\|', generated: true },
      'is_child' => { from: ['is_child'], generated: true },
      'keyword' => { from: ['keyword'], split: true },
      'label' => { from: ['label'], generated: true },
      'language' => { from: ['language'], split: true },
      'learning_resource_type' => { from: ['learning_resource_type'], split: '\|' },
      'lease_id' => { from: ['lease_id'], generated: true },
      'library_catalog_identifier' => { from: ['library_catalog_identifier'], split: '\|' },
      'license' => { from: ['license'], split: /\s*[|]\s*/ },
      'media_viewer' => { from: ['media_viewer'] },
      'modified_date' => { from: ['modified_date'], split: true },
      'newer_version' => { from: ['newer_version'], split: '\|' },
      'newer_version_id' => { from: ['newer_version_id'], split: '\|', generated: true },
      'oer_size' => { from: ['oer_size'], split: '\|' },
      'on_behalf_of' => { from: ['on_behalf_of'], generated: true },
      'owner' => { from: ['owner'], generated: true },
      'parents' => { from: ['parents'], related_parents_field_mapping: true, split: '\|' },
      'previous_version' => { from: ['previous_version'], split: '\|' },
      'previous_version_id' => { from: ['previous_version_id'], split: '\|', generated: true },
      'publisher' => { from: ['publisher'], split: true },
      'related_item' => { from: ['related_item'], split: '\|' },
      'related_item_id' => { from: ['related_item_id'], split: '\|', generated: true },
      'relative_path' => { from: ['relative_path'], split: '\|', generated: true },
      'related_url' => { from: ['related_url', 'relation'], split: /\s* [|]\s*/ },
      # Compound fields: each CSV column maps into an entry on its `object:`. Use
      # numbered columns (participant_name_1, participant_name_2, …) for multiple
      # entries. `name:` sets the key inside the entry when the column name can't
      # be reused as-is (e.g. two compounds both need a `title` or `type`).
      #   Redirects: alternate URLs for a work.
      'path' => { from: ['redirect_path'], object: 'redirects', nested_attributes: true },
      'is_display_url' => { from: ['redirect_is_display_url'], object: 'redirects', nested_attributes: true },
      #   Participants: people/organizations with a name, role, and title.
      'name' => { from: ['participant_name'], object: 'participants', nested_attributes: true },
      'role' => { from: ['participant_role'], object: 'participants', nested_attributes: true },
      'participant_title' => { from: ['participant_title'], object: 'participants', nested_attributes: true, name: 'title' },
      #   Identifiers: a value plus its type (e.g. a DOI).
      'value' => { from: ['identifier_value'], object: 'identifiers', nested_attributes: true },
      'identifier_type' => { from: ['identifier_type'], object: 'identifiers', nested_attributes: true, name: 'type' },
      #   Relationships: links to related works or URLs, with a type and title.
      'item' => { from: ['relationship_item'], object: 'relationships', nested_attributes: true },
      'relationship_type' => { from: ['relationship_type'], object: 'relationships', nested_attributes: true, name: 'type' },
      'relationship_title' => { from: ['relationship_title'], object: 'relationships', nested_attributes: true, name: 'title' },
      'remote_files' => { from: ['remote_files'], split: /\s*[|]\s*/ },
      'rendering_ids' => { from: ['rendering_ids'], split: '\|', generated: true },
      'resource_type' => { from: ['resource_type'], split: true },
      'rights_holder' => { from: ['rights_holder'], split: '\|' },
      'rights_notes' => { from: ['rights_notes'], split: true },
      'rights_statement' => { from: ['rights_statement', 'rights'], split: '\|' },
      'show_pdf_download_button' => { from: ['show_pdf_download_button'] },
      'show_pdf_viewer' => { from: ['show_pdf_viewer'] },
      'source' => { from: ['source'], split: true },
      'split_from_pdf_id' => { from: ['split_from_pdf_id'], generated: true },
      'state' => { from: ['state'], generated: true },
      'subject' => { from: ['subject'], split: true },
      'table_of_contents' => { from: ['table_of_contents'], split: '\|' },
      'title' => { from: ['title'], split: /\s*[|]\s*/ },
      'transcript_ids' => { from: ['transcript_ids'], split: '\|' },
      'video_embed' => { from: ['video_embed'] }
    }

    default_bulkrax_fm['Bulkrax::BagitParser'] = defaults.merge({
                                                                  # add or remove custom mappings for this parser here
                                                                })

    default_bulkrax_fm['Bulkrax::CsvParser'] = defaults.merge({
                                                                # add or remove custom mappings for this parser here
                                                              })

    default_bulkrax_fm['Bulkrax::OaiDcParser'] = defaults.merge({
                                                                  # add or remove custom mappings for this parser here
                                                                })

    default_bulkrax_fm['Bulkrax::OaiQualifiedDcParser'] = defaults.merge({
                                                                           # add or remove custom mappings for this parser here
                                                                         })

    default_bulkrax_fm['Bulkrax::XmlParser'] = defaults.merge({
                                                                # add or remove custom mappings for this parser here
                                                              })

    default_bulkrax_fm.with_indifferent_access
  end

  # rubocop:disable Metrics/ClassLength
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.2

    # Apartment loads db/schema.rb into each tenant's schema. With the search path spanning
    # public and shared_extensions, Rails 8.1 would dump "public."-qualified table names.
    config.active_record.dump_schemas = 'public'

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks middleware rubocop wings])
    config.add_autoload_paths_to_load_path = true

    ##
    # @!group Class Attributes
    #
    # @!attribute html_head_title
    #   The title to render for the application's HTML > HEAD > TITLE element.
    #   @return [String]
    class_attribute :html_head_title, default: "Hyku", instance_accessor: false

    # @!attribute user_devise_parameters
    #   @return [Object]
    #
    #   This is a value that you want to set in the before_initialize block.
    class_attribute :user_devise_parameters, instance_accessor: false, default: [
      :database_authenticatable,
      :invitable,
      :registerable,
      :recoverable,
      :rememberable,
      :trackable,
      :validatable,
      :omniauthable, { omniauth_providers: %i[saml openid_connect cas] }
    ]

    # @!endgroup Class Attributes

    ##
    #   @return [Array<String>] an array of strings in which we should be looking for theme view
    #           candidates.
    # @see Hyrax::WorksControllerBehavior
    # @see Hyrax::ContactFormController
    # @see Hyrax::PagesController
    # @see https://api.rubyonrails.org/classes/ActionView/ViewPaths.html#method-i-prepend_view_path
    #
    # @see .path_for
    # @see
    def self.theme_view_path_roots
      returning_value = [Rails.root.to_s]
      returning_value.unshift HykuKnapsack::Engine.root.to_s if defined?(HykuKnapsack)
      returning_value
    end

    ##
    # @api public
    #
    # @param relative_path [String] lookup the relative paths first in the Knapsack then in Hyku.
    #
    # @return [String] the path to the file, favoring those found in the knapsack but falling back
    #         to those in the Rails.root.
    # @see .theme_view_path_roots
    def self.path_for(relative_path)
      if defined?(HykuKnapsack)
        engine_path = HykuKnapsack::Engine.root.join(relative_path)
        return engine_path.to_s if engine_path.exist?
      end

      Rails.root.join(relative_path).to_s
    end

    ##
    # Because of Hyku using the Goddess adapter of Hyrax 5.x, we want to have a
    # canonical answer for what are the Work Types that we want to manage.
    #
    # We don't want to rely on `Hyrax.config.curation_concerns`, as these are
    # the ActiveFedora implementations.
    #
    # @return [Array<Class>]
    def self.work_types
      Hyrax.config.curation_concerns.map do |cc|
        if cc.to_s.end_with?("Resource")
          cc
        else
          # We may encounter a case where we don't have an old ActiveFedora
          # model that we're mapping to.  For example, let's say we add Game as
          # a curation concern.  And Game has only ever been written/modeled via
          # Valkyrie.  We don't want to also have a GameResource.
          "#{cc}Resource".safe_constantize || cc
        end
      end
    end

    # Settings in config/environments/* take precedence over those specified here.
    # Application configuration should go into files in config/initializers
    # -- all .rb files in that directory are automatically loaded.

    UNCOMPRESSIBLE_MEDIA_TYPES = %w[video/ audio/ application/pdf].freeze

    # Gzip all responses except for the ones in UNCOMPRESSIBLE_MEDIA_TYPES.  We probably could do this in an upstream proxy, but
    # configuring Nginx on Elastic Beanstalk is a pain.
    config.middleware.use Rack::Deflater, if: lambda { |_env, _status, headers, _body|
      content_type = headers['Content-Type'].to_s[/[^;]*/].to_s.strip.downcase
      UNCOMPRESSIBLE_MEDIA_TYPES.none? { |type| content_type.start_with?(type) }
    }

    # The locale is set by a query parameter, so if it's not found render 404
    config.action_dispatch.rescue_responses["I18n::InvalidLocale"] = :not_found

    config.to_prepare do
      # Load locales early so decorators can use them during initialization
      I18n.load_path += Dir[Rails.root.join('config', 'locales', '**', '*.yml')]

      # Allows us to use decorator files
      Dir.glob(File.join(File.dirname(__FILE__), "../app/**/*_decorator*.rb")).sort.each do |c|
        Rails.configuration.cache_classes ? require(c) : load(c)
      end

      Dir.glob(File.join(File.dirname(__FILE__), "../lib/**/*_decorator*.rb")).sort.each do |c|
        next if Hyrax.config.disable_wings && c.include?('/wings/')
        Rails.configuration.cache_classes ? require(c) : load(c)
      end

      # OAI additions
      Dir.glob(File.join(File.dirname(__FILE__), "../lib/oai/**/*.rb")).sort.each do |c|
        Rails.configuration.cache_classes ? require(c) : load(c)
      end

      if Hyku.bulkrax_enabled?
        # set bulkrax default work type to first curation_concern if it isn't already set
        Bulkrax.default_work_type = Hyku::Application.work_types.first.to_s if Bulkrax.default_work_type.blank?
        Bulkrax.collection_model_class = Hyrax.config.collection_class
        Bulkrax.file_model_class = Hyrax.config.file_set_class
      end

      # By default plain text files are not processed for text extraction.  In adding
      # Adventist::TextFileTextExtractionService to the beginning of the services array we are
      # enabling text extraction from plain text files.
      Hyrax::DerivativeService.services = [
        IiifPrint::PluggableDerivativeService
      ]

      # When you are ready to use the derivative rodeo instead of the pluggable uncomment the
      # following and comment out the preceding Hyrax::DerivativeService.service
      #
      # Hyrax::DerivativeService.services = [
      #   Adventist::TextFileTextExtractionService,
      #   IiifPrint::DerivativeRodeoService,
      #   Hyrax::FileSetDerivativesService]

      DerivativeRodeo::Generators::HocrGenerator.additional_tessearct_options = nil
      begin
        TenantMaintenanceJob.perform_later unless ActiveJob::Base.find_job(klass: TenantMaintenanceJob)
      rescue
        Rails.logger.error('No background job queue connection, skipping add of TenantMaintenanceJob')
      end
    end

    # When running tests we don't want to auto-specify factories
    config.factory_bot.definition_file_paths = [] if config.respond_to?(:factory_bot)

    # resolve reloading issue in dev mode
    config.paths.add 'app/helpers', eager_load: true

    config.before_initialize do
      require Rails.root.join('app', 'models', 'concerns', 'account_switch')
      Object.include(AccountSwitch)
    end

    # copies tinymce assets directly into public/assets
    config.tinymce.install = :copy
    ##
    # Psych Allow YAML Classes
    #
    # The following configuration addresses errors of the following form:
    #
    # ```
    # Psych::DisallowedClass: Tried to load unspecified class: ActiveSupport::HashWithIndifferentAccess
    # ```
    #
    # Psych::DisallowedClass: Tried to load unspecified class: <Your Class Name Here>
    config.after_initialize do
      yaml_column_permitted_classes = [
        Symbol,
        Hash,
        Array,
        ActiveSupport::HashWithIndifferentAccess,
        ActiveModel::Attribute.const_get(:FromDatabase),
        User,
        Time
      ]
      # Seems at some point `ActiveRecord::Base.yaml_column_permitted_classes` loses all the values we set above
      # so we need to set it again here.
      ActiveRecord.yaml_column_permitted_classes = yaml_column_permitted_classes

      # Because we're loading local translations early in the to_prepare block for our decorators,
      # the I18n.load_path is out of order.  This line ensures that we load local translations last.
      #
      # Removed before being appended: these paths are already listed by now, so any
      # operation that only adds missing ones leaves them where they are, ahead of
      # the engines'. Without eager loading the engines append after this runs, so
      # development is where the ordering shows.
      app_locales = Dir[Rails.root.join('config', 'locales', '**', '*.yml')].sort
      I18n.load_path -= app_locales
      I18n.load_path += app_locales

      ##
      # The first "#valid?" service is the one that we'll use for generating derivatives.
      Hyrax::DerivativeService.services = [
        IiifPrint::TenantConfig::DerivativeService,
        Hyrax::FileSetDerivativesService
      ]

      ##
      # This needs to be in the after initialize so that the IiifPrint gem can do it's decoration.
      #
      # @see https://github.com/notch8/iiif_print/blob/9e7837ce4bd08bf8fff9126455d0e0e2602f6018/lib/iiif_print/engine.rb#L54 Where we do the override.
      Hyrax::Actors::FileSetActor.prepend(IiifPrint::TenantConfig::FileSetActorDecorator)
      Hyrax::WorkShowPresenter.prepend(IiifPrint::TenantConfig::WorkShowPresenterDecorator)
    end
  end
  # rubocop:enable Metrics/ClassLength
end
# rubocop:enable Metrics/ModuleLength
