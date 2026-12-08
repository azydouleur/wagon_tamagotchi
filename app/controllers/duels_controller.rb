class DuelsController < ApplicationController
  # Technical protection against repeated clicks or scripts
  rate_limit to: 5, within: 1.minute, only: :create,
             by: -> { current_user.id },
             with: -> { redirect_to duels_path, status: :see_other, alert: "Slow down a little! Try again in a minute." }

  # GET /duels
  # Ranking at the top (the player + their rivals), then the player's duels.
  def index
    @ranking = DuelRanking.new
    @me = @ranking.row_for(current_user)
    @rivals = @ranking.rivals_of(current_user)
    @duels = Duel.involving(current_user).includes(:challenger, :opponent).order(id: :desc)
  end

  # GET /duels/new
  # Temporary player list, until the ranking page exists.
  def new
    @players = User.where.not(id: current_user.id).order(:tama_name, :id)
  end

  # POST /duels?opponent_id=
  def create
    opponent = User.where.not(id: current_user.id).find(params[:opponent_id])
    duel = DuelCreator.new(challenger: current_user, opponent: opponent).call

    redirect_to challenge_path(duel.challenger_challenge), status: :see_other
  rescue ActiveRecord::RecordInvalid => e
    redirect_to duels_path, status: :see_other, alert: e.record.errors.full_messages.to_sentence
  rescue ChallengeBuilder::Error
    redirect_to duels_path, status: :see_other, alert: "Could not start a duel. Please try again."
  end

  # POST /duels/:id/play
  # Opens the player's own quiz. There is no way to decline a duel.
  def play
    # Scoped to the player: someone else's duel -> 404
    duel = Duel.involving(current_user).find(params[:id])
    challenge = duel.challenge_for(current_user) || duel.start_opponent_challenge!

    redirect_to challenge_path(challenge), status: :see_other
  end
end
