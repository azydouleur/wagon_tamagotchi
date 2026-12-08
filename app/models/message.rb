class Message < ApplicationRecord
  USER_ROLE = "user".freeze
  ASSISTANT_ROLE = "assistant".freeze
  ROLES = [ USER_ROLE, ASSISTANT_ROLE ].freeze

  # Protects the AI call (cost + prompt size) from huge user inputs.
  MAX_USER_CONTENT_LENGTH = 300

  belongs_to :chat

  validates :role, inclusion: { in: ROLES }
  # User messages must have content. Assistant messages may start empty:
  # they are created as placeholders and filled while the AI streams.
  validates :content, presence: true, length: { maximum: MAX_USER_CONTENT_LENGTH }, if: :user?

  # Stable ordering for the history (id breaks ties on identical timestamps).
  scope :chronological, -> { order(:created_at, :id) }

  # Every new message appears instantly on the open results page,
  # through Action Cable (no page reload).
  after_create_commit :broadcast_to_conversation

  def user?
    role == USER_ROLE
  end

  def assistant?
    role == ASSISTANT_ROLE
  end

  # Same stream as `turbo_stream_from challenge, :chat` in chats/_conversation.
  # The stream name is signed by Turbo: nobody can subscribe to another player's chat.
  def conversation_stream
    [ chat.challenge, :chat ]
  end

  private

  def broadcast_to_conversation
    broadcast_before_to conversation_stream, target: "chat_quick_replies",
                        partial: "messages/message", locals: { message: self }
  end
end
