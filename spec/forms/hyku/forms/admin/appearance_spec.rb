# frozen_string_literal: true

require 'spec_helper'

RSpec.describe Hyku::Forms::Admin::Appearance do
  let(:instance) { described_class.new }

  def count_queries(&block)
    count = 0
    counter = ->(*, **) { count += 1 }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
    count
  end

  describe 'database query efficiency' do
    it 'loads all content blocks in a single query regardless of how many attributes are accessed' do
      Site.instance
      query_count = count_queries do
        instance.link_color
        instance.navbar_background_color
        instance.primary_button_background_color
        instance.body_font
        instance.custom_css_block
      end
      # 1 query to load all ContentBlocks in a single IN clause.
      # Rails may also fire a pg_attribute schema introspection query on first use;
      # we allow for that here rather than fighting the schema cache warmup.
      expect(query_count).to be <= 2
    end
  end
  describe '.default_fonts' do
    subject { described_class.default_fonts }

    it { is_expected.to be_a(Hash) }

    it "has the 'body_font' and 'headline_font' keys" do
      expect(subject.keys).to match_array(['body_font', 'headline_font'])
    end

    it 'keeps the stored font declarations that apps compare saved fonts against' do
      expect(subject).to eq(
        'body_font' => 'Helvetica Neue, Helvetica, Arial, sans-serif;',
        'headline_font' => 'Helvetica Neue, Helvetica, Arial, sans-serif;'
      )
    end
  end

  describe 'on the global tenant' do
    before { allow(Site).to receive(:instance).and_return(NilSite.instance) }

    it 'uses the global defaults' do
      expect(instance.headline_font).to eq(described_class.default_fonts['headline_font'])
    end
  end

  describe 'on a tenant that has never chosen a home theme' do
    before { allow(Site).to receive(:instance).and_return(instance_double(Site, home_theme: nil)) }

    it 'uses the default_home theme defaults, as the page renders' do
      allow(Hyku::ThemeDefaults).to receive(:for_theme) do |theme, defaults|
        theme == 'default_home' ? defaults.merge('headline_font' => 'Georgia') : defaults
      end

      expect(instance.headline_font).to eq('Georgia')
    end
  end

  describe 'a setting without a theme default' do
    it 'keeps the global default saved without its semicolon, as Restore Default saves it' do
      saved = described_class.default_fonts['headline_font'].delete_suffix(';')
      ContentBlock.update_block(name: 'headline_font', value: saved)

      expect(instance.headline_font).to eq(saved)
    end
  end

  describe 'a setting with a theme default' do
    let(:global_font) { described_class.default_fonts['headline_font'] }
    let(:home_theme) { 'archive' }

    before do
      allow(Site).to receive(:instance).and_return(instance_double(Site, home_theme:, update!: true))
      allow(Hyku::ThemeDefaults).to receive(:for_theme) do |theme, defaults|
        theme == 'archive' ? defaults.merge('headline_font' => 'Georgia') : defaults
      end
    end

    it 'uses the theme default when unset' do
      expect(instance.headline_font).to eq('Georgia')
    end

    it 'uses the theme default when the saved value equals the global default' do
      ContentBlock.update_block(name: 'headline_font', value: global_font)

      expect(instance.headline_font).to eq('Georgia')
    end

    it 'uses the theme default when the saved value is the global default without its semicolon' do
      ContentBlock.update_block(name: 'headline_font', value: global_font.delete_suffix(';'))

      expect(instance.headline_font).to eq('Georgia')
    end

    it 'uses the theme default when the saved color is the global default in capitals' do
      allow(Hyku::ThemeDefaults).to receive(:for_theme) { |_theme, defaults| defaults.merge('link_color' => '#111111') }
      ContentBlock.update_block(name: 'link_color', value: described_class.default_colors['link_color'].upcase)

      expect(instance.link_color).to eq('#111111')
    end

    it 'uses a saved value that differs from the global default' do
      ContentBlock.update_block(name: 'headline_font', value: 'Lato:400')

      expect(instance.headline_font).to eq('Lato:400')
    end

    it 'offers the theme default to the Restore Default buttons' do
      expect(instance.theme_default_values['headline_font']).to eq('Georgia')
    end

    context 'when the fonts were saved under this theme' do
      before { described_class.new(body_font: global_font, headline_font: global_font).update! }

      it 'keeps a saved global default as a deliberate choice' do
        expect(described_class.new.headline_font).to eq(global_font)
      end

      it 'records the theme for fonts only' do
        expect(ContentBlock.find_by(name: 'fonts_saved_with_theme').value).to eq('archive')
        expect(ContentBlock.find_by(name: 'colors_saved_with_theme')).to be_nil
      end
    end

    context 'when the fonts were saved under another theme' do
      before do
        ContentBlock.update_block(name: 'headline_font', value: global_font)
        ContentBlock.update_block(name: 'fonts_saved_with_theme', value: 'gallery')
      end

      it 'uses the theme default' do
        expect(instance.headline_font).to eq('Georgia')
      end

      it 'keeps using the theme default after a save that leaves the headline font out' do
        described_class.new(body_font: 'Lato:400').update!

        expect(described_class.new.headline_font).to eq('Georgia')
      end
    end

    context 'when the fonts are saved under a theme without font defaults' do
      let(:home_theme) { 'default_home' }

      it 'clears the recorded theme' do
        ContentBlock.update_block(name: 'fonts_saved_with_theme', value: 'archive')
        described_class.new(body_font: global_font, headline_font: global_font).update!

        expect(ContentBlock.find_by(name: 'fonts_saved_with_theme').value).to eq('')
      end
    end
  end

  describe 'fonts' do
    let(:builtin) { described_class.default_fonts['headline_font'] }

    def with_headline_font(value)
      ContentBlock.update_block(name: 'headline_font', value:)
      described_class.new
    end

    it 'renders a system font as its CSS stack' do
      expect(with_headline_font('Georgia').font_headline_family).to eq('Georgia, Times New Roman, serif')
    end

    it 'imports a Google font only' do
      expect(with_headline_font('Lato:400')).to be_import_headline_font
      expect(with_headline_font('Georgia')).not_to be_import_headline_font
      expect(with_headline_font(builtin)).not_to be_import_headline_font
    end

    it "treats only Hyku's built-in default as the built-in font" do
      expect(with_headline_font(builtin)).to be_builtin_headline_font
      expect(with_headline_font(builtin.delete_suffix(';'))).to be_builtin_headline_font
      expect(with_headline_font('Helvetica')).not_to be_builtin_headline_font
      expect(with_headline_font('Montserrat:400')).not_to be_builtin_headline_font
    end

    it 'imports a Google font whose weights are listed with a comma' do
      font = with_headline_font('PT+Sans+Narrow:regular,bold')

      expect(font).to be_import_headline_font
      expect(font.font_headline_family).to eq('PT Sans Narrow')
    end

    it "keeps an app's changed default font as the app's choice" do
      allow(described_class).to receive(:default_fonts).and_return(described_class.default_fonts.merge('headline_font' => 'Montserrat:400'))

      expect(described_class.new).not_to be_builtin_headline_font
    end
  end

  describe '#form_colors' do
    let(:opt_in) { described_class::OPT_IN_COLORS }

    before do
      allow(Site).to receive(:instance).and_return(instance_double(Site, home_theme: 'gallery', update!: true))
    end

    it 'leaves out the opt-in colors on a theme that does not list them' do
      expect(instance.form_colors).to eq(described_class.default_colors.keys - opt_in)
    end

    it 'shows the opt-in colors a theme lists under uses' do
      allow(Hyku::ThemeDefaults).to receive(:uses_for).with('gallery').and_return(['heading_text_color'])

      expect(instance.form_colors).to include('heading_text_color')
      expect(instance.form_colors).not_to include('body_text_color')
    end

    it 'records the theme when every color shown on the form is saved' do
      allow(Hyku::ThemeDefaults).to receive(:for_theme) { |_theme, defaults| defaults.merge('link_color' => '#111111') }
      described_class.new(instance.form_colors.index_with { '#123456' }.with_indifferent_access).update!

      expect(ContentBlock.find_by(name: 'colors_saved_with_theme').value).to eq('gallery')
    end
  end

  describe '#contrast_background_for' do
    let(:home_theme) { 'default_home' }

    before { allow(Site).to receive(:instance).and_return(instance_double(Site, home_theme:)) }

    it 'names the background setting for text with a background of its own' do
      expect(instance.contrast_background_for('primary_button_text_color')).to eq('primary_button_background_color')
      expect(instance.contrast_background_for('footer_link_color')).to eq('header_and_footer_background_color')
    end

    it 'uses the white page for links, body and heading text, and status colors' do
      %w[link_color link_hover_color body_text_color heading_text_color danger_color].each do |color|
        expect(instance.contrast_background_for(color)).to eq('#ffffff')
      end
    end

    it 'checks neither backgrounds nor text over images or see-through colors' do
      %w[primary_button_background_color navbar_link_text_color collection_banner_text_color].each do |color|
        expect(instance.contrast_background_for(color)).to be_nil
      end
    end

    context 'on a theme with dark pages' do
      let(:home_theme) { 'screening_room' }

      it 'skips text on the page, header and footer' do
        %w[link_color danger_color footer_link_color footer_link_hover_color header_and_footer_text_color].each do |color|
          expect(instance.contrast_background_for(color)).to be_nil
        end
      end

      it 'keeps buttons and facets' do
        expect(instance.contrast_background_for('primary_button_text_color')).to eq('primary_button_background_color')
        expect(instance.contrast_background_for('default_button_text_color')).to eq('default_button_background_color')
        expect(instance.contrast_background_for('facet_panel_text_color')).to eq('facet_panel_background_color')
      end
    end
  end

  describe '#tenant_colors' do
    before { allow(Flipflop).to receive(:use_tenant_specific_colors?).and_return(true) }

    it 'returns the colors saved as tenant colors' do
      described_class.new({ link_color: '#123456' }.with_indifferent_access).save_tenant_colors!

      expect(described_class.new.tenant_colors).to eq('link_color' => '#123456')
    end
  end

  describe '.default_colors' do
    subject { described_class.default_colors }

    it { is_expected.to be_a(Hash) }

    describe 'the default link and status colors' do
      # WCAG relative luminance + contrast ratio (https://www.w3.org/TR/WCAG21/#dfn-contrast-ratio)
      def relative_luminance(hex)
        r, g, b = hex.delete('#').scan(/../).map { |c| c.to_i(16) / 255.0 }
                     .map { |c| c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055)**2.4 }
        (0.2126 * r) + (0.7152 * g) + (0.0722 * b)
      end

      def contrast_ratio(fg, bg)
        l1, l2 = [relative_luminance(fg), relative_luminance(bg)].sort.reverse
        (l1 + 0.05) / (l2 + 0.05)
      end

      # The default link and status colors render over these out-of-the-box backgrounds:
      # white page body, Bootstrap's .breadcrumb (#e9ecef), and the striped
      # list/table rows (#f2f2f2). WCAG AA requires 4.5:1 for normal text.
      { 'white' => '#ffffff', 'breadcrumb' => '#e9ecef', 'striped rows' => '#f2f2f2' }.each do |name, background|
        %w[link_color info_color success_color warning_color danger_color].each do |color|
          it "#{color} meets WCAG AA (4.5:1) against #{name}" do
            expect(contrast_ratio(subject[color], background)).to be >= 4.5
          end
        end
      end
    end
  end

  describe '.image_params' do
    subject { described_class.image_params }

    it { is_expected.to be_an(Array) }
  end

  describe '#banner_image' do
    subject { instance.banner_image }

    it { is_expected.to be_a(Hyku::AvatarUploader) }
  end

  described_class.instance_methods.grep(/_color$/).each do |color_method_name|
    describe "##{color_method_name}" do
      subject { instance.send(color_method_name) }

      it { is_expected.to match(/^#[0-9A-F]{6}/i) }
    end
  end
end
