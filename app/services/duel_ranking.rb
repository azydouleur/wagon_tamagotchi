# Duel ranking of every player, computed by Ruby from the finished duels
# (same rules as Duel#points_for: 20 for a win, 10 each for a tie).
# Two queries for the whole ranking, whatever the number of duels.
#
#   ranking = DuelRanking.new
#   ranking.row_for(current_user)  # => Row rank: 2, points: 40, wins: 2, ...
#   ranking.rivals_of(current_user) # => rows of the players already met in a duel
class DuelRanking
  Row = Struct.new(:user, :rank, :points, :wins, :ties, :losses, keyword_init: true) do
    def duels
      wins + ties + losses
    end
  end

  def initialize(users: User.all)
    @users = users.to_a
  end

  # Best first. Same points, same rank (1, 2, 2, 4), like most leaderboards;
  # inside a tie, the player with more wins comes first, then by name.
  def rows
    @rows ||= begin
      sorted = @users.map { |user| build_row(user) }
                     .sort_by { |row| [-row.points, -row.wins, row.user.tama_name.to_s.downcase, row.user.id] }
      sorted.each_with_index do |row, index|
        previous = sorted[index - 1] if index.positive?
        row.rank = previous && previous.points == row.points ? previous.rank : index + 1
      end
    end
  end

  def row_for(user)
    rows.find { |row| row.user.id == user.id }
  end

  # The player and everyone they have met in a duel (finished or not), by rank.
  def rivals_of(user)
    rival_ids = duels.flat_map { |duel| [duel[:challenger_id], duel[:opponent_id]] if duel[:players].include?(user.id) }
                     .compact.uniq
    rows.select { |row| rival_ids.include?(row.user.id) }
  end

  # True while a duel between the two players is not finished (no rematch yet).
  def running_between?(user, other)
    duels.any? { |duel| duel[:players] == [user.id, other.id].sort && !duel[:finished] }
  end

  private

  def build_row(user)
    results = finished_duels.filter_map { |duel| result_for(duel, user.id) }
    wins = results.count(:win)
    ties = results.count(:tie)
    Row.new(user: user, points: wins * Duel::WIN_POINTS + ties * Duel::TIE_POINTS,
            wins: wins, ties: ties, losses: results.count(:loss))
  end

  def result_for(duel, user_id)
    return unless duel[:players].include?(user_id)

    own, rival = duel[:challenger_id] == user_id ? duel[:scores] : duel[:scores].reverse
    return :tie if own == rival

    own > rival ? :win : :loss
  end

  def finished_duels
    duels.select { |duel| duel[:finished] }
  end

  # Every duel with the score of each side; a side counts once all 5 questions are answered.
  def duels
    @duels ||= begin
      list = Duel.pluck(:challenger_id, :opponent_id, :challenger_challenge_id, :opponent_challenge_id)
      stats = quiz_stats(list.flat_map { |row| row.last(2) }.compact)

      list.map do |challenger_id, opponent_id, challenger_quiz, opponent_quiz|
        sides = [stats[challenger_quiz], stats[opponent_quiz]]
        { challenger_id: challenger_id, opponent_id: opponent_id,
          players: [challenger_id, opponent_id].sort,
          finished: sides.all? { |side| side && side[:answered] == Challenge::QUESTIONS_COUNT },
          scores: sides.map { |side| side&.fetch(:correct) } }
      end
    end
  end

  # { challenge_id => { answered: 5, correct: 3 } } in one query
  def quiz_stats(challenge_ids)
    return {} if challenge_ids.empty?

    UserAnswer.joins(answer: :question)
              .where(questions: { challenge_id: challenge_ids })
              .group("questions.challenge_id")
              .pluck(Arel.sql("questions.challenge_id"),
                     Arel.sql("COUNT(DISTINCT questions.id)"),
                     Arel.sql("COUNT(DISTINCT CASE WHEN answers.score = #{Answer::CORRECT_SCORE} THEN questions.id END)"))
              .to_h { |id, answered, correct| [id, { answered: answered, correct: correct }] }
  end
end
