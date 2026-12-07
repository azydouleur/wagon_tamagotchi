# Gauges and texts of the dashboard.
module DashboardHelper
  # XP gauge: share of the current level's questions already answered correctly
  def xp_percent(user)
    LevelProgress.new(user).percent
  end

  # What the pet says in its speech bubble, depending on its mood
  TAMA_SPEECH = {
    "SLEEPY" => "Zzz… play with me?",
    "HUNGRY" => "I'm hungry! One quiz?",
    "GOOD" => "Ready for a quiz?",
    "HAPPY" => "Yay! Best day ever!"
  }.freeze

  def tama_speech(feeling)
    TAMA_SPEECH.fetch(feeling, TAMA_SPEECH["GOOD"])
  end

  # Short date for the recap notes: "today", "yesterday" or "3 Dec"
  def recap_day(time)
    date = time.to_date
    return "today" if date == Date.current
    return "yesterday" if date == Date.yesterday

    date.strftime("%-d %b")
  end

  def gauge_percent(value, max)
    (value / max.to_f * 100).clamp(0, 100).round
  end
end
