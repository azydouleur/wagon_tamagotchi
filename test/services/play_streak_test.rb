require "test_helper"

class PlayStreakTest < ActiveSupport::TestCase
  setup do
    @user = User.create!(email: "streak@example.com", password: "password123", tama_name: "Tama")
    @challenge = @user.challenges.create!(category: "Ruby", level: 1)
  end

  test "counts the days in a row, even if today is not played yet" do
    [1, 2, 4].each { |days_ago| play(days_ago.days.ago) }

    assert_equal 2, PlayStreak.new(@user).days
  end

  test "is zero without answers" do
    assert_equal 0, PlayStreak.new(@user).days
  end

  test "each streak earns its milestones once: day 3 (+10), day 7 (+20), day 14 (+40)" do
    (0..7).each { |days_ago| play_day(days_ago) } # 8 days in a row, today included

    streak = PlayStreak.new(@user, today: today)
    assert_equal 8, streak.days
    assert_equal 30, streak.coins # 10 + 20
    assert_equal [14, 40], streak.next_milestone
  end

  test "after a break, a new streak can earn the bonuses again" do
    [10, 9, 8].each { |days_ago| play_day(days_ago) } # 3 days, then a break
    [2, 1, 0].each { |days_ago| play_day(days_ago) }  # 3 more days

    assert_equal 20, PlayStreak.new(@user, today: today).coins
  end

  test "the milestone reached today is celebrated" do
    [2, 1, 0].each { |days_ago| play_day(days_ago) }

    streak = PlayStreak.new(@user, today: today)
    assert_equal 10, streak.reward_today
    assert_equal "Day 3 in a row: +10 coins!", ApplicationController.helpers.streak_hint(streak)
  end

  test "before a milestone, the hint shows the next bonus" do
    [2, 1].each { |days_ago| play_day(days_ago) } # not played today yet

    streak = PlayStreak.new(@user, today: today)
    assert_nil streak.reward_today
    assert_equal "1 more day in a row: +10 coins", ApplicationController.helpers.streak_hint(streak)
  end

  test "the streak bonus is added to the coins" do
    [2, 1, 0].each { |days_ago| play_day(days_ago) }

    assert_equal 10, CoinWallet.new(@user).balance # no completed quiz: only the streak bonus
  end

  private

  def today
    DailyMissions.today
  end

  # One answer at noon (Paris) on that day, in its own quiz (5 questions max per quiz)
  def play_day(days_ago)
    date = today - days_ago
    challenge = @user.challenges.create!(category: "Ruby", level: 1)
    answer = challenge.questions.create!(content: "Q?").answers.create!(content: "A", score: 1)
    @user.user_answers.create!(answer: answer,
                               created_at: Time.find_zone(DailyMissions::ZONE).local(date.year, date.month, date.day, 12))
  end

  def play(time)
    answer = @challenge.questions.create!(content: "Q?").answers.create!(content: "A", score: 1)
    @user.user_answers.create!(answer: answer, created_at: time)
  end
end
