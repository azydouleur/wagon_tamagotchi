require "test_helper"
require_relative "../support/chat_test_helpers"

# The line under the flame on the dashboard (Developer 4).
class StreakHintTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("streak-hint@example.com")
    sign_in @user
  end

  test "a new player sees the first streak bonus to win" do
    get root_url

    assert_select ".dashboard__streak-hint", text: "3 more days in a row: +10 coins"
    assert_select ".dashboard__streak-hint--won", 0
  end
end
