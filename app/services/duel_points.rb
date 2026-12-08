# Duel points of a player, separate from XP and coins.
# Same calculation as the ranking page (DuelRanking), so both always agree.
#
#   DuelPoints.new(user).total # => 30
class DuelPoints
  def initialize(user)
    @user = user
  end

  def total
    DuelRanking.new(users: [@user]).row_for(@user).points
  end
end
