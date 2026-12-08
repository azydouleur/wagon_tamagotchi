class PagesController < ApplicationController
  skip_before_action :authenticate_user!, only: [ :home ]

  def home
  end

  def dashboard
    @tamagotchi_satisfaction = TamagotchiSatisfaction.new(current_user)
    @streak = PlayStreak.new(current_user).days
    @latest_recaps = ReviewList.new(current_user).quizzes.first(2)
    @pending_duels_count = Duel.pending_count_for(current_user)
  end

  # GET /recaps
  # "To review" (questions missed and not passed since), then the finished
  # quizzes grouped by category, each linking to its AI recap.
  def recaps
    @review = ReviewList.new(current_user)
  end

  # GET /shop
  # Items are shown already; buying comes with the reward system.
  def shop
    @items = ShopItem.all
  end
end
