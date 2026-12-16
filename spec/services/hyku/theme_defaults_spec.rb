# frozen_string_literal: true

RSpec.describe Hyku::ThemeDefaults do
  let(:hyku_file) do
    {
      'global' => { 'fonts' => { 'headline_font' => 'Helvetica;' }, 'colors' => { 'link_color' => '#2a6aa3' } },
      'themes' => { 'archive' => { 'fonts' => { 'headline_font' => 'Georgia' }, 'colors' => { 'link_color' => '#111111' } } }
    }
  end
  let(:knapsack_file) { {} }
  let(:hyku_globals) { { 'headline_font' => 'Helvetica;', 'link_color' => '#2a6aa3' } }

  before do
    allow(described_class).to receive(:hyku).and_return(hyku_file)
    allow(described_class).to receive(:knapsack).and_return(knapsack_file)
  end

  describe '.global_fonts and .global_colors' do
    context 'without a knapsack file' do
      it "returns Hyku's global section" do
        expect(described_class.global_fonts).to eq('headline_font' => 'Helvetica;')
        expect(described_class.global_colors).to eq('link_color' => '#2a6aa3')
      end
    end

    context "with a knapsack file changing one global color" do
      let(:knapsack_file) { { 'global' => { 'colors' => { 'link_color' => '#006c93' } } } }

      it "keeps Hyku's other globals and takes the knapsack's color" do
        expect(described_class.global_fonts).to eq('headline_font' => 'Helvetica;')
        expect(described_class.global_colors).to eq('link_color' => '#006c93')
      end
    end

    context 'with a knapsack color left unquoted, which YAML reads as a comment' do
      let(:knapsack_file) { YAML.safe_load("global:\n  colors:\n    link_color: #006c93\n") }

      it "keeps Hyku's color" do
        expect(described_class.global_colors).to eq('link_color' => '#2a6aa3')
      end
    end
  end

  describe '.for_theme' do
    it "uses the Hyku theme's defaults where the app kept Hyku's globals" do
      expect(described_class.for_theme('archive', hyku_globals))
        .to eq('headline_font' => 'Georgia', 'link_color' => '#111111')
    end

    it 'uses the global defaults for a theme with no section' do
      expect(described_class.for_theme('default_home', hyku_globals)).to eq(hyku_globals)
      expect(described_class.for_theme(nil, hyku_globals)).to eq(hyku_globals)
    end

    it "keeps an app-changed global default over the Hyku theme's" do
      app_defaults = hyku_globals.merge('headline_font' => 'Montserrat:400')

      expect(described_class.for_theme('archive', app_defaults))
        .to eq('headline_font' => 'Montserrat:400', 'link_color' => '#111111')
    end

    context 'with a knapsack theme section' do
      let(:knapsack_file) { { 'themes' => { 'archive' => { 'fonts' => { 'headline_font' => 'Lora' } } } } }

      it 'uses the knapsack theme default over an app-changed global' do
        app_defaults = hyku_globals.merge('headline_font' => 'Montserrat:400')

        expect(described_class.for_theme('archive', app_defaults)['headline_font']).to eq('Lora')
      end
    end
  end

  describe '.uses_for' do
    let(:hyku_file) { { 'themes' => { 'archive' => { 'uses' => %w[body_text_color heading_text_color] } } } }

    it "returns the Hyku theme's list" do
      expect(described_class.uses_for('archive')).to eq(%w[body_text_color heading_text_color])
    end

    it 'returns nothing for a theme with no list' do
      expect(described_class.uses_for('gallery')).to eq([])
      expect(described_class.uses_for(nil)).to eq([])
    end

    context "with a knapsack list for the theme" do
      let(:knapsack_file) { { 'themes' => { 'archive' => { 'uses' => ['info_color'] } } } }

      it "replaces Hyku's list" do
        expect(described_class.uses_for('archive')).to eq(['info_color'])
      end
    end

    context 'with a knapsack list left empty, or holding only a YAML comment' do
      let(:knapsack_file) { YAML.safe_load("themes:\n  archive:\n    uses: #info_color\n") }

      it "keeps Hyku's list" do
        expect(described_class.uses_for('archive')).to eq(%w[body_text_color heading_text_color])
      end
    end

    context 'with a theme section that is not a mapping' do
      let(:knapsack_file) { { 'themes' => { 'archive' => 'oops' } } }
      let(:hyku_file) { { 'themes' => { 'archive' => 'oops' } } }

      it 'returns nothing' do
        expect(described_class.uses_for('archive')).to eq([])
      end
    end

    context 'with a knapsack theme section that has no list' do
      let(:knapsack_file) { { 'themes' => { 'archive' => { 'colors' => { 'link_color' => '#006c93' } } } } }

      it "keeps Hyku's list" do
        expect(described_class.uses_for('archive')).to eq(%w[body_text_color heading_text_color])
      end
    end
  end

  describe '.dark_page?' do
    let(:hyku_file) { { 'themes' => { 'archive' => { 'dark_page' => true } } } }

    it 'is true only for a theme marked dark' do
      expect(described_class.dark_page?('archive')).to be(true)
      expect(described_class.dark_page?('gallery')).to be(false)
      expect(described_class.dark_page?(nil)).to be(false)
    end

    context 'with a knapsack theme section that does not mention it' do
      let(:knapsack_file) { { 'themes' => { 'archive' => { 'uses' => ['info_color'] } } } }

      it "keeps Hyku's value" do
        expect(described_class.dark_page?('archive')).to be(true)
      end
    end

    context 'with a knapsack that makes the theme light' do
      let(:knapsack_file) { { 'themes' => { 'archive' => { 'dark_page' => false } } } }

      it "uses the knapsack's value" do
        expect(described_class.dark_page?('archive')).to be(false)
      end
    end
  end

  describe 'the shipped config/theme_defaults.yml' do
    before do
      allow(described_class).to receive(:hyku).and_call_original
      allow(described_class).to receive(:knapsack).and_return({})
    end

    it 'keeps the global font defaults, trailing semicolon included' do
      expect(described_class.global_fonts).to eq(
        'body_font' => 'Helvetica Neue, Helvetica, Arial, sans-serif;',
        'headline_font' => 'Helvetica Neue, Helvetica, Arial, sans-serif;'
      )
    end
  end
end
