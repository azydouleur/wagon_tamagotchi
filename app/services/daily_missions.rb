# Daily missions: 3 missions a day, the same for every player, picked from the
# date (no table, no migration). Progress and rewards are computed by Ruby from
# the player's answers and chat messages of that day, like the coins.
#
#   missions = DailyMissions.new(current_user)
#   missions.today            # => [Mission "Finish 2 quizzes" 1/2, ...]
#   missions.coins            # => 5 coins per mission completed, every day so far
#
# Days follow the Paris clock, so the missions change at midnight in France.
class DailyMissions
  REWARD = 5
  PER_DAY = 3
  ZONE = "Europe/Paris".freeze

  # Order matters: a day takes 3 missions in a row (see .keys_for), and this
  # order never puts the two "quiz count" missions on the same day.
  MISSIONS = {
    "finish_two" => { title: "Finish 2 quizzes", goal: 2 },
    "perfect" => { title: "Get a perfect 5/5", goal: 1 },
    "ask_tama" => { title: "Ask your Tama a question", goal: 1 },
    "ten_right" => { title: "Answer 10 questions right", goal: 10 },
    "fix_mistake" => { title: "Get a missed question right", goal: 1 }
  }.freeze

  # Can be turned off in tests that check exact coin amounts (test_helper).
  cattr_accessor :rewards_enabled, default: true

  Mission = Struct.new(:key, :title, :goal, :progress, keyword_init: true) do
    def done?
      progress >= goal
    end

    # "1/2", never "3/2"
    def progress_label
      "#{[progress, goal].min}/#{goal}"
    end
  end

  # The 3 missions of a date: a sliding window over MISSIONS, one step a day.
  def self.keys_for(date)
    MISSIONS.keys.rotate(date.jd % MISSIONS.size).first(PER_DAY)
  end

  def self.today
    Time.current.in_time_zone(ZONE).to_date
  end

  def initialize(user, today: self.class.today)
    @user = user
    @today = today
  end

  def today
    missions_for(@today)
  end

  def completed_today
    today.count(&:done?)
  end

  # Coins won with the missions of every day played so far.
  def coins
    return 0 unless rewards_enabled

    played_days.sum { |date| missions_for(date).count(&:done?) } * REWARD
  end

  def missions_for(date)
    self.class.keys_for(date).map { |key| mission(key, date) }
  end

  # Any mission on any day, even when it is not one of that day's 3.
  def mission(key, date = @today)
    Mission.new(key: key, **MISSIONS.fetch(key), progress: progress(key, date))
  end

  private

  def progress(key, date)
    case key
    when "finish_two" then finished_quizzes_on(date).size
    when "perfect" then finished_quizzes_on(date).count { |quiz| quiz[:correct] == Challenge::QUESTIONS_COUNT }
    when "ask_tama" then question_days.count(date)
    when "ten_right" then answers.count { |row| row[:day] == date && row[:correct] }
    when "fix_mistake" then fixed_mistakes_on(date)
    end
  end

  def played_days
    (answers.map { |row| row[:day] } + question_days).uniq
  end

  # A quiz counts on the day of its 5th answer.
  def finished_quizzes_on(date)
    @finished_quizzes ||= answers.group_by { |row| row[:challenge_id] }.filter_map do |_challenge_id, rows|
      next if rows.map { |row| row[:question_id] }.uniq.size < Challenge::QUESTIONS_COUNT

      { day: rows.max_by { |row| row[:answered_at] }[:day], correct: rows.count { |row| row[:correct] } }
    end
    @finished_quizzes.select { |quiz| quiz[:day] == date }
  end

  # Right answers of that day to a question (same text, same category)
  # that the player had answered wrong before.
  def fixed_mistakes_on(date)
    answers.group_by { |row| [row[:category], row[:question]] }.values.count do |attempts|
      attempts = attempts.sort_by { |row| row[:answered_at] }
      attempts.each_with_index.any? do |row, index|
        row[:day] == date && row[:correct] && attempts.first(index).any? { |before| !before[:correct] }
      end
    end
  end

  def answers
    @answers ||= UserAnswer
      .joins(answer: { question: :challenge })
      .where(user_id: @user.id)
      .pluck(Arel.sql("user_answers.created_at"), Arel.sql("answers.score"), Arel.sql("questions.id"),
             Arel.sql("questions.content"), Arel.sql("challenges.id"), Arel.sql("challenges.category"))
      .map do |answered_at, score, question_id, question, challenge_id, category|
        { answered_at: answered_at, day: day_of(answered_at), correct: score == Answer::CORRECT_SCORE,
          question_id: question_id, question: question, challenge_id: challenge_id, category: category }
      end
  end

  # One entry per message the player sent to their Tama (role chosen by the app).
  def question_days
    @question_days ||= Message
      .joins(chat: :challenge)
      .where(role: Message::USER_ROLE, challenges: { user_id: @user.id })
      .pluck(Arel.sql("messages.created_at"))
      .map { |time| day_of(time) }
  end

  def day_of(time)
    time.in_time_zone(ZONE).to_date
  end
end
