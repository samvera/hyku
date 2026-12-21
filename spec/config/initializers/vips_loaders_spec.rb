# frozen_string_literal: true

RSpec.describe 'config/initializers/3vips_loaders.rb' do
  it 'lets libvips load PDFs' do
    expect(Vips::Image.pdfload(fixture_path_for('pdf/pdf_sample.pdf')).width).to be_positive
  end

  it 'lets libvips load JPEG 2000' do
    expect(Vips::Image.jp2kload(fixture_path_for('hyrax/image.jp2')).width).to be_positive
  end

  it 'leaves the other untrusted loaders blocked' do
    %i[matload svgload].each do |loader|
      expect { Vips::Image.public_send(loader, '/nonexistent') }
        .to raise_error(Vips::Error, /#{loader}: operation is blocked/)
    end
  end

  def fixture_path_for(path)
    Rails.root.join('spec', 'fixtures', path).to_s
  end
end
