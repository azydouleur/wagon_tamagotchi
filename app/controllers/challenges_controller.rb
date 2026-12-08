class ChallengesController < ApplicationController
  # Every action works on a challenge owned by the logged-in user,
  # so a player can never open someone else's quiz.
  before_action :set_challenge, only: %i[show recap explanation replay]
  before_action :require_completed_challenge, only: %i[recap explanation replay]

  # POST /challenges
  # Builds an adaptive challenge using the player's quiz history to choose the difficulty.
  def create
    @challenge = ChallengeBuilder.next_for(user: current_user)

    if @challenge
      redirect_to challenge_path(@challenge)
    else
      redirect_to root_path, alert: "Could not start a challenge. Please try again."
    end
  rescue ChallengeBuilder::Error, ActiveRecord::RecordInvalid
    redirect_to root_path, alert: "Could not start a challenge. Please try again."
  end

  # GET /challenges/resume
  # Sends the player back to their unfinished challenge, if any.
  # No difficulty logic here: resuming never builds a new challenge.
  def resume
    challenge = ResumableChallenge.for(current_user)

    if challenge
      redirect_to challenge_path(challenge)
    else
      redirect_to root_path, alert: "You have no challenge to resume."
    end
  end

  # GET /challenges/:id
  # Shows the first unanswered question, or the results once every question is answered.
  # The quiz logic lives in the Challenge model (current_question, completed?, score).
  def show
    @questions = @challenge.questions.order(:id).includes(:answers)
    @answered = @challenge.user_answers.find_by(id: flash[:answered_id])&.answer
    if @answered
      @current_question = @answered.question
      # The verdict is shown before the results page plays its completion sound.
      flash.keep(:quiz_completed_id) if flash[:quiz_completed_id] == @challenge.id
      return
    end
    @current_question = @challenge.current_question
    @completed = @challenge.completed?
    return unless @completed

    # One boolean per question, in order: true = correct, false = wrong
    correct_question_ids = @challenge.correct_answers.pluck("answers.question_id")
    @results = @questions.map { |question| correct_question_ids.include?(question.id) }
    @score = @challenge.score
    @duel = Duel.for_challenge(@challenge)
  end

  # GET /challenges/:id/recap
  def recap
  end

  # GET /challenges/:id/explanation
  # Content of the Turbo Frame of the explanation page.
  def explanation
    @explanation = RecapWriter.new(@challenge).call
  rescue RecapWriter::Error
    @explanation = nil
  end

  # POST /challenges/:id/replay
  # "PLAY AGAIN": a new challenge in the same category and level.
  def replay
    challenge = ChallengeBuilder.new(user: current_user, category: @challenge.category,
                                     level: @challenge.level, bank: replay_bank).call

    redirect_to challenge_path(challenge)
  rescue ChallengeBuilder::Error, ActiveRecord::RecordInvalid
    redirect_to root_path, alert: "Could not start a challenge. Please try again."
  end

  private

  def set_challenge
    @challenge = current_user.challenges.find(params[:id])
  end

  def require_completed_challenge
    return if @challenge.completed?

    redirect_to challenge_path(@challenge), alert: "Finish the challenge first."
  end

  def replay_bank
    QuizSelector.new(user: current_user, category: @challenge.category, level: @challenge.level)
                .call(allow_review: true)
  rescue QuizSelector::InsufficientQuestions
    ChallengeBuilder.bank
  end
end
