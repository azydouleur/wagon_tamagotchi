class TamagotchiSatisfaction
  STARTING_SCORE = 5
  MAX_SCORE = 10
  # One percentage point per interval takes 30 hours to empty a full gauge.
  INACTIVITY_INTERVAL = 18.minutes.to_i
  INACTIVITY_PENALTY = BigDecimal("0.1")
  FEELING_RANK = {
    "SLEEPY" => 0,
    "HUNGRY" => 1,
    "GOOD" => 2,
    "HAPPY" => 3
  }.freeze

  def initialize(user)
    @user = user
  end

  def percent
    @percent ||= (score_at(Time.current) * 100 / MAX_SCORE.to_f).round
  end

  def feeling
    case percent
    when 0..15 then "SLEEPY"
    when 16..40 then "HUNGRY"
    when 41..75 then "GOOD"
    else "HAPPY"
    end
  end

  def degraded_from?(previous_feeling)
    return false unless FEELING_RANK.key?(previous_feeling)

    FEELING_RANK[feeling] < FEELING_RANK[previous_feeling]
  end

  def activity_at(excluding_challenge_id: nil)
    return last_completed_at(excluding_challenge_id) || @user.created_at if excluding_challenge_id

    @activity_at ||= last_completed_at(nil) || @user.created_at
  end

  def reward_completion!(challenge, at:)
    score = score_at(at, excluding_challenge_id: challenge.id)
    @user.update!(satisfaction: [score + 1, MAX_SCORE].min)
  end

  private

  def score_at(time, excluding_challenge_id: nil)
    # The stored score is the balance at the last completed quiz.
    last_activity_at = activity_at(excluding_challenge_id: excluding_challenge_id)
    elapsed_intervals = [time - last_activity_at, 0].max.div(INACTIVITY_INTERVAL)
    starting_balance = (@user.satisfaction || STARTING_SCORE).clamp(0, MAX_SCORE)
    [starting_balance - (elapsed_intervals * INACTIVITY_PENALTY), 0].max
  end

  def last_completed_at(excluding_challenge_id)
    challenges = @user.challenges
    challenges = challenges.where.not(id: excluding_challenge_id) if excluding_challenge_id

    # A completed quiz contains exactly five questions, each with a saved response.
    completed_at = Arel.sql("MAX(user_answers.created_at)")
    challenges.left_joins(questions: :answers)
              .joins(<<~SQL.squish)
                LEFT JOIN user_answers ON user_answers.answer_id = answers.id
                AND user_answers.user_id = challenges.user_id
              SQL
              .group("challenges.id")
              .having("COUNT(DISTINCT questions.id) = ?", Challenge::QUESTIONS_COUNT)
              .having("COUNT(DISTINCT questions.id) FILTER (WHERE user_answers.id IS NOT NULL) = ?", Challenge::QUESTIONS_COUNT)
              .order(completed_at.desc)
              .pick(completed_at)
  end
end
