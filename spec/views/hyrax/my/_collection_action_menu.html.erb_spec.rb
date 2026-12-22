# frozen_string_literal: true

RSpec.describe 'hyrax/my/_collection_action_menu.html.erb', type: :view do
  let(:collection_doc) { SolrDocument.new(id: '123', has_model_ssim: 'Collection') }
  let(:collection_presenter) { Hyrax::CollectionPresenter.new(collection_doc, instance_double(Ability), nil) }

  before do
    allow(collection_presenter).to receive_messages(id: '123', total_items: 0, collection_type_is_require_membership?: false,
                                                    collection_type_is_nestable?: true)
    allow(view).to receive(:can?).and_return(true)
    render 'hyrax/my/collection_action_menu', collection_presenter:
  end

  it 'puts the dropdown-item menuitem on each link, inside a presentation list item' do
    expect(rendered).to have_css('ul[role=menu] > li[role=presentation] > a.dropdown-item[role=menuitem][tabindex="-1"]', count: 4)
    expect(rendered).not_to have_css('li.dropdown-item')
    expect(rendered).not_to have_css('li[role=menuitem]')
  end
end
