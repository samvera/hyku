# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'shared/_appearance_styles.html.erb', type: :view do
  let(:default_body_font) { 'Helvetica Neue, Helvetica, Arial, sans-serif;' }
  let(:default_headline_font) { 'Helvetica Neue, Helvetica, Arial, sans-serif;' }
  let(:body_font) { default_body_font }
  let(:headline_font) { default_headline_font }

  let(:appearance) do
    instance_double(
      Hyku::Forms::Admin::Appearance,
      body_font: body_font,
      headline_font: headline_font,
      font_import_body_url: "fonts.googleapis.com/css?family=#{body_font.split(':').first.tr(' ', '+')}",
      font_import_headline_url: "fonts.googleapis.com/css?family=#{headline_font.split(':').first.tr(' ', '+')}",
      font_body_family: body_font.split(':').first,
      font_headline_family: headline_font.split(':').first,
      import_body_font?: !system_font?(body_font),
      import_headline_font?: !system_font?(headline_font),
      builtin_body_font?: body_font == default_body_font,
      builtin_headline_font?: headline_font == default_headline_font,
      link_color: '#2e74b2',
      link_hover_color: '#215080',
      header_and_footer_background_color: '#3c3c3c',
      header_and_footer_text_color: '#dcdcdc',
      navbar_background_color: '#000000',
      navbar_background_color_alpha: 'rgba(0, 0, 0, 0.4)',
      navbar_background_color_active: '#000000',
      navbar_link_background_color: '#3c3c3c',
      navbar_link_background_color_active: '#2a2a2a',
      navbar_link_background_hover_color: '#3c3c3c',
      navbar_link_background_hover_color_alpha: 'rgba(60, 60, 60, 0.15)',
      navbar_link_text_color: '#dcdcdc',
      navbar_link_text_hover_color: '#ffffff',
      active_tabs_background_color: '#f5f5f5',
      footer_link_color: '#ffebcd',
      footer_link_hover_color: '#ffffff',
      primary_button_background_color: '#2e74b2',
      primary_button_text_color: '#ffffff',
      primary_button_border_color: '#2e74b2',
      primary_button_hover_color: '#215080',
      primary_button_hover_background_color: '#215080',
      primary_button_hover_border_color: '#215080',
      primary_button_focus_background_color: '#2e74b2',
      primary_button_focus_border_color: '#2e74b2',
      default_button_background_color: '#ffffff',
      default_button_border_color: '#cccccc',
      default_button_text_color: '#333333',
      default_button_hover_background_color: '#e6e6e6',
      default_button_hover_border_color: '#adadad',
      default_button_active_background_color: '#e6e6e6',
      default_button_active_border_color: '#adadad',
      default_button_focus_background_color: '#e6e6e6',
      default_button_focus_border_color: '#999999',
      header_background_border_color: '#3c3c3c',
      facet_panel_background_color: '#f5f5f5',
      facet_panel_text_color: '#333333',
      facet_panel_border_color: '#bebebe',
      collection_banner_text_color: '#000000',
      body_text_color: '#212529',
      heading_text_color: '#3c3b39',
      info_color: '#0c6e7e',
      success_color: '#1a6f2f',
      warning_color: '#856404',
      danger_color: '#b02a37',
      custom_css_block: ''
    )
  end

  def system_font?(font)
    Hyku::Forms::Admin::Appearance::SYSTEM_FONTS.key?(font) || font.include?(',')
  end

  let(:home_page_theme) { 'default_home' }
  let(:show_page_theme) { 'default_show' }

  before do
    allow(Hyku::Forms::Admin::Appearance).to receive(:new).and_return(appearance)
    without_partial_double_verification do
      allow(view).to receive(:home_page_theme).and_return(home_page_theme)
      allow(view).to receive(:show_page_theme).and_return(show_page_theme)
      allow(view).to receive(:theme_luminance).and_return(0.04)
      allow(view).to receive(:theme_readable_ink).and_return('#ffffff')
      allow(view).to receive(:theme_brand_mix).and_return(60)
      allow(view).to receive(:theme_brand_mix_on).and_return('60%')
      allow(view).to receive(:theme_ground_for).and_return('#2b2b2b')
    end
  end

  describe 'Google Fonts import guards' do
    context 'when both fonts are non-default Google Fonts' do
      let(:body_font) { 'Open Sans' }
      let(:headline_font) { 'Playfair Display' }

      before { render }

      it 'imports both fonts' do
        expect(rendered).to include('family=Open+Sans')
        expect(rendered).to include('family=Playfair+Display')
      end
    end

    context 'when body font is default Helvetica but headline font is a Google Font' do
      let(:headline_font) { 'Playfair Display' }

      before { render }

      it 'imports the headline font' do
        expect(rendered).to include('family=Playfair+Display')
      end

      it 'does not import the body font' do
        expect(rendered).not_to include('family=Helvetica')
      end
    end

    context 'when headline font is default Helvetica but body font is a Google Font' do
      let(:body_font) { 'Droid Sans' }

      before { render }

      it 'imports the body font' do
        expect(rendered).to include('family=Droid+Sans')
      end

      it 'does not import the headline font' do
        imports = rendered.scan(/@import url/)
        expect(imports.size).to eq(1)
      end
    end

    context 'when both fonts are default Helvetica' do
      before { render }

      it 'imports neither font' do
        expect(rendered).not_to include('@import url')
      end
    end
  end

  describe 'heading font-family rule' do
    let(:headline_font) { 'Playfair Display' }

    before { render }

    it 'applies the headline font to h1 through h6' do
      expect(rendered).to include('body.public-facing h1')
      expect(rendered).to include('body.public-facing h6')
      expect(rendered).to match(/body\.public-facing h6 \{ font-family: Playfair Display !important/)
    end
  end

  describe 'shared variables' do
    before { render }

    it 'writes the text and status colors as variables' do
      expect(rendered).to include('--hyku-body-text: #212529;', '--hyku-heading-text: #3c3b39;',
                                  '--hyku-info: #0c6e7e;', '--hyku-success: #1a6f2f;',
                                  '--hyku-warning: #856404;', '--hyku-danger: #b02a37;')
    end

    it 'writes each variable once and nothing that reads them' do
      %w[font-headline font-body link link-hover link-ink link-hover-ink action action-edge action-ink
         action-hover button button-edge button-ink button-hover button-hover-edge chrome chrome-ink
         footer-link footer-link-hover body-text heading-text info success warning danger].each do |name|
        expect(rendered.scan("--hyku-#{name}:").size).to eq(1)
      end
      expect(rendered).not_to include('var(--hyku-')
    end
  end

  describe 'appearance setting variables' do
    settings = {
      'link' => :link_color,
      'link-hover' => :link_hover_color,
      'action' => :primary_button_background_color,
      'action-edge' => :primary_button_border_color,
      'action-ink' => :primary_button_text_color,
      'action-hover' => :primary_button_hover_color,
      'button' => :default_button_background_color,
      'button-edge' => :default_button_border_color,
      'button-ink' => :default_button_text_color,
      'button-hover' => :default_button_hover_background_color,
      'button-hover-edge' => :default_button_hover_border_color,
      'chrome' => :header_and_footer_background_color,
      'chrome-ink' => :header_and_footer_text_color,
      'footer-link' => :footer_link_color,
      'footer-link-hover' => :footer_link_hover_color
    }
    distinct_colors = settings.values.each_with_index.to_h { |setting, index| [setting, format('#0000%02x', index + 1)] }

    before do
      allow(appearance).to receive_messages(distinct_colors)
      render
    end

    settings.each do |variable, setting|
      it "writes #{setting} as --hyku-#{variable}" do
        expect(rendered).to include("--hyku-#{variable}: #{distinct_colors[setting]};")
      end
    end
  end

  describe 'font variables' do
    let(:headline_font) { 'Playfair Display' }
    let(:body_font) { 'Lato' }

    it 'writes each font to its own variable' do
      render

      expect(rendered).to include('--hyku-font-headline: Playfair Display;', '--hyku-font-body: Lato;')
    end
  end

  describe 'link ink variables' do
    it 'writes the readable ink for each link color' do
      without_partial_double_verification do
        allow(view).to receive(:theme_readable_ink) { |hex| { '#2e74b2' => '#000001', '#215080' => '#000002' }[hex] }
      end
      render

      expect(rendered).to include('--hyku-link-ink: #000001;', '--hyku-link-hover-ink: #000002;')
    end
  end

  describe "a theme's own appearance variables" do
    before do
      stub_template 'themes/archive/_appearance_variables.css.erb' => '--archive-link: <%= appearance.link_color %>;'
      stub_template 'themes/vault/_appearance_variables.css.erb' => '--vault: 1;'
      stub_template 'themes/vault_show/_appearance_variables.css.erb' => '--vault-show: 1;'
      allow(appearance).to receive(:custom_css_block).and_return('/* tenant css */')
      render
    end

    context 'when the theme is the home theme' do
      let(:home_page_theme) { 'archive' }

      it 'renders its partial with the appearance settings, ahead of the tenant custom CSS' do
        expect(rendered).to match(%r{--archive-link: #2e74b2;.*/\* tenant css \*/}m)
      end
    end

    context 'when only its show page theme is chosen' do
      let(:show_page_theme) { 'archive_show' }

      it 'renders the partial' do
        expect(rendered).to include('--archive-link: #2e74b2;')
      end
    end

    context 'when its home and show page themes are both chosen' do
      let(:home_page_theme) { 'archive' }
      let(:show_page_theme) { 'archive_show' }

      it 'renders the partial once' do
        expect(rendered.scan('--archive-link:').size).to eq(1)
      end
    end

    context 'when a theme has a shared partial and a show page partial' do
      let(:show_page_theme) { 'vault_show' }

      it 'renders the show page partial last, so it wins' do
        expect(rendered).to match(/--vault: 1;.*--vault-show: 1;/m)
      end

      context 'with its home theme chosen too' do
        let(:home_page_theme) { 'vault' }

        it 'keeps the same order' do
          expect(rendered).to match(/--vault: 1;.*--vault-show: 1;/m)
        end
      end
    end

    context 'when neither chosen theme has a partial' do
      it 'renders none' do
        expect(rendered).not_to match(/--archive-link|--vault/)
      end
    end
  end

  describe "a theme's own appearance variables when Rails annotates HTML templates, as in development" do
    let(:home_page_theme) { 'annotated' }

    around do |example|
      original = ActionView::Base.annotate_rendered_view_with_filenames
      ActionView::Base.annotate_rendered_view_with_filenames = true
      example.run
    ensure
      ActionView::Base.annotate_rendered_view_with_filenames = original
      ActionView::LookupContext::DetailsKey.clear
    end

    it 'renders the partial with no HTML comment around its CSS' do
      stub_template 'themes/annotated/_appearance_variables.css.erb' => '--annotated: 1;'
      render

      expect(rendered).to include('--annotated: 1;')
      expect(rendered).not_to match(%r{<!-- BEGIN \S*themes/annotated/})
    end
  end

  describe 'practice research theme' do
    let(:home_page_theme) { 'practice_research' }

    context 'with custom fonts' do
      let(:headline_font) { 'Vollkorn' }
      let(:body_font) { 'Source Sans Pro' }

      before { render }

      it 'sets --pr-serif to the admin headline font' do
        expect(rendered).to match(/--pr-serif:\s*Vollkorn/)
      end

      it 'sets --pr-sans to the admin body font' do
        expect(rendered).to match(/--pr-sans:\s*Source Sans Pro/)
      end
    end

    context 'with default Helvetica fonts' do
      before { render }

      it 'falls back to Georgia for --pr-serif' do
        expect(rendered).to match(/--pr-serif:\s*Georgia/)
      end

      it 'falls back to Helvetica Neue for --pr-sans' do
        expect(rendered).to match(/--pr-sans:\s*Helvetica Neue/)
      end
    end

    context 'with Helvetica chosen as a system font' do
      let(:headline_font) { 'Helvetica' }

      before { render }

      it 'keeps the chosen font for --pr-serif' do
        expect(rendered).to match(/--pr-serif:\s*Helvetica;/)
      end

      it 'does not import it' do
        expect(rendered).not_to include('family=Helvetica')
      end
    end
  end

  { 'heritage' => 'hrt', 'screening_room' => 'scr', 'reference' => 'ref' }.each do |theme, prefix|
    describe "#{theme} theme CSS custom properties" do
      let(:home_page_theme) { theme }
      let(:headline_font) { 'Cardo' }
      let(:body_font) { 'Droid Sans' }

      before { render }

      it "sets --#{prefix}-serif to the admin headline font" do
        expect(rendered).to match(/--#{prefix}-serif:\s*Cardo/)
      end

      it "sets --#{prefix}-sans to the admin body font" do
        expect(rendered).to match(/--#{prefix}-sans:\s*Droid Sans/)
      end
    end
  end
end
