require "test_helper"
require_relative "../support/chat_test_helpers"

class DailyMissionsTest < ActiveSupport::TestCase
  include ChatTestHelpers

  setup do
    DailyMissions.rewards_enabled = true
    @user = create_player("daily@example.com")
    @today = DailyMissions.today
  end

  teardown do
    DailyMissions.rewards_enabled = false
  end

  test "3 different missions a day, the same all day, new ones the next day" do
    keys = DailyMissions.keys_for(@today)

    assert_equal 3, keys.uniq.size
    assert_equal keys, DailyMissions.keys_for(@today)
    assert_not_equal keys, DailyMissions.keys_for(@today + 1)
    assert_equal keys, DailyMissions.new(@user).today.map(&:key)
  end

  test "a mission shows its progress, capped at its goal" do
    mission = DailyMissions::Mission.new(key: "finish_two", title: "Finish 2 quizzes", goal: 2, progress: 3)

    assert mission.done?
    assert_equal "2/2", mission.progress_label
  end

  test "finish_two and perfect count the quizzes finished today" do
    answer_all_questions(build_challenge(@user), @user, correct: 5)
    answer_all_questions(build_challenge(@user, category: "SQL"), @user, correct: 3)

    assert_equal [2, 1], progress_of(%w[finish_two perfect])
  end

  test "an unfinished quiz or a quiz of yesterday doesn't count" do
    answer_all_questions(build_challenge(@user), @user, correct: 5)
    move_answers_to(@today - 1)
    challenge = build_challenge(@user)
    UserAnswer.create!(user: @user, answer: challenge.questions.first.answers.find_by!(score: Answer::CORRECT_SCORE))

    assert_equal [0, 0], progress_of(%w[finish_two perfect])
  end

  test "ten_right counts today's right answers" do
    2.times { answer_all_questions(build_challenge(@user), @user, correct: 4) }

    assert_equal [8], progress_of(%w[ten_right])
  end

  test "fix_mistake: a right answer today to a question missed before" do
    answer_all_questions(build_challenge(@user), @user, correct: 4) # Question 5 missed...
    move_answers_to(@today - 1)                                       # ...yesterday
    answer_all_questions(build_challenge(@user), @user, correct: 5)    # Question 5 right now

    assert_equal [1], progress_of(%w[fix_mistake])
  end

  test "ask_tama counts the messages the player sent today" do
    challenge = build_challenge(@user)
    answer_all_questions(challenge, @user)
    chat = Chat.find_or_create_for!(challenge)
    chat.messages.create!(role: Message::ASSISTANT_ROLE, content: "Hello!")
    assert_equal [0], progress_of(%w[ask_tama])

    chat.messages.create!(role: Message::USER_ROLE, content: "What is a block?")
    assert_equal [1], progress_of(%w[ask_tama])
  end

  test "each mission done on its day gives 5 coins, added to the wallet" do
    perfect_day = (@today - 5..@today).find { |date| DailyMissions.keys_for(date).include?("perfect") }
    answer_all_questions(build_challenge(@user), @user, correct: 5)
    move_answers_to(perfect_day)

    missions = DailyMissions.new(@user, today: perfect_day)
    done = missions.today.count(&:done?)

    assert_operator done, :>=, 1
    assert_equal done * DailyMissions::REWARD, missions.coins
    assert_equal 15 + missions.coins, CoinWallet.new(@user).balance
  end

  test "no coins when rewards are turned off (default in the other tests)" do
    DailyMissions.rewards_enabled = false
    answer_all_questions(build_challenge(@user), @user, correct: 5)

    assert_equal 0, DailyMissions.new(@user).coins
  end

  private

  # Moves every answer of the player to noon (Paris) of another day.
  def move_answers_to(date)
    @user.user_answers.update_all(created_at: Time.find_zone(DailyMissions::ZONE).local(date.year, date.month, date.day, 12))
  end

  def progress_of(keys)
    missions = DailyMissions.new(@user)
    keys.map { |key| missions.mission(key, @today).progress }
  end
end
