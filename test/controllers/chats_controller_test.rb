require "test_helper"
require_relative "../support/chat_test_helpers"

class ChatsControllerTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("player@example.com")
    sign_in @user
    @challenge = build_challenge(@user, category: "Ruby")
  end

  test "shows the chat page of a completed challenge" do
    @user.update!(level: 3)
    answer_all_questions(@challenge, @user, correct: 2)

    get challenge_chat_path(@challenge)

    assert_response :success
    assert_select "h1", "Chat"
    assert_select ".qcm-card, .qcm-card__theme, .qcm-card__counter", 0
    # The results are no longer above the chat: they are in the opening message
    assert_select ".success-recap__item", 0
    assert_select ".chat-page__subtitle", "Ruby · 2/5"
    assert_select ".chat-conversation", 1
    assert_select "img.chat-page__tama--adult[src*=?]", "tamagotchi_adult_normal"
  end

  test "the NEXT button leads to the explanations" do
    answer_all_questions(@challenge, @user)

    get challenge_chat_path(@challenge)

    assert_select "a.btn-pixel[href=?]", recap_challenge_path(@challenge), text: "NEXT"
  end

  test "viewing the page does not create a chat" do
    answer_all_questions(@challenge, @user)

    assert_no_difference "Chat.count" do
      get challenge_chat_path(@challenge)
    end
  end

  test "redirects to the quiz when the challenge is not completed" do
    get challenge_chat_path(@challenge)

    assert_redirected_to challenge_path(@challenge)
  end

  test "returns 404 for another player's challenge" do
    other = create_player("other@example.com")
    challenge = build_challenge(other)
    answer_all_questions(challenge, other)

    get challenge_chat_path(challenge)

    assert_response :not_found
  end

  test "redirects visitors to the login page" do
    sign_out @user

    get challenge_chat_path(@challenge)

    assert_redirected_to new_user_session_path
  end
end
