require "test_helper"

# The chat page of a completed challenge (ChatsController#show).
class ChatConversationTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_player("player@example.com")
    sign_in @user
    @challenge = build_challenge(@user)
  end

  test "shows the conversation on the chat page of a completed challenge" do
    answer_all_questions(@challenge, @user, correct: 2)

    get challenge_chat_path(@challenge)

    assert_response :success
    assert_select ".chat-page__panel .chat-conversation", 1
    assert_select ".chat-bubble--assistant.chat-intro", text: /You missed 3 questions/
    assert_select "form.chat-form[action=?]", challenge_chat_messages_path(@challenge)
    assert_select "textarea[name=?][maxlength=?]", "message[content]", Message::MAX_USER_CONTENT_LENGTH.to_s
  end

  test "subscribes the page to the signed chat stream" do
    answer_all_questions(@challenge, @user)

    get challenge_chat_path(@challenge)

    assert_select "turbo-cable-stream-source[signed-stream-name]", 1
  end

  test "the opening message lists the missed questions with the answer given" do
    answer_all_questions(@challenge, @user, correct: 3) # questions 4 and 5 are wrong

    get challenge_chat_path(@challenge)

    assert_select ".chat-intro__mistakes li", 2
    assert_select ".chat-intro__mistakes li:first-child", text: /Q4\.\s+Question 4\?/
    assert_select ".chat-intro__mistakes li:first-child .chat-intro__given", text: /You answered: Wrong/
    assert_select ".chat-intro", text: /Which one would you like to explore together\?/
  end

  test "one quick reply per missed question sends a ready-made question" do
    answer_all_questions(@challenge, @user, correct: 3)

    get challenge_chat_path(@challenge)

    # Right under the Tama's opening message, inside the scrolling messages
    assert_select "#messages .chat-intro + #chat_quick_replies", 1
    assert_select "#chat_composer .chat-quick-replies", 0
    assert_select ".chat-quick-replies form[action=?]", challenge_chat_messages_path(@challenge), 2
    assert_select ".chat-quick-replies button.chat-quick-reply", text: "Q4"
    assert_select ".chat-quick-replies input[name=?][value*=?]", "message[content]", "question 4? \"Question 4?\" I answered"
  end

  test "a question already asked is marked, the others stay plain" do
    answer_all_questions(@challenge, @user, correct: 3) # Q4 and Q5 are wrong
    Chat.find_or_create_for!(@challenge).messages.create!(
      role: Message::USER_ROLE,
      content: %(Can you help me understand question 4? "Question 4?" I answered "Wrong 0".)
    )

    get challenge_chat_path(@challenge)

    assert_select "button.chat-quick-reply--asked", "Q4 ✓"
    assert_select "button.chat-quick-reply:not(.chat-quick-reply--asked)", "Q5"
  end

  test "once every missed question was asked, the bar suggests going further" do
    answer_all_questions(@challenge, @user, correct: 4) # only Q5 is wrong
    Chat.find_or_create_for!(@challenge).messages.create!(
      role: Message::USER_ROLE,
      content: %(Can you help me understand question 5? "Question 5?" I answered "Wrong 0".)
    )

    get challenge_chat_path(@challenge)

    assert_select "button.chat-quick-reply", ChatsHelper::FOLLOW_UP_QUICK_REPLIES.size
    assert_select "button.chat-quick-reply", text: "What should I learn next?"
  end

  test "a quick reply goes through the normal chat flow" do
    answer_all_questions(@challenge, @user, correct: 3)

    assert_difference "Message.count", 2 do # question + Tama placeholder
      post challenge_chat_messages_path(@challenge),
           params: { message: { content: "Can you help me understand question 4?" } }, as: :turbo_stream
    end
  end

  test "after a perfect score, congratulates and offers to go further" do
    answer_all_questions(@challenge, @user, correct: Challenge::QUESTIONS_COUNT)

    get challenge_chat_path(@challenge)

    assert_select ".chat-intro", text: /Perfect score, 5\/5!/
    assert_select ".chat-intro__mistakes", 0
    assert_select ".chat-quick-replies button.chat-quick-reply", ChatsHelper::FOLLOW_UP_QUICK_REPLIES.size
  end

  test "does not create a chat when the results screen is only viewed" do
    answer_all_questions(@challenge, @user)

    assert_no_difference "Chat.count" do
      get challenge_chat_path(@challenge)
    end
  end

  test "shows stored messages after the greeting, oldest first" do
    answer_all_questions(@challenge, @user)
    chat = Chat.find_or_create_for!(@challenge)
    chat.messages.create!(role: Message::USER_ROLE, content: "What is a migration?")
    chat.messages.create!(role: Message::ASSISTANT_ROLE, content: "It changes the database schema.")

    get challenge_chat_path(@challenge)

    # greeting + 2 stored messages
    assert_select "#messages .chat-bubble", 3
    assert_select "#messages .chat-bubble--user", text: /What is a migration\?/
    assert_match(/What is a migration\?.*It changes the database schema/m, response.body)
  end

  test "shows a typing indicator for an empty assistant message" do
    answer_all_questions(@challenge, @user)
    Chat.find_or_create_for!(@challenge).messages.create!(role: Message::ASSISTANT_ROLE, content: "")

    get challenge_chat_path(@challenge)

    assert_select ".chat-bubble__typing", 1
  end

  test "redirects to the quiz while the challenge is in progress" do
    get challenge_chat_path(@challenge)

    assert_redirected_to challenge_path(@challenge)
  end

  test "renders the Tama's Markdown as safe HTML" do
    answer_all_questions(@challenge, @user)
    chat = Chat.find_or_create_for!(@challenge)
    chat.messages.create!(role: Message::USER_ROLE, content: "Show me map")
    chat.messages.create!(role: Message::ASSISTANT_ROLE, content: "Try **this**:\n\n```ruby\n[1, 2].map { |n| n * 2 }\n```")

    get challenge_chat_path(@challenge)

    assert_select ".chat-bubble--assistant strong", "this"
    assert_select ".chat-bubble--assistant pre code", /map/
  end

  test "shows the player's text as typed, without Markdown" do
    answer_all_questions(@challenge, @user)
    Chat.find_or_create_for!(@challenge)
        .messages.create!(role: Message::USER_ROLE, content: "Is **this** bold?")

    get challenge_chat_path(@challenge)

    assert_select ".chat-bubble--user", text: /\*\*this\*\*/
    assert_select ".chat-bubble--user strong", 0
  end

  test "attaches the auto-scroll controller to the messages list" do
    answer_all_questions(@challenge, @user)

    get challenge_chat_path(@challenge)

    assert_select "#messages[data-controller=?]", "chat-scroll"
  end

  test "escapes HTML written in a message" do
    answer_all_questions(@challenge, @user)
    Chat.find_or_create_for!(@challenge)
        .messages.create!(role: Message::USER_ROLE, content: "<script>alert('x')</script>")

    get challenge_chat_path(@challenge)

    assert_no_match(/<script>alert/, response.body)
  end

  test "sends the message with the Enter key" do
    answer_all_questions(@challenge, @user)

    get challenge_chat_path(@challenge)

    assert_select "form.chat-form[data-controller=?]", "chat-form"
    assert_select "textarea[data-action=?]", "keydown.enter->chat-form#submit"
    assert_select "button[data-chat-form-target=?]", "send"
  end

  test "the quick replies stay under the latest message" do
    answer_all_questions(@challenge, @user)
    chat = Chat.find_or_create_for!(@challenge)
    chat.messages.create!(role: Message::USER_ROLE, content: "What is a migration?")
    chat.messages.create!(role: Message::ASSISTANT_ROLE, content: "It changes the schema.")

    get challenge_chat_path(@challenge)

    assert_select "#messages > #chat_quick_replies:last-child", 1
  end

  private

  def create_player(email)
    User.create!(
      email: email, password: "password123", tama_name: "Tama",
      feeling: "happy", level: 1, xp: 0, satisfaction: 50
    )
  end

  # Same shape as the quiz bank: 5 questions, 4 answers each, 1 correct.
  def build_challenge(user)
    challenge = user.challenges.create!(category: "Ruby", level: 1)
    Challenge::QUESTIONS_COUNT.times do |index|
      question = challenge.questions.create!(content: "Question #{index + 1}?")
      question.answers.create!(content: "Right", score: Answer::CORRECT_SCORE)
      3.times { |i| question.answers.create!(content: "Wrong #{i}", score: 0) }
    end
    challenge
  end

  # Answers every question; the first `correct` ones are answered correctly.
  def answer_all_questions(challenge, user, correct: 3)
    challenge.questions.order(:id).each_with_index do |question, index|
      score = index < correct ? Answer::CORRECT_SCORE : 0
      UserAnswer.create!(user: user, answer: question.answers.find_by!(score: score))
    end
  end
end
