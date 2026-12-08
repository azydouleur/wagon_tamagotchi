require "test_helper"
require_relative "../support/chat_test_helpers"

# Dashboard: today's missions card + the compact module recap card (Developer 4).
class DailyMissionsDashboardTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("daily-dashboard@example.com")
    sign_in @user
  end

  test "shows today's 3 missions, none done for a new player" do
    get root_url

    assert_response :success
    assert_select ".daily .daily__mission", DailyMissions::PER_DAY
    assert_select ".daily__count", text: "0/3"
    assert_select ".daily__mission--done", 0
    DailyMissions.new(@user).today.each do |mission|
      assert_select ".daily__name", text: mission.title
    end
  end

  test "a mission done today is checked" do
    challenge = build_challenge(@user)
    answer_all_questions(challenge, @user, correct: 5)
    Chat.find_or_create_for!(challenge).messages.create!(role: Message::USER_ROLE, content: "Why?")
    done = DailyMissions.new(@user).today.count(&:done?)

    get root_url

    assert_select ".daily__mission--done", done
    assert_select ".daily__count", text: "#{done}/3"
  end

  test "the module recap card is one compact line with the questions to review" do
    get root_url
    assert_select ".dashboard__recap .dashboard__recap-meta", text: /Study notes/

    answer_all_questions(build_challenge(@user), @user, correct: 4)
    get root_url
    assert_select ".dashboard__recap[href=?]", recaps_path
    assert_select ".dashboard__recap-meta", text: /1 to review/
  end
end
