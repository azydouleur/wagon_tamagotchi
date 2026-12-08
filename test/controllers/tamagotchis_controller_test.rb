require "test_helper"

class TamagotchisControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "namer@example.com", password: "password123", tama_name: "Tama")
    sign_in @user
  end

  test "shows the rename form in settings" do
    get edit_user_registration_url

    assert_response :success
    assert_select "form[action=?] input[name=?][value=?]", tamagotchi_path, "user[tama_name]", "Tama"
  end

  test "renames the pet" do
    patch tamagotchi_url, params: { user: { tama_name: "Bobo" } }

    assert_redirected_to edit_user_registration_path
    assert_equal "Bobo", @user.reload.tama_name
  end

  test "refuses an invalid name" do
    patch tamagotchi_url, params: { user: { tama_name: "no spaces!" } }

    assert_redirected_to edit_user_registration_path
    assert_equal "only letters, numbers and underscores", flash[:alert]
    assert_equal "Tama", @user.reload.tama_name
  end
end
