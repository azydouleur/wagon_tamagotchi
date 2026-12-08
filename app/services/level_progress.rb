# Level and XP gauge of a player, computed by Ruby from the quiz history.
# A level is passed once every question of that level (all categories) has been
# answered correctly at least once.
class LevelProgress
  def initialize(user, bank: ChallengeBuilder.bank)
    @user = user
    @bank = bank
  end

  # First level that is not fully mastered, capped at the last level.
  def level
    @level ||= Challenge::LEVELS.find { |level| !passed?(level) } || Challenge::LEVELS.max
  end

  # Share of the current level already mastered. Rounded down: 100 means all of it.
  def percent
    total = questions(level).size
    return 0 if total.zero?

    mastered(level).size * 100 / total
  end

  def sync!
    @user.update!(level: level)
  end

  private

  def passed?(level)
    mastered(level).size == questions(level).size
  end

  # A question is identified by [category, content]: each challenge has its own copy.
  def questions(level)
    @bank.flat_map do |category, levels|
      levels[level].to_a.map { |entry| [ category, entry["question"] ] }
    end.uniq
  end

  def mastered(level)
    correct = @user.user_answers
                   .joins(answer: { question: :challenge })
                   .where(answers: { score: Answer::CORRECT_SCORE }, challenges: { level: level })
                   .where.not(challenges: { id: Duel.quiz_ids })
                   .pluck("challenges.category", "questions.content")

    questions(level) & correct
  end
end
