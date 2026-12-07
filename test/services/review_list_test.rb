require "test_helper"
require_relative "../support/chat_test_helpers"

class ReviewListTest < ActiveSupport::TestCase
  include ChatTestHelpers

  setup do
    @user = create_player("review@example.com")
  end

  test "a missed question is listed until the player gets it right" do
    first = build_challenge(@user, category: "Ruby")
    answer_all_questions(first, @user, correct: 3) # Question 4 and 5 missed

    items = ReviewList.new(@user).to_review.sort_by(&:question)
    assert_equal ["Question 4?", "Question 5?"], items.map(&:question)
    assert_equal ["Ruby", "Ruby"], items.map(&:category)
    assert_equal [1, 1], items.map(&:misses)
    assert_equal [first.id, first.id], items.map(&:challenge_id)

    retry_quiz = build_challenge(@user, category: "Ruby")
    answer_all_questions(retry_quiz, @user, correct: 5) # passed since

    review = ReviewList.new(@user)
    assert_empty review.to_review
    assert_equal 0, review.to_review_count
  end

  test "counts every miss and links to the latest one" do
    first = build_challenge(@user, category: "Ruby")
    answer_all_questions(first, @user, correct: 4)
    second = build_challenge(@user, category: "Ruby")
    answer_all_questions(second, @user, correct: 4)

    item = ReviewList.new(@user).to_review.sole
    assert_equal "Question 5?", item.question
    assert_equal 2, item.misses
    assert_equal second.id, item.challenge_id
  end

  test "priorities: most missed first, then most recently missed, 5 at most" do
    answer_all_questions(build_challenge(@user, category: "Ruby"), @user, correct: 3)
    answer_all_questions(build_challenge(@user, category: "Ruby"), @user, correct: 4)
    answer_all_questions(build_challenge(@user, category: "SQL"), @user, correct: 0)

    priorities = ReviewList.new(@user).priorities
    assert_equal ReviewList::PRIORITY_COUNT, priorities.size
    assert_equal ["Ruby", "Question 5?", 2], priorities.first.to_h.values_at(:category, :question, :misses)
    assert_equal ["SQL"], priorities.drop(1).map(&:category).uniq # missed after Ruby's Question 4
    assert_equal 6, ReviewList.new(@user).to_review_count
  end

  test "ignores unfinished quizzes and other players" do
    unfinished = build_challenge(@user, category: "SQL")
    question = unfinished.questions.order(:id).first
    UserAnswer.create!(user: @user, answer: question.answers.find_by(score: 0))

    other = create_player("other@example.com")
    answer_all_questions(build_challenge(other, category: "Ruby"), other, correct: 0)

    review = ReviewList.new(@user)
    assert_empty review.quizzes
    assert_empty review.to_review
    assert_empty review.categories
  end

  test "groups finished quizzes by category, newest first, with their score" do
    ruby_old = build_challenge(@user, category: "Ruby")
    answer_all_questions(ruby_old, @user, correct: 5)
    sql = build_challenge(@user, category: "SQL", level: 2)
    answer_all_questions(sql, @user, correct: 2)
    ruby_new = build_challenge(@user, category: "Ruby")
    answer_all_questions(ruby_new, @user, correct: 3)

    review = ReviewList.new(@user)
    assert_equal [ruby_new.id, sql.id, ruby_old.id], review.quizzes.map(&:id)

    ruby, sql_category = review.categories # order of Challenge::CATEGORIES
    assert_equal "Ruby", ruby.name
    assert_equal [ruby_new.id, ruby_old.id], ruby.quizzes.map(&:id)
    assert_equal [3, 5], ruby.quizzes.map(&:score)
    assert_equal 80, ruby.percent # 8 right answers out of 10

    assert_equal "SQL", sql_category.name
    assert_equal 2, sql_category.quizzes.sole.level
    assert_equal 40, sql_category.percent
  end

  test "a quiz goes straight into the recap route" do
    challenge = build_challenge(@user)
    answer_all_questions(challenge, @user)

    quiz = ReviewList.new(@user).quizzes.sole
    assert_equal "/challenges/#{challenge.id}/recap",
                 Rails.application.routes.url_helpers.recap_challenge_path(quiz)
  end
end
