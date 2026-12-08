# Counts how many days in a row the player has answered at least one question,
# and the bonus coins of the streak (added to CoinWallet, computed by Ruby).
# The streak still counts if the player has not played yet today.
# Days follow the Paris clock, like the daily missions.
#
#   streak = PlayStreak.new(user)
#   streak.days            # => 3
#   streak.reward_today    # => 10 (day 3 reached today), nil otherwise
#   streak.next_milestone  # => [7, 20] (day 7 gives 20 coins)
#   streak.coins           # => every streak bonus won so far
class PlayStreak
  # Day reached in a row => bonus coins. Each streak earns them once;
  # after a break, a new streak can earn them again.
  MILESTONES = { 3 => 10, 7 => 20, 14 => 40 }.freeze

  def initialize(user, today: DailyMissions.today)
    @user = user
    @today = today
  end

  def days
    day = played_today? ? @today : @today - 1
    streak = 0

    while played_days.include?(day)
      streak += 1
      day -= 1
    end

    streak
  end

  def played_today?
    played_days.include?(@today)
  end

  # Coins of the milestone reached today (to celebrate it), nil otherwise.
  def reward_today
    MILESTONES[days] if played_today?
  end

  # [day, coins] of the next milestone, nil after the last one.
  def next_milestone
    MILESTONES.find { |day, _coins| day > days }
  end

  # Bonus of every streak so far: a 8-day streak earned day 3 (10) + day 7 (20).
  def coins
    streak_lengths.sum do |length|
      MILESTONES.sum { |day, coins| length >= day ? coins : 0 }
    end
  end

  private

  def played_days
    @played_days ||= @user.user_answers.pluck(:created_at)
                          .map { |time| time.in_time_zone(DailyMissions::ZONE).to_date }
                          .to_set
  end

  # Lengths of every run of consecutive days, e.g. [3, 1, 8]
  def streak_lengths
    played_days.sort.chunk_while { |day, next_day| next_day == day + 1 }.map(&:size)
  end
end
