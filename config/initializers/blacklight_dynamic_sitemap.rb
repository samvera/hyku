# frozen_string_literal: true

# OVERRIDE Hyrax v5.3.0 config/initializers/blacklight_dynamic_sitemap.rb: with HYKU_SITEMAP_HASHED_IDS on,
#   chunk on hashed_id_ssi, which Hyku's solrconfig fills for every id shape, not only when NOIDs are on.
Rails.application.config.after_initialize do
  hashed_ids = ActiveModel::Type::Boolean.new.cast(ENV.fetch('HYKU_SITEMAP_HASHED_IDS', 'false'))
  BlacklightDynamicSitemap::Engine.config.hashed_id_field = 'hashed_id_ssi' if hashed_ids
end
