module ChatsHelper
  # Only these tags survive in the Tama's answers (whitelist, defense in depth).
  MARKDOWN_TAGS = %w[p br strong em code pre ul ol li blockquote a].freeze
  MARKDOWN_ATTRIBUTES = %w[href].freeze

  # Converts the Markdown written by the AI into safe HTML:
  # 1. Redcarpet escapes any HTML the AI wrote (escape_html) and only keeps
  #    http/https/mailto links (safe_links_only);
  # 2. sanitize keeps only the whitelisted tags and attributes.
  # Never `raw` or `html_safe` on AI output without this.
  def chat_markdown(text)
    renderer = Redcarpet::Render::HTML.new(escape_html: true, safe_links_only: true, hard_wrap: true)
    markdown = Redcarpet::Markdown.new(renderer, fenced_code_blocks: true, no_intra_emphasis: true, lax_spacing: true)

    sanitize(markdown.render(text.to_s), tags: MARKDOWN_TAGS, attributes: MARKDOWN_ATTRIBUTES)
  end

  # User validations are currently commented out, so tama_name can be blank.
  def tama_name_for(user)
    user.tama_name.presence || "Tama"
  end

  # Messages of the challenge's chat, oldest first.
  # No chat yet (nothing sent so far) -> empty relation, no SQL query.
  def chat_messages_for(challenge)
    chat = challenge.chat
    chat ? chat.messages.chronological : Message.none
  end

  # A question the player got wrong, for the opening message of the chat
  Mistake = Struct.new(:number, :question, :given_answer, keyword_init: true)

  # The player's wrong answers, in quiz order (number = position in the quiz).
  # Computed by Ruby from the answers (Answer#correct?), never by the AI.
  # One query: questions with their answers and the player's choice.
  def chat_mistakes(challenge)
    challenge.questions.order(:id).includes(answers: :user_answer).each_with_index.filter_map do |question, index|
      chosen = question.answers.find { |answer| answer.user_answer.present? }
      next if chosen.nil? || chosen.correct?

      Mistake.new(number: index + 1, question: question.content, given_answer: chosen.content)
    end
  end

  # Text sent by a quick reply button: the AI gets the question and the answer given.
  def mistake_quick_reply(mistake)
    %(Can you help me understand question #{mistake.number}? "#{mistake.question}" I answered "#{mistake.given_answer}".)
  end

  # Quick replies to go further: after a perfect score, or once every
  # missed question has been asked
  FOLLOW_UP_QUICK_REPLIES = [
    "Give me a harder example on this topic",
    "What should I learn next?"
  ].freeze

  # Texts the player already sent in this chat (one query). A quick reply is
  # "asked" when its exact text is among them: the text always comes from
  # mistake_quick_reply, so the comparison is reliable.
  def sent_contents(challenge)
    chat = challenge.chat
    chat ? chat.messages.where(role: Message::USER_ROLE).pluck(:content).to_set : Set.new
  end
end
