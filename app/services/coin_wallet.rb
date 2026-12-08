# Coins of a player, computed by Ruby (no coins column): coins earned with the
# quizzes, the duels (Duel#coins_for), the daily missions (DailyMissions,
# 5 per mission) and the streaks (PlayStreak), minus the price
# of the items bought in the shop (purchases).
# Coins are earned once a quiz is completed:
#   2 coins per right answer + 5 bonus coins for a perfect quiz (5/5 = 15 coins).
# About 5 good quizzes buy a first item of the shop (ShopItem prices: 40 to 300).
#
#   wallet = CoinWallet.new(current_user)
#   wallet.balance             # => 42
#   wallet.missing_for(item)   # => 8 (coins still needed)
class CoinWallet
  COINS_PER_CORRECT_ANSWER = 2
  PERFECT_QUIZ_BONUS = 5

  # Coins won by one completed quiz.
  def self.coins_for_score(score)
    coins = score * COINS_PER_CORRECT_ANSWER
    coins += PERFECT_QUIZ_BONUS if score == Challenge::QUESTIONS_COUNT
    coins
  end

  def initialize(user)
    @user = user
  end

  def balance
    earned - spent
  end

  # Price of every item bought (the catalog is ShopItem, not a table)
  def spent
    @spent ||= owned_keys.sum { |key| ShopItem.find(key)&.price.to_i }
  end

  def owns?(item)
    owned_keys.include?(item.key)
  end

  def can_afford?(item)
    balance >= item.price
  end

  def missing_for(item)
    [ item.price - balance, 0 ].max
  end

  def owned_keys
    @owned_keys ||= @user.purchases.pluck(:item_key)
  end

  def earned
    @earned ||= quiz_coins + duel_coins + DailyMissions.new(@user).coins + PlayStreak.new(@user).coins
  end

  private

  # One SQL query: for each challenge of the player, how many questions were
  # answered and how many correctly. Only completed challenges earn coins.
  # Duel quizzes are excluded: they only pay through duel_coins.
  def quiz_coins
    UserAnswer.joins(answer: :question)
              .where(user_id: @user.id)
              .where.not(questions: { challenge_id: Duel.quiz_ids })
              .group("questions.challenge_id")
              .pluck(Arel.sql("COUNT(DISTINCT questions.id)"),
                     Arel.sql("COUNT(DISTINCT CASE WHEN answers.score = #{Answer::CORRECT_SCORE} THEN questions.id END)"))
              .sum { |answered, correct| answered == Challenge::QUESTIONS_COUNT ? self.class.coins_for_score(correct) : 0 }
  end

  def duel_coins
    Duel.involving(@user).sum { |duel| duel.coins_for(@user) }
  end
end
