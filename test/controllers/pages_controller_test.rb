require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "player@example.com", password: "password123",
                         tama_name: "Tama", level: 1, xp: 30, satisfaction: 5, feeling: "happy")
  end

  test "visitors see the welcome page" do
    get root_url
    assert_response :success
    assert_select ".home"
  end

  test "signed-in players see the dashboard with two gauges and a play button" do
    sign_in @user
    get root_url

    assert_response :success
    assert_select ".gauge", 2
    assert_select '[aria-label="Satisfaction"][aria-valuenow="50"] .gauge__title', text: "GOOD"
    assert_select "form[action=?] button", challenges_path, text: "PLAY"
  end

  test "the feeling above satisfaction follows the rounded gauge percentage" do
    sign_in @user

    { 0 => "SLEEPY", 15 => "SLEEPY", 16 => "HUNGRY", 40 => "HUNGRY",
      41 => "GOOD", 75 => "GOOD", 76 => "HAPPY", 100 => "HAPPY" }.each do |percent, feeling|
      @user.update!(satisfaction: percent / 10.0)
      get root_url

      assert_select %([aria-label="Satisfaction"][aria-valuenow="#{percent}"] .gauge__title), text: feeling
    end
  end

  test "satisfaction starts at 50 percent and loses one point per full eighteen minutes" do
    @user.update!(satisfaction: nil)
    sign_in @user
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="50"]'

    travel_to(@user.created_at + 18.minutes - 1.second, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="50"]'

    travel_to(@user.created_at + 18.minutes, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="49"]'

    travel_to(@user.created_at + 54.minutes, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="47"]'

    travel_to(@user.created_at + 16.hours, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="0"] .gauge__title', text: "SLEEPY"
  end

  test "a full satisfaction gauge reaches zero after exactly thirty hours" do
    @user.update!(satisfaction: 10)
    sign_in @user
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="100"]'

    travel_to(@user.created_at + 30.hours - 1.second, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="1"]'

    travel_to(@user.created_at + 30.hours, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="0"]'
  end

  test "dashboard offers to resume only when a challenge is unfinished" do
    sign_in @user
    get root_url
    assert_select "a[href=?]", resume_challenges_path, count: 0

    challenge = @user.challenges.create!(category: "Ruby", level: 1)
    question = challenge.questions.create!(content: "Question?")
    question.answers.create!(content: "Answer", score: 1)
    get root_url

    assert_select "a[href=?]", resume_challenges_path
  end
  test "the dashboard links to the recaps and the shop and shows the streak" do
    sign_in @user
    get root_url

    assert_select "a[href=?]", recaps_path
    assert_select ".app-navbar .dropdown-menu a[href=?]", shop_path
    assert_select ".dashboard a[href=?]", shop_path, count: 0
    assert_select ".dashboard__streak-number", text: "0"
  end

  test "the recaps page lists only finished quizzes" do
    sign_in @user
    finished = @user.challenges.create!(category: "SQL", level: 1)
    Challenge::QUESTIONS_COUNT.times do
      answer = finished.questions.create!(content: "Q?").answers.create!(content: "A", score: 1)
      @user.user_answers.create!(answer: answer)
    end
    @user.challenges.create!(category: "Ruby", level: 1)

    get recaps_url

    assert_response :success
    assert_select "a[href=?]", recap_challenge_path(finished)
    assert_select ".recaps__note", 1
  end

  test "the shop shows every item" do
    sign_in @user
    get shop_url

    assert_response :success
    assert_select ".shop__item", ShopItem::ITEMS.size
  end
end
