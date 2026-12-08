# Duel points of a player, separate from XP and coins.
# The future ranking page can reuse this class.
#
#   DuelPoints.new(user).total # => 30
class DuelPoints
  def initialize(user)
    @user = user
  end

  def total
    Duel.involving(@user).sum { |duel| duel.points_for(@user).to_i }
  end
end
