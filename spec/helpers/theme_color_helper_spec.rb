# frozen_string_literal: true

RSpec.describe ThemeColorHelper, type: :helper do
  describe '#theme_color_on' do
    it 'keeps a color that is already readable on the ground' do
      expect(helper.theme_color_on('#ffebcd', '#2c2b29')).to eq('#ffebcd')
    end

    %w[#2a6aa3 #0c6e7e #1a6f2f #856404 #b02a37 #000000].each do |color|
      it "lightens #{color} until it reaches 4.5:1 on a dark ground, and no further" do
        lightened = helper.theme_color_on(color, '#2c2b29')

        expect(helper.theme_contrast(lightened, '#2c2b29')).to be_between(4.5, 5.3)
      end
    end

    it 'falls back to a readable ink on a ground too light for any lighter color' do
      expect(helper.theme_color_on('#2a6aa3', '#999999')).to eq('#000000')
    end

    it 'falls back to a readable ink for a color that is not six-digit hex' do
      expect(helper.theme_color_on('#fff', '#2c2b29')).to eq('#ffffff')
      expect(helper.theme_color_on(nil, '#2c2b29')).to eq('#ffffff')
    end
  end
end
