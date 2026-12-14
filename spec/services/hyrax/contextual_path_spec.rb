# frozen_string_literal: true

RSpec.describe Hyrax::ContextualPath do
  let(:file_set) { Hyrax::FileSet.new(id: Valkyrie::ID.new('child-file')) }
  let(:work) { GenericWorkResource.new(id: Valkyrie::ID.new('parent-work')) }
  let(:path) { described_class.new(file_set, work) }

  it 'includes the selected language without changing the nested route' do
    I18n.with_locale(:fr) do
      expect(path.show).to eq('/concern/parent/parent-work/file_sets/child-file?locale=fr')
    end
  end

  it 'keeps the default-language path canonical' do
    I18n.with_locale(I18n.default_locale) do
      expect(path.show).to eq('/concern/parent/parent-work/file_sets/child-file')
    end
  end
end
