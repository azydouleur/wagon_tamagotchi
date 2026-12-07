require "test_helper"
require_relative "../support/chat_test_helpers"

# Success page: challenges#show once every question is answered.
class SuccessPageTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("success@example.com", tama_name: "Pixel")
    sign_in @user
    @challenge = build_challenge(@user)
  end

  test "shows the results, a happy Tama and GREAT JOB after a good score" do
    answer_all_questions(@challenge, @user, correct: 4)

    get challenge_path(@challenge)

    assert_select ".success-page", 1
    assert_select ".results-chip--correct", 4
    assert_select ".results-chip--wrong", 1
    assert_select "h1.success-page__title", "GREAT JOB!"
    assert_select "img.success-page__tama[src*=?]", "tamagotchi_baby_happy"
    assert_select "img.success-page__tama[alt=?]", "Pixel after the quiz"
  end

  test "recaps each question with its result, in quiz order" do
    answer_all_questions(@challenge, @user, correct: 2)

    get challenge_path(@challenge)

    assert_select ".success-recap__item", 5
    assert_select ".success-recap__item:nth-child(1) .success-recap__question", "Question 1?"
    assert_select ".success-recap__item:nth-child(1) .success-recap__verdict", "✓ Correct"
    assert_select ".success-recap__item:nth-child(5) .success-recap__question", "Question 5?"
    assert_select ".success-recap__item:nth-child(5) .success-recap__verdict", "✕ Wrong"
  end

  test "adapts the title and the Tama to a low score" do
    answer_all_questions(@challenge, @user, correct: 1)

    get challenge_path(@challenge)

    assert_select "h1.success-page__title", "KEEP GOING!"
    assert_select "img.success-page__tama[src*=?]", "tamagotchi_baby_normal"
  end

  test "results use the player's current form even for a level one quiz" do
    @user.update!(level: 2)
    answer_all_questions(@challenge, @user, correct: 4)

    get challenge_path(@challenge)

    assert_select "img.success-page__tama[src*=?]", "tamagotchi_teen_full"
  end

  test "SKIP TO RECAP leads to the explanations, CHAT WITH ME to the chat page" do
    answer_all_questions(@challenge, @user)

    get challenge_path(@challenge)

    assert_select ".btn-row a.btn-pixel[href=?]", recap_challenge_path(@challenge), text: "SKIP TO RECAP"
    assert_select ".btn-row a.btn-pixel[href=?]", challenge_chat_path(@challenge), text: "CHAT WITH ME"
  end

  test "the chat is no longer on the success page" do
    answer_all_questions(@challenge, @user)

    get challenge_path(@challenge)

    assert_select ".chat-conversation", 0
  end

  test "shows the quiz, not the success page, while questions remain" do
    get challenge_path(@challenge)

    assert_select ".success-page", 0
    assert_select ".qcm-card__title", "Question 1?"
    assert_select "[data-audio-cue]", count: 0
  end

  test "plays a completion cue only on the first results page after the last verdict" do
    questions = @challenge.questions.order(:id).to_a
    questions[0...-1].each do |question|
      @user.user_answers.create!(answer: question.answers.find_by!(score: 1))
    end

    answer = questions.last.answers.find_by!(score: 0)
    post challenge_user_answers_path(@challenge), params: { user_answer: { answer_id: answer.id } }
    follow_redirect!
    assert_select '[role="status"][data-audio-cue="quiz-wrong"]', text: "Wrong answer."
    assert_select '[data-audio-cue="quiz-complete"]', count: 0

    get challenge_path(@challenge)
    assert_select '.success-page__content[data-audio-cue="quiz-complete"]', count: 1

    get challenge_path(@challenge)
    assert_select '[data-audio-cue="quiz-complete"]', count: 0
  end
end
