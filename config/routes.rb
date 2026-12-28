# frozen_string_literal: true

# OVERRIDE Hyrax 2.9.0 to add featured collection routes

require 'sidekiq/web' if ENV.fetch('HYRAX_ACTIVE_JOB_QUEUE', 'sidekiq') == 'sidekiq'

Rails.application.routes.draw do # rubocop:disable Metrics/BlockLength
  resources :identity_providers
  concern :range_searchable, BlacklightRangeLimit::Routes::RangeSearchable.new
  concern :iiif_search, BlacklightIiifSearch::Routes.new
  concern :oai_provider, BlacklightOaiProvider::Routes.new
  mount WillowSword::Engine => '/sword'

  mount IiifPrint::Engine, at: '/'
  mount Riiif::Engine => 'images', as: :riiif if Hyrax.config.iiif_image_server?
  get '/check-iiif', to: 'hyku/iiif_access#show', as: :check_iiif

  authenticate :user, ->(u) { Ability.new(u).can?(:manage, :jobs_dashboard) } do
    queue = ENV.fetch('HYRAX_ACTIVE_JOB_QUEUE', 'sidekiq')
    case queue
    when 'sidekiq'
      mount Sidekiq::Web => '/jobs'
    when 'good_job'
      mount GoodJob::Engine => '/jobs'
    end
  end

  if ActiveModel::Type::Boolean.new.cast(ENV.fetch('HYKU_MULTITENANT', false))
    constraints host: Account.admin_host do
      get '/account/sign_up' => 'account_sign_up#new', as: 'new_sign_up'
      post '/account/sign_up' => 'account_sign_up#create'
      get '/', to: 'splash#index', as: 'splash'

      # pending https://github.com/projecthydra-labs/hyrax/issues/376
      get '/dashboard', to: redirect('/')

      namespace :proprietor do
        resources :accounts
        resources :users do
          member do
            post :become
          end
        end
      end
    end
  end

  get 'status', to: 'status#index'

  # routes for the  api
  namespace :api, defaults: { format: :json } do
    resource :sushi do
      collection do
        get 'r51/status', to: 'sushi#server_status'
        get 'r51/reports', to: 'sushi#report_list'
        get 'r51/reports/pr', to: 'sushi#platform_report'
        get 'r51/reports/pr_p1', to: 'sushi#platform_usage'
        get 'r51/reports/ir', to: 'sushi#item_report'
      end
    end
  end

  mount BrowseEverything::Engine => '/browse'

  resource :site, only: [:update] do
    resource :labels, only: %i[edit update]
    resources :roles, only: %i[index update]
  end

  root 'hyrax/homepage#index'

  devise_for :users, skip: [:omniauth_callbacks], controllers: { invitations: 'hyku/invitations',
                                                                 registrations: 'hyku/registrations',
                                                                 omniauth_callbacks: 'users/omniauth_callbacks' }
  as :user do
    resources :single_signon, only: [:index]

    Devise.omniauth_providers.each do |provider|
      path_prefix = '/users/auth'
      match "#{path_prefix}/#{provider}/:id",
        to: "users/omniauth_callbacks#passthru",
        as: "user_#{provider}_omniauth_authorize",
        via: OmniAuth.config.allowed_request_methods

      get "#{path_prefix}/#{provider}/:id/metadata", to: "users/omniauth_callbacks#passthru", as: "user_#{provider}_omniauth_metadata"

      match "#{path_prefix}/#{provider}/:id/callback",
        to: "users/omniauth_callbacks##{provider}",
        as: "user_#{provider}_omniauth_callback",
        via: [:get, :post]
    end
  end

  mount Qa::Engine => '/authorities'

  mount Blacklight::Engine => '/'
  mount BlacklightAdvancedSearch::Engine => '/'
  mount Hyrax::Engine, at: '/'
  mount Bulkrax::Engine, at: '/' if Hyku.bulkrax_enabled?
  mount BlacklightDynamicSitemap::Engine => '/'
  concern :searchable, Blacklight::Routes::Searchable.new
  concern :exportable, Blacklight::Routes::Exportable.new

  curation_concerns_basic_routes

  resource :catalog, only: [], as: 'catalog', path: '/catalog', controller: 'catalog' do
    concerns :oai_provider

    concerns :searchable
    concerns :range_searchable
  end

  resources :solr_documents, only: [:show], path: '/catalog', controller: 'catalog' do
    concerns :exportable
    concerns :iiif_search
  end

  resources :bookmarks do
    concerns :exportable

    collection do
      delete 'clear'
    end
  end

  namespace :admin do
    resource :account, only: %i[edit update]
    resource :work_types, only: %i[edit update]
    resources :users, only: [:index, :destroy] do
      post 'activate', on: :member
      delete 'remove_role/:role_id', on: :member, to: 'users#remove_role', as: :remove_role
    end
    resources :groups do
      member do
        get :remove
      end

      resources :users, only: %i[index create destroy], param: :user_id, controller: 'group_users'
      resources :roles, only: %i[index create destroy], param: :role_id, controller: 'group_roles'
    end
    post "roles_service/:job_name_key", to: "roles_service#update_roles", as: :update_roles
    get "roles_service", to: "roles_service#index", as: :roles_service_jobs
  end

  # Add save_tenant_colors route for appearance
  post 'admin/appearance/save_tenant_colors',
       to: 'hyrax/admin/appearances#save_tenant_colors',
       as: :save_tenant_colors_admin_appearance

  # OVERRIDE here to add featured collection routes
  scope module: 'hyrax' do
    # Generic collection routes
    resources :collections, only: [] do
      member do
        resource :featured_collection, only: %i[create destroy]
      end
    end
    resources :featured_collection_lists, path: 'featured_collections', only: :create
  end

  # Controlled vocabularies, viewable only from the dashboard
  scope :dashboard, module: 'hyrax/dashboard' do
    resources :controlled_vocabularies, only: [:index, :new, :create, :edit] do
      resources :terms, only: [:new, :create], controller: 'controlled_vocabulary_terms' do
        # On the collection: reordering is one write covering every term, not an
        # edit of any one of them.
        patch :order, on: :collection, action: :update_order
        # Retiring a term is the only edit offered, so it has its own path rather
        # than a general update the form would have to guard.
        patch :status, on: :member, action: :update_status
      end
      resource :import, only: [:new, :create], controller: 'controlled_vocabulary_imports' do
        post :confirm
      end
    end
    # Declared separately so a remote source key keeps its slash: profiles cite
    # `loc/subjects`, and the default segment stops at one. Anchored to a single
    # slash, and placed after the collection routes so `new` is not read as a key.
    #
    # The glob would otherwise swallow the download formats, so `.csv` and `.yml` are
    # excluded from the key and declared as the format instead.
    get 'controlled_vocabularies/*id',
        to: 'controlled_vocabularies#show',
        as: :controlled_vocabulary,
        constraints: { id: %r{[^/.]+(?:/[^/.]+)?} },
        format: /csv|yml|yaml|html/
    # Unnamed, and outside `resources`, so the glob above keeps the
    # `controlled_vocabulary` route name a slashed source key needs.
    match 'controlled_vocabularies/:id',
          to: 'controlled_vocabularies#update',
          via: %i[patch put],
          format: false,
          as: nil
  end

  # Guided deposit wizard
  scope :dashboard, module: 'hyrax' do
    get 'deposit_wizard', to: 'deposit_wizard#start', as: :deposit_wizard
    # Must precede the :step wildcard so it isn't captured as a step.
    get 'deposit_wizard/parent_options', to: 'deposit_wizard#parent_options', as: :deposit_wizard_parent_options
    # Must precede the :step wildcard so it isn't captured as a step.
    post 'deposit_wizard/extras', to: 'deposit_wizard#save_extras', as: :deposit_wizard_extras
    # Must precede the :step wildcard so it isn't captured as a step.
    delete 'deposit_wizard/discard', to: 'deposit_wizard#discard', as: :deposit_wizard_discard
    get 'deposit_wizard/:step', to: 'deposit_wizard#show', as: :deposit_wizard_step
    patch 'deposit_wizard/:step', to: 'deposit_wizard#update', as: :deposit_wizard_advance
    post 'deposit_wizard/commit', to: 'deposit_wizard#commit', as: :deposit_wizard_commit
  end

  get 'all_collections' => 'hyrax/homepage#all_collections', as: :all_collections

  # Upload a collection thumbnail
  post "/dashboard/collections/:id/delete_uploaded_thumbnail",
       to: "hyrax/dashboard/collections#delete_uploaded_thumbnail",
       as: :delete_uploaded_thumbnail

  if ENV.fetch('HYRAX_FLEXIBLE', false)
    # Metadata profiles routes
    resources :metadata_profiles, except: [:update, :show, :destroy] do
      collection { post :import }
      get 'export'
    end
  end

  # Knapsack engine is mounted last (right before the catch-all) so any
  # routes contributed by the consuming app's knapsack cannot accidentally
  # shadow the alias_path resolver below. New knapsack routes that need to
  # take precedence over the catch-all should still be safe because they
  # are matched in declaration order within the engine and the engine
  # itself is matched before *alias_path.
  mount HykuKnapsack::Engine, at: '/'

  # Catch-all redirect resolver — must be last. See documentation/redirects.md
  # in Hyrax for the architecture. Gated by Hyrax.config.redirects_active? at
  # request time so the route is transparent when the redirects feature is off.
  get '*alias_path', to: 'hyrax/redirects#show',
                     constraints: ->(_req) { Hyrax.config.redirects_active? },
                     format: false
end
