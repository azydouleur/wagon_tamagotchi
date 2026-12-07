require "test_helper"

class TamagotchiNotificationsTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(
      email: "notifications@example.com",
      password: "password123",
      tama_name: "Tama",
      satisfaction: 5
    )

    sign_in @user
  end

  test "initial status does not trigger a notification" do
    get tamagotchi_status_url, as: :json

    assert_response :success
    assert_equal "GOOD", response.parsed_body["feeling"]
    assert_nil response.parsed_body["notification"]
  end

  test "degradation triggers a notification only once" do
    get tamagotchi_status_url, as: :json

    travel_to(@user.created_at + 3.hours, with_usec: true) do
      get tamagotchi_status_url, as: :json

      assert_equal "HUNGRY", response.parsed_body["feeling"]

      assert_equal "Your Tamagotchi is hungry!",
                   response.parsed_body["notification"]

      get tamagotchi_status_url, as: :json

      assert_nil response.parsed_body["notification"]
    end
  end

  test "improvement does not trigger a notification" do
    get tamagotchi_status_url, as: :json

    @user.update!(satisfaction: 10)

    get tamagotchi_status_url, as: :json

    assert_equal "HAPPY", response.parsed_body["feeling"]
    assert_nil response.parsed_body["notification"]
  end

  test "another degradation triggers a new notification" do
    get tamagotchi_status_url, as: :json

    travel_to(@user.created_at + 3.hours, with_usec: true) do
      get tamagotchi_status_url, as: :json

      assert_equal "HUNGRY", response.parsed_body["feeling"]
    end

    travel_to(@user.created_at + 11.hours, with_usec: true) do
      get tamagotchi_status_url, as: :json

      assert_equal "SLEEPY", response.parsed_body["feeling"]

      assert_equal "Your Tamagotchi is exhausted!",
                   response.parsed_body["notification"]
    end
  end

  test "losing the happy feeling triggers a notification" do
    @user.update!(satisfaction: 8)
    get tamagotchi_status_url, as: :json

    travel_to(@user.created_at + 2.hours, with_usec: true) do
      get tamagotchi_status_url, as: :json

      assert_equal "Your Tamagotchi misses you!",
                   response.parsed_body["notification"]
    end
  end

  test "pages show the banner to signed in players only" do
    get root_url
    assert_select "#tamagotchi-notifications[data-turbo-permanent]"

    sign_out @user

    get root_url
    assert_select "#tamagotchi-notifications", count: 0
  end

  test "anonymous visitors cannot access the status" do
    sign_out @user

    get tamagotchi_status_url, as: :json

    assert_response :unauthorized
  end
end
