# Asynchronous quiz duel between two players.
# Points and coins are computed by Ruby from the stored answers.
class Duel < ApplicationRecord
  WIN_POINTS = 20
  TIE_POINTS = 10
  WIN_COINS = 10
  TIE_COINS = 5

  belongs_to :challenger, class_name: "User"
  belongs_to :opponent, class_name: "User"
  belongs_to :challenger_challenge, class_name: "Challenge"
  belongs_to :opponent_challenge, class_name: "Challenge", optional: true

  validate :opponent_is_another_player
  validate :no_unfinished_duel_between_players, on: :create
  # Real-time badge on the challenged player's home page
  after_create_commit :broadcast_badge

  scope :involving, ->(user) { where(challenger: user).or(where(opponent: user)) }

  # Duels the player was challenged to and has not completed yet
  def self.pending_count_for(user)
    where(opponent: user).count { |duel| !duel.played_by?(user) }
  end

  def self.for_challenge(challenge)
    where(challenger_challenge: challenge).or(where(opponent_challenge: challenge)).first
  end

  # Ids of every quiz played as a duel: they give no XP and no regular coins
  def self.quiz_ids
    pluck(:challenger_challenge_id, :opponent_challenge_id).flatten.compact
  end

  def challenge_for(user)
    user == challenger ? challenger_challenge : opponent_challenge
  end

  def rival_of(user)
    user == challenger ? opponent : challenger
  end

  def played_by?(user)
    challenge_for(user)&.completed? || false
  end

  def finished?
    played_by?(challenger) && played_by?(opponent)
  end

  # 20 for a win, 10 each for a tie, 0 for a loss, nil while the duel is running
  def points_for(user)
    return unless finished?

    own_score = challenge_for(user).score
    rival_score = challenge_for(rival_of(user)).score
    return TIE_POINTS if own_score == rival_score

    own_score > rival_score ? WIN_POINTS : 0
  end

  # 10 for a win, 5 each for a tie, 0 for a loss or while the duel is running
  def coins_for(user)
    case points_for(user)
    when WIN_POINTS then WIN_COINS
    when TIE_POINTS then TIE_COINS
    else 0
    end
  end

  # Gives the challenged player the same questions and answers.
  # The lock prevents a double click from creating two copies.
  def start_opponent_challenge!
    with_lock do
      next opponent_challenge if opponent_challenge

      copy = copy_challenge(challenger_challenge, opponent)
      update!(opponent_challenge: copy)
      copy
    end
  end

  private

  def copy_challenge(source, user)
    copy = Challenge.create!(user: user, category: source.category, level: source.level)

    source.questions.order(:id).each do |question|
      new_question = copy.questions.create!(content: question.content)
      question.answers.order(:id).each do |answer|
        new_question.answers.create!(content: answer.content, score: answer.score)
      end
    end

    copy
  end

  def opponent_is_another_player
    errors.add(:base, "You cannot challenge yourself") if challenger_id == opponent_id
  end

  def no_unfinished_duel_between_players
    return if challenger.nil? || opponent.nil?

    between = Duel.where(challenger: challenger, opponent: opponent)
                  .or(Duel.where(challenger: opponent, opponent: challenger))
    errors.add(:base, "A duel with this player is still running") unless between.all?(&:finished?)
  end

  def broadcast_badge
    broadcast_replace_to [ opponent, :duels ], target: "duel-badge", partial: "duels/badge",
                         locals: { count: Duel.pending_count_for(opponent) }
  end
end
