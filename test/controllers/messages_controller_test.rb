require "test_helper"
require_relative "../support/chat_test_helpers"

class MessagesControllerTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers
  include ActiveJob::TestHelper

  setup do
    @user = create_player("player@example.com")
    sign_in @user
    @challenge = build_challenge(@user)
    answer_all_questions(@challenge, @user)
    @llm = use_fake_llm
  end

  teardown { restore_llm }

  test "saves the question, adds an empty Tama bubble and starts the reply job" do
    assert_difference "Chat.count", 1 do
      assert_difference "Message.count", 2 do
        post challenge_chat_messages_path(@challenge),
             params: { message: { content: "What is map?" } }, as: :turbo_stream
      end
    end

    question, placeholder = @challenge.reload.chat.messages.chronological.to_a
    assert question.user?
    assert_equal "What is map?", question.content
    assert placeholder.assistant?
    assert_empty placeholder.content
    assert_enqueued_with(job: ChatReplyJob, args: [ placeholder ])
  end

  test "answers immediately without calling the AI in the request" do
    post challenge_chat_messages_path(@challenge),
         params: { message: { content: "What is map?" } }, as: :turbo_stream

    assert_response :success
    assert_nil @llm.question
  end
  test "the turbo stream response refreshes the composer and the quick replies" do
    post challenge_chat_messages_path(@challenge),
         params: { message: { content: "What is map?" } }, as: :turbo_stream

    assert_turbo_stream action: :replace, target: "chat_composer"
    assert_turbo_stream action: :replace, target: "chat_quick_replies"
  end

  test "the new bubbles are broadcast to the conversation stream" do
    assert_turbo_stream_broadcasts [ @challenge, :chat ], count: 2 do
      post challenge_chat_messages_path(@challenge),
           params: { message: { content: "What is map?" } }, as: :turbo_stream
    end
  end

  test "without Turbo, redirects to the chat page" do
    post challenge_chat_messages_path(@challenge), params: { message: { content: "What is map?" } }

    assert_redirected_to challenge_chat_path(@challenge)
  end

  test "the reply job fills the Tama bubble with the AI answer" do
    perform_enqueued_jobs do
      post challenge_chat_messages_path(@challenge),
           params: { message: { content: "What is map?" } }, as: :turbo_stream
    end

    placeholder = @challenge.reload.chat.messages.chronological.last
    assert_equal "Good question! What do you think `map` returns?", placeholder.content
  end

  test "reuses the same chat for the next questions" do
    perform_enqueued_jobs do
      post challenge_chat_messages_path(@challenge), params: { message: { content: "First" } }
    end

    assert_no_difference "Chat.count" do
      post challenge_chat_messages_path(@challenge), params: { message: { content: "Second" } }
    end
    assert_equal 4, @challenge.reload.chat.messages.count
  end

  test "ignores a role sent in the params" do
    post challenge_chat_messages_path(@challenge),
         params: { message: { content: "Hi", role: "assistant" } }

    assert @challenge.reload.chat.messages.chronological.first.user?
  end

  test "rejects an empty message without starting the job" do
    assert_no_difference "Message.count" do
      post challenge_chat_messages_path(@challenge), params: { message: { content: "   " } }
    end

    assert_redirected_to challenge_chat_path(@challenge)
    assert_no_enqueued_jobs only: ChatReplyJob
  end

  test "refuses a new question while the Tama is still answering" do
    post challenge_chat_messages_path(@challenge), params: { message: { content: "First" } }

    assert_no_difference "Message.count" do
      post challenge_chat_messages_path(@challenge), params: { message: { content: "Again?" } }
    end

    assert_equal "Your Tama is still answering your previous question.", flash[:alert]
  end

  test "redirects to the quiz when the challenge is not completed" do
    unfinished = build_challenge(@user, category: "SQL")

    assert_no_difference "Message.count" do
      post challenge_chat_messages_path(unfinished), params: { message: { content: "Hi" } }
    end

    assert_redirected_to challenge_path(unfinished)
  end

  test "returns 404 for another player's challenge" do
    other = create_player("other@example.com")
    challenge = build_challenge(other)
    answer_all_questions(challenge, other)

    post challenge_chat_messages_path(challenge), params: { message: { content: "Hi" } }

    assert_response :not_found
  end

  test "redirects visitors to the login page" do
    sign_out @user

    post challenge_chat_messages_path(@challenge), params: { message: { content: "Hi" } }

    assert_redirected_to new_user_session_path
  end
end
