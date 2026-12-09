class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: [ :home, :terms ]

  def home
  end

  # GET /terms — static page, linked from the settings
  def terms
  end

  def dashboard
    @tamagotchi_satisfaction = TamagotchiSatisfaction.new(current_user)
    @play_streak = PlayStreak.new(current_user)
    @streak = @play_streak.days
    @daily_missions = DailyMissions.new(current_user).today
    @to_review_count = ReviewList.new(current_user).to_review_count
    @pending_duels_count = Duel.pending_count_for(current_user)
  end

  # GET /recaps
  # "To review" (questions missed and not passed since), then the finished
  # quizzes grouped by category, each linking to its AI recap.
  def recaps
    @review = ReviewList.new(current_user)
  end

  # GET /shop
  # Secret items (Snake hat) only show up once the player has won them.
  def shop
    @items = ShopItem.visible_for(current_user)
  end
end
