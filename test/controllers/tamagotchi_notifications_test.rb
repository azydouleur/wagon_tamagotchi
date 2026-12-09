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

  test "polls sharing the same previous session only return one notification" do
    original_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    get tamagotchi_status_url, as: :json

    second_tab = open_session
    cookie_key = Rails.application.config.session_options.fetch(:key)
    second_tab.cookies[cookie_key] = cookies[cookie_key]

    travel_to(@user.created_at + 3.hours, with_usec: true) do
      get tamagotchi_status_url, as: :json
      second_tab.get tamagotchi_status_url, as: :json

      assert_equal "Your Tamagotchi is hungry!", response.parsed_body["notification"]
      assert_equal 200, second_tab.response.status
      assert_equal "HUNGRY", second_tab.response.parsed_body["feeling"]
      assert_nil second_tab.response.parsed_body["notification"]
    end
  ensure
    Rails.cache = original_cache
  end

  test "status sends the changed dashboard fragments" do
    travel_to(@user.created_at + 18.minutes, with_usec: true) do
      get tamagotchi_status_url, params: { dashboard_percent: 50, dashboard_feeling: "GOOD" }, as: :json

      updates = Nokogiri::HTML.fragment(response.parsed_body.fetch("dashboard_updates"))
      assert_equal ["dashboard-satisfaction"], updates.css("turbo-stream").map { |stream| stream["target"] }
      assert updates.at_css("#dashboard-satisfaction[aria-valuenow='49']")
    end

    travel_to(@user.created_at + 3.hours, with_usec: true) do
      get tamagotchi_status_url, params: { dashboard_percent: 49, dashboard_feeling: "GOOD" }, as: :json

      updates = Nokogiri::HTML.fragment(response.parsed_body.fetch("dashboard_updates"))
      assert updates.at_css("#dashboard-satisfaction[aria-valuenow='40']")
      pet = updates.at_css("#dashboard-pet[data-tama-feeling='HUNGRY']")
      assert_includes pet.at_css(".dashboard__speech").text, "I'm hungry!"
      assert_includes pet.at_css(".tama-figure__img")["src"], "tamagotchi_baby_hungry"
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
