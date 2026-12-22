# frozen_string_literal: true

require 'rails_helper'

RSpec.describe VideoEmbedBehavior::Validation do
  subject(:record) { klass.new(video_embed: url) }

  let(:klass) do
    Class.new do
      include ActiveModel::Model
      include VideoEmbedBehavior::Validation
      attr_accessor :video_embed

      def self.name
        'VideoEmbedTestRecord'
      end
    end
  end

  [
    'https://www.youtube.com/embed/Znf73dsFdC8',
    'https://youtube.com/embed/Znf73dsFdC8?si=abc',
    'http://www.youtube.com/embed/Znf73dsFdC8',
    'https://player.vimeo.com/video/467705700?h=abc',
    ''
  ].each do |valid_url|
    context "with #{valid_url.inspect}" do
      let(:url) { valid_url }

      it { is_expected.to be_valid }
    end
  end

  [
    'https://example.com/?x=1&https://www.youtube.com/embed',
    'https://w.soundcloud.com/player/?url=x&%20https://www.youtube.com/embed',
    'see https://www.youtube.com/embed/Znf73dsFdC8',
    'https://player.vimeo.com.example.com/video/1',
    'https://www.youtube.com/embedded/Znf73dsFdC8',
    'https://***@example.com/embed/x',
    'https://youtube.com:443/embed/x',
    "https://www.youtube.com/embed/x\nhttps://example.com",
    'https://www.youtube.com/embed/x other',
    'not a url'
  ].each do |invalid_url|
    context "with #{invalid_url.inspect}" do
      let(:url) { invalid_url }

      it 'rejects the value with one validation error' do
        expect(record).not_to be_valid
        expect(record.errors[:video_embed].size).to eq(1)
      end
    end
  end
end
