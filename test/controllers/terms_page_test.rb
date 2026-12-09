require "test_helper"

# Terms of use: public page, linked from the settings (Developer 4).
class TermsPageTest < ActionDispatch::IntegrationTest
  test "visitors can read the terms without an account" do
    get terms_url

    assert_response :success
    assert_select "h1", text: "TERMS OF USE"
    assert_select ".terms__section", 7
    assert_match "OpenAI", response.body
    assert_select ".subpage__back[href=?]", root_path
  end

  test "the settings link to the terms, next to Cancel my account" do
    user = User.create!(email: "terms@example.com", password: "password123", tama_name: "Tama",
                        level: 1, xp: 0, satisfaction: 5)
    sign_in user

    get edit_user_registration_url

    assert_select ".settings__footer-links .settings__cancel"
    assert_select ".settings__footer-links a.settings__terms[href=?]", terms_path

    get terms_url
    assert_select ".subpage__back[href=?]", edit_user_registration_path
  end
end
