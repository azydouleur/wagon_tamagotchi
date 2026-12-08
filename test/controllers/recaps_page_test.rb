require "test_helper"
require_relative "../support/chat_test_helpers"

# Module recap page: "To review" + quizzes grouped by category (Developer 4).
class RecapsPageTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("recaps@example.com")
    sign_in @user
  end

  test "shows the missed questions first, each linking to its explanation" do
    challenge = build_challenge(@user, category: "Ruby")
    answer_all_questions(challenge, @user, correct: 4)

    get recaps_url

    assert_response :success
    assert_select ".review__item", 1
    assert_select ".review__question", text: /Question 5\?/
    assert_select ".review__misses", text: /Ruby · LV1 · missed 1×/
    assert_select ".review__item a[href=?]", recap_challenge_path(challenge)
    assert_select ".review__subtitle", 0 # 5 questions or fewer: no "top 5" line
  end

  test "with many missed questions, only the top 5 is shown" do
    3.times do |quiz|
      challenge = build_challenge(@user, category: "Ruby")
      challenge.questions.each { |question| question.update!(content: "Ruby #{quiz}.#{question.id}?") }
      answer_all_questions(challenge, @user, correct: 0) # 15 different Ruby questions missed
    end

    get recaps_url

    assert_select ".review__subtitle", text: "Your 5 most missed questions out of 15"
    assert_select ".review__item", ReviewList::PRIORITY_COUNT
  end

  test "says all clear when nothing is left to review" do
    answer_all_questions(build_challenge(@user), @user, correct: 5)

    get recaps_url

    assert_select ".review__clear"
    assert_select ".review__item", 0
  end

  test "groups the quizzes by category and folds the older ones" do
    7.times { answer_all_questions(build_challenge(@user, category: "Ruby"), @user, correct: 5) }
    answer_all_questions(build_challenge(@user, category: "SQL"), @user, correct: 5)

    get recaps_url

    assert_select ".recap-category", 2
    assert_select ".recap-category__name", text: "Ruby"
    # "Question n?" from the test helper is not in the real bank: 0% of it mastered
    assert_select ".recap-category__stats", text: /7 quizzes · 0% mastered/
    assert_select ".recap-category__more .recaps__note", 2 # 7 Ruby quizzes: 5 shown + 2 folded
    assert_select ".recaps__note", 8
  end

  test "shows the empty state before the first finished quiz" do
    get recaps_url

    assert_select ".subpage__empty"
    assert_select ".review", 0
  end
end
