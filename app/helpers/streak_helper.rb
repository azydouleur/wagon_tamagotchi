module StreakHelper
  # One line under the flame: the bonus won today, or the next one to win.
  def streak_hint(streak)
    if (coins = streak.reward_today)
      "Day #{streak.days} in a row: +#{coins} coins!"
    elsif (milestone = streak.next_milestone)
      day, coins = milestone
      "#{pluralize(day - streak.days, 'more day')} in a row: +#{coins} coins"
    end
  end
end
