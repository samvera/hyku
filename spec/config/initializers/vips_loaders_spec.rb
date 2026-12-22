# frozen_string_literal: true

RSpec.describe 'config/initializers/3vips_loaders.rb' do
  it 'lets libvips load PDFs' do
    expect(Vips::Image.pdfload(file_fixture('pdf/pdf_sample.pdf').to_s).width).to be_positive
  end

  it 'lets libvips load JPEG 2000' do
    expect(Vips::Image.jp2kload(file_fixture('hyrax/image.jp2').to_s).width).to be_positive
  end

  it 'leaves the other untrusted loaders blocked' do
    %i[matload svgload].each do |loader|
      expect { Vips::Image.public_send(loader, '/nonexistent') }
        .to raise_error(Vips::Error, /#{loader}: operation is blocked/)
    end
  end
end
