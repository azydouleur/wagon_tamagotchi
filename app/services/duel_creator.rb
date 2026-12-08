# Builds the challenger's quiz (random category, challenger's level)
# and the duel that goes with it.
class DuelCreator
  def initialize(challenger:, opponent:, bank: ChallengeBuilder.bank)
    @challenger = challenger
    @opponent = opponent
    @bank = bank
  end

  def call
    # The lock serializes two simultaneous clicks of the same player.
    # If the duel is invalid, the transaction also cancels the new challenge.
    @challenger.with_lock do
      level = LevelProgress.new(@challenger, bank: @bank).level
      challenge = ChallengeBuilder.new(user: @challenger, category: random_category(level),
                                       level: level, bank: @bank).call

      Duel.create!(challenger: @challenger, opponent: @opponent, challenger_challenge: challenge)
    end
  end

  private

  def random_category(level)
    categories = Challenge::CATEGORIES.select do |category|
      @bank.dig(category, level).to_a.size >= Challenge::QUESTIONS_COUNT
    end

    categories.sample || raise(ChallengeBuilder::Error, "Not enough questions")
  end
end
