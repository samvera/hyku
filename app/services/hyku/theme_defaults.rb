# frozen_string_literal: true

module Hyku
  # Reads config/theme_defaults.yml, with a knapsack's copy merged over Hyku's.
  module ThemeDefaults
    FILE = 'config/theme_defaults.yml'

    class << self
      def global_fonts
        hyku_section('global', 'fonts').merge(knapsack_section('global', 'fonts'))
      end

      def global_colors
        hyku_section('global', 'colors').merge(knapsack_section('global', 'colors'))
      end

      def hyku_global_fonts
        hyku_section('global', 'fonts')
      end

      # A default the app changed (in its knapsack YAML or a decorator) wins over a Hyku theme's,
      # so a theme added to Hyku never overrides an app's chosen font or color.
      #
      # @param theme [String, nil] the tenant's home theme
      # @param app_defaults [Hash<String, String>] the global defaults in effect for the app
      # @return [Hash<String, String>] the default for each setting in app_defaults
      def for_theme(theme, app_defaults)
        hyku_globals = flatten(hyku['global'])
        hyku_theme = flatten(hyku.dig('themes', theme))
        knapsack_theme = flatten(knapsack.dig('themes', theme))

        app_defaults.to_h do |name, app_value|
          app_changed = app_value != hyku_globals[name]
          [name, knapsack_theme[name] || (app_changed ? app_value : hyku_theme[name]) || app_value]
        end
      end

      # @param theme [String, nil] the tenant's home theme
      # @return [Array<String>] the opt-in settings the theme shows on the appearance form
      def uses_for(theme)
        uses = theme_section(knapsack, theme)['uses'] || theme_section(hyku, theme)['uses']
        Array(uses).map(&:to_s)
      end

      # @param theme [String, nil] the tenant's home theme
      # @return [Boolean] whether the theme's pages are dark
      def dark_page?(theme)
        theme_section(hyku, theme).merge(theme_section(knapsack, theme))['dark_page'] == true
      end

      def hyku
        @hyku ||= read(Rails.root.join(FILE))
      end

      def knapsack
        @knapsack ||= defined?(HykuKnapsack) ? read(HykuKnapsack::Engine.root.join(FILE)) : {}
      end

      private

      def hyku_section(*keys)
        settings(hyku.dig(*keys))
      end

      def knapsack_section(*keys)
        settings(knapsack.dig(*keys))
      end

      def theme_section(file, theme)
        section = file.dig('themes', theme)
        section.is_a?(Hash) ? section : {}
      end

      def flatten(section)
        return {} if section.blank?
        settings(section['fonts']).merge(settings(section['colors']))
      end

      # An unquoted `#ffffff` in YAML is a comment, so the value loads as nil.
      def settings(values)
        (values || {}).compact.transform_values(&:to_s)
      end

      def read(path)
        File.exist?(path) ? YAML.safe_load_file(path) || {} : {}
      end
    end
  end
end
