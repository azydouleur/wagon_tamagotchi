require "test_helper"

class UserAnswersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(email: "player@example.com", password: "password123",
                         tama_name: "Tama", level: 1, xp: 0, satisfaction: 5, feeling: "happy")
    @challenge = @user.challenges.create!(category: "Ruby", level: 1)
    @question = @challenge.questions.create!(content: "Which method transforms each element?")
    @correct_answer = @question.answers.create!(content: "Map", score: 1)
    @wrong_answer = @question.answers.create!(content: "Each", score: 0)
    sign_in @user
  end

  test "anonymous visitors are redirected to login" do
    sign_out @user
    post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @correct_answer.id } }
    assert_redirected_to new_user_session_url
  end

  test "a correct answer is saved and gives 10 XP" do
    assert_difference "UserAnswer.count", 1 do
      assert_difference -> { @user.reload.xp }, 10 do
        post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @correct_answer.id } }
      end
    end
    assert_redirected_to challenge_url(@challenge)
  end

  test "a wrong answer is saved and gives no XP" do
    assert_difference "UserAnswer.count", 1 do
      assert_no_difference -> { @user.reload.xp } do
        post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @wrong_answer.id } }
      end
    end
  end

  test "a completed quiz with no correct answers rewards satisfaction and resets inactivity" do
    wrong_answers = [@wrong_answer] + add_wrong_answers
    travel_to(@user.created_at + 5.minutes, with_usec: true)

    wrong_answers[0...-1].each do |answer|
      post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: answer.id } }
    end
    assert_equal 5, @user.reload.satisfaction

    first_completion_at = @user.created_at + 3.hours
    travel_to(first_completion_at, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="40"] .gauge__title', text: "HUNGRY"

    last_answer_params = { user_answer: { answer_id: wrong_answers.last.id } }
    assert_no_difference -> { @user.reload.xp } do
      post challenge_user_answers_url(@challenge), params: last_answer_params
    end
    assert @challenge.reload.completed?
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="50"] .gauge__title', text: "GOOD"

    assert_no_difference -> { @user.reload.satisfaction } do
      post challenge_user_answers_url(@challenge), params: last_answer_params
    end

    travel_to(first_completion_at + 18.minutes - 1.second, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="50"]'

    second_completion_at = first_completion_at + 18.minutes
    travel_to(second_completion_at, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="49"]'

    next_challenge = @user.challenges.create!(category: "Ruby", level: 1)
    add_wrong_answers(next_challenge, count: Challenge::QUESTIONS_COUNT).each do |answer|
      post challenge_user_answers_url(next_challenge), params: { user_answer: { answer_id: answer.id } }
    end
    assert next_challenge.reload.completed?
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="59"]'

    travel_to(second_completion_at + 17.minutes, with_usec: true)
    get root_url
    assert_select '[aria-label="Satisfaction"][aria-valuenow="59"]'
  end

  test "finishing a quiz caps satisfaction at 100 percent" do
    @user.update!(satisfaction: 9.5)

    ([@wrong_answer] + add_wrong_answers).each do |answer|
      post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: answer.id } }
    end

    assert_equal 10, @user.reload.satisfaction
  end

  test "answering the same question twice does not save again nor give XP twice" do
    post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @correct_answer.id } }

    assert_no_difference "UserAnswer.count" do
      assert_no_difference -> { @user.reload.xp } do
        post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @correct_answer.id } }
      end
    end
    assert_equal "This question was already answered.", flash[:alert]
  end

  test "an answer from another user's challenge is rejected" do
    other_user = User.create!(email: "other@example.com", password: "password123",
                              tama_name: "Other", level: 1, xp: 0, satisfaction: 5, feeling: "happy")
    other_challenge = other_user.challenges.create!(category: "Ruby", level: 1)
    other_question = other_challenge.questions.create!(content: "Another question")
    other_answer = other_question.answers.create!(content: "Map", score: 1)

    assert_no_difference "UserAnswer.count" do
      post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: other_answer.id } }
    end
    assert_equal "Please choose an answer.", flash[:alert]
  end

  test "submitting without choosing an answer saves nothing" do
    assert_no_difference "UserAnswer.count" do
      post challenge_user_answers_url(@challenge)
    end
    assert_equal "Please choose an answer.", flash[:alert]
  end

  test "the validated answer is shown in color before the next question" do
    add_wrong_answers
    post challenge_user_answers_url(@challenge), params: { user_answer: { answer_id: @wrong_answer.id } }
    follow_redirect!

    assert_select ".qcm-answer--wrong .qcm-answer__input[checked][disabled]"
    assert_select "[data-controller=next-question]"

    get challenge_url(@challenge)
    assert_select "[data-controller=next-question]", 0
    assert_select ".qcm-card__title", "Practice question 1?"
  end

  private

  def add_wrong_answers(challenge = @challenge, count: Challenge::QUESTIONS_COUNT - 1)
    Array.new(count) do |index|
      question = challenge.questions.create!(content: "Practice question #{index + 1}?")
      question.answers.create!(content: "Wrong answer", score: 0)
    end
  end
end
