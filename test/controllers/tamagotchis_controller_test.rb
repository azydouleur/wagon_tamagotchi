require "test_helper"

class TamagotchisControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "namer@example.com", password: "password123", tama_name: "Tama")
    sign_in @user
  end

  test "shows the rename page" do
    @user.update!(level: 3)
    get edit_tamagotchi_url

    assert_response :success
    assert_select "img.rename__pet[src*=?]", "tamagotchi_adult_full"
    assert_select "input[name=?][value=?]", "user[tama_name]", "Tama"
  end

  test "renames the pet" do
    patch tamagotchi_url, params: { user: { tama_name: "Bobo" } }

    assert_redirected_to root_path
    assert_equal "Bobo", @user.reload.tama_name
  end

  test "refuses an invalid name" do
    patch tamagotchi_url, params: { user: { tama_name: "no spaces!" } }

    assert_response :unprocessable_entity
    assert_equal "Tama", @user.reload.tama_name
  end
end
