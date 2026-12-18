# frozen_string_literal: true

RSpec.describe 'hyrax/my/_work_action_menu.html.erb', type: :view do
  let(:document) { SolrDocument.new(id: '123', has_model_ssim: 'GenericWork') }
  let(:user) { create(:user) }

  before do
    view.extend(Hyrax::TrophyHelper)
    allow(view).to receive(:current_user).and_return(user)
    allow(view).to receive(:can?).and_return(true)
    render 'hyrax/my/work_action_menu', document:
  end

  it 'puts the dropdown-item menuitem on each link, inside a presentation list item' do
    expect(rendered).to have_css('ul[role=menu] > li[role=presentation] > a.dropdown-item[role=menuitem][tabindex="-1"]', count: 4)
    expect(rendered).to have_css('#action-edit-work.dropdown-item, #action-delete-work.dropdown-item, #action-transfer-work.dropdown-item', count: 3)
    expect(rendered).not_to have_css('li.dropdown-item')
    expect(rendered).not_to have_css('li[role=menuitem]')
  end
end
