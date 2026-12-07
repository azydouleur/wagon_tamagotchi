# Builds the "Module recap" page from the player's finished quizzes:
#   - to_review: questions whose LATEST attempt was wrong (missed and not passed since);
#     the page shows only the top 5 (`priorities`);
#   - categories: one summary per category (quizzes played, % of correct answers,
#     finished quizzes newest first).
#
# Everything is computed by Ruby from the stored answers (score 1 = correct),
# in a single SQL query, without any AI call.
# The same question is recognised by its text inside a category, because the
# questions are copied from the bank into every new challenge (like QuizSelector).
class ReviewList
  # Questions shown in "To review": the top 5 only, so the list stays short.
  PRIORITY_COUNT = 5

  # A finished quiz. `to_param` lets it go straight into recap_challenge_path(quiz).
  Quiz = Struct.new(:id, :category, :level, :created_at, :score, keyword_init: true) do
    def to_param
      id.to_s
    end
  end

  # A question to revisit; `challenge_id` is the quiz of the latest miss,
  # whose recap page explains it.
  Item = Struct.new(:category, :question, :misses, :last_missed_at, :challenge_id, keyword_init: true)

  Category = Struct.new(:name, :quizzes, :correct, :total, keyword_init: true) do
    def percent
      total.zero? ? 0 : (correct * 100.0 / total).round
    end
  end

  def initialize(user)
    @user = user
  end

  # Finished quizzes, newest first (used by the dashboard and the recap page).
  def quizzes
    @quizzes ||= finished_rows.group_by { |row| row[:challenge_id] }.map do |challenge_id, rows|
      first = rows.first
      Quiz.new(
        id: challenge_id,
        category: first[:category],
        level: first[:level],
        created_at: first[:challenge_created_at],
        score: rows.select { |row| row[:correct] }.map { |row| row[:question] }.uniq.size
      )
    end.sort_by { |quiz| -quiz.id }
  end

  # Every question to revisit, all categories mixed.
  def to_review
    @to_review ||= finished_rows
      .group_by { |row| [row[:category], row[:question]] }
      .filter_map { |(category, question), attempts| review_item(category, question, attempts) }
  end

  def to_review_count
    to_review.size
  end

  # The questions to revisit first: the most missed ones,
  # then the most recently missed.
  def priorities
    by_priority(to_review).first(PRIORITY_COUNT)
  end

  # Category summaries, in the order of Challenge::CATEGORIES.
  def categories
    @categories ||= begin
      rows_by_category = finished_rows.group_by { |row| row[:category] }

      sort_by_category(quizzes.group_by(&:category)).map do |name, category_quizzes|
        rows = rows_by_category.fetch(name, [])
        Category.new(name: name, quizzes: category_quizzes,
                     correct: rows.count { |row| row[:correct] }, total: rows.size)
      end
    end
  end

  private

  # Nil when the latest attempt is correct: the question was passed since.
  def review_item(category, question, attempts)
    attempts = attempts.sort_by { |row| [row[:answered_at], row[:id]] }
    return if attempts.last[:correct]

    Item.new(category: category, question: question,
             misses: attempts.count { |row| !row[:correct] },
             last_missed_at: attempts.last[:answered_at],
             challenge_id: attempts.last[:challenge_id])
  end

  def by_priority(items)
    items.sort_by { |item| [-item.misses, -item.last_missed_at.to_f, item.question] }
  end

  def sort_by_category(hash)
    hash.sort_by { |category, _| Challenge::CATEGORIES.index(category) || Challenge::CATEGORIES.size }
  end

  # Only the answers of finished quizzes (every question answered), so an
  # unfinished quiz never shows up and every link leads to a readable recap.
  def finished_rows
    @finished_rows ||= begin
      rows = answer_rows
      answered = rows.group_by { |row| row[:challenge_id] }
                     .transform_values { |list| list.map { |row| row[:question_id] }.uniq.size }
      rows.select { |row| answered[row[:challenge_id]] >= Challenge::QUESTIONS_COUNT }
    end
  end

  COLUMNS = {
    id: "user_answers.id",
    answered_at: "user_answers.created_at",
    score: "answers.score",
    question_id: "questions.id",
    question: "questions.content",
    challenge_id: "challenges.id",
    category: "challenges.category",
    level: "challenges.level",
    challenge_created_at: "challenges.created_at"
  }.freeze

  def answer_rows
    UserAnswer
      .joins(answer: { question: :challenge })
      .where(user_id: @user.id, challenges: { user_id: @user.id })
      .pluck(*COLUMNS.values.map { |column| Arel.sql(column) })
      .map do |values|
        row = COLUMNS.keys.zip(values).to_h
        row.merge(correct: row[:score] == Answer::CORRECT_SCORE)
      end
  end
end
