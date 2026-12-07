class TamagotchisController < ApplicationController
  NOTIFICATION_MESSAGES = {
    "GOOD" => "Your Tamagotchi misses you!",
    "HUNGRY" => "Your Tamagotchi is hungry!",
    "SLEEPY" => "Your Tamagotchi is exhausted!"
  }.freeze

  # GET /tamagotchi/edit
  # Small page to rename the pet (opened from the navbar menu).
  def edit
  end

  # PATCH /tamagotchi
  def update
    current_user.tama_name = params.require(:user)[:tama_name].to_s.strip

    if current_user.save(context: :rename)
      redirect_to root_path, notice: "Your Tamagotchi is now called #{current_user.tama_name}."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  # GET /tamagotchi/status
  # Polled by the notification banner. A message is returned only when the
  # feeling got worse since the previous check of this session.
  def status
    satisfaction = TamagotchiSatisfaction.new(current_user)
    current_feeling = satisfaction.feeling

    previous_status = session[:tamagotchi_status] || {}

    previous_feeling = previous_status["feeling"] if
      previous_status["user_id"] == current_user.id

    notification = NOTIFICATION_MESSAGES[current_feeling] if satisfaction.degraded_from?(previous_feeling)

    session[:tamagotchi_status] = {
      "user_id" => current_user.id,
      "feeling" => current_feeling
    }

    response.headers["Cache-Control"] = "no-store"

    render json: {
      feeling: current_feeling,
      percent: satisfaction.percent,
      notification: notification
    }
  end
end
