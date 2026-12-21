# frozen_string_literal: true

RSpec.describe 'themes/cultural_repository/_user_util_links.html.erb', type: :view do
  let(:user) { create(:user) }
  let!(:test_strategy) { Flipflop::FeatureSet.current.test! }
  let(:admin_ability) { double(user_groups: ['admin']) }
  let(:user_ability) { double(user_groups: []) }

  before { without_partial_double_verification { allow(view).to receive(:render_bookmarks_control?).and_return(false) } }

  after { test_strategy.switch!(:show_login_link, true) }

  describe 'bookmarks link' do
    before do
      allow(view).to receive(:user_signed_in?).and_return(false)
      allow(view).to receive(:current_page?).and_return(false)
    end

    it 'is hidden while bookmarks are off' do
      render
      expect(rendered).not_to have_link(id: 'bookmarks_nav')
    end

    it 'links to the bookmarks page with a counter when bookmarks are on' do
      without_partial_double_verification do
        allow(view).to receive(:render_bookmarks_control?).and_return(true)
        allow(view).to receive(:current_or_guest_user).and_return(user)
      end
      render
      expect(rendered).to have_link(id: 'bookmarks_nav', href: '/bookmarks')
      expect(rendered).to have_css('#bookmarks_nav [data-role=bookmark-counter]', text: '0')
    end
  end

  context 'when feature flipper is on' do
    before do
      test_strategy.switch!(:show_login_link, true)
      allow(view).to receive(:current_page?).and_return(false)
    end

    describe 'logged in user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(true)
        allow(view).to receive(:current_user).and_return(user)
        allow(view).to receive(:current_ability).and_return(user_ability)
        render
      end

      it 'shows the links' do
        expect(rendered).to have_link 'Change password', href: edit_user_registration_path
        expect(rendered).to have_link 'Logout', href: destroy_user_session_path
        expect(rendered).to have_link 'Dashboard', href: hyrax.dashboard_path
      end
    end

    describe 'logged in admin user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(true)
        allow(view).to receive(:current_user).and_return(user)
        allow(view).to receive(:current_ability).and_return(admin_ability)
        render
      end

      it 'shows the links' do
        expect(rendered).to have_link 'Change password', href: edit_user_registration_path
        expect(rendered).to have_link 'Logout', href: destroy_user_session_path
        expect(rendered).to have_link 'Dashboard', href: hyrax.dashboard_path
      end
    end

    describe 'logged out user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(false)
        allow(view).to receive(:current_user).and_return(nil)
        allow(view).to receive(:current_ability).and_return(nil)
        render
      end

      it 'links to login path' do
        expect(rendered).to have_link 'Login', href: single_signon_index_path
      end
    end
  end

  context 'When feature flipper is off' do
    before do
      test_strategy.switch!(:show_login_link, false)
      allow(view).to receive(:current_page?).and_return(false)
    end

    describe 'logged in user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(true)
        allow(view).to receive(:current_user).and_return(user)
        allow(view).to receive(:current_ability).and_return(user_ability)
        render
      end

      it 'hides the links' do
        expect(rendered).not_to have_link 'Change password', href: edit_user_registration_path
        expect(rendered).not_to have_link 'Logout', href: destroy_user_session_path
        expect(rendered).to have_link 'Dashboard', href: hyrax.dashboard_path
      end
    end

    describe 'logged in admin user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(true)
        allow(view).to receive(:current_user).and_return(user)
        allow(view).to receive(:current_ability).and_return(admin_ability)
        render
      end

      it 'shows the links' do
        expect(rendered).to have_link 'Change password', href: edit_user_registration_path
        expect(rendered).to have_link 'Logout', href: destroy_user_session_path
        expect(rendered).to have_link 'Dashboard', href: hyrax.dashboard_path
      end
    end

    describe 'logged out user' do
      before do
        allow(view).to receive(:user_signed_in?).and_return(false)
        allow(view).to receive(:current_user).and_return(nil)
        allow(view).to receive(:current_ability).and_return(nil)
        render
      end

      it 'hides the login path' do
        expect(rendered).not_to have_link 'Login', href: single_signon_index_path
      end
    end
  end
end
