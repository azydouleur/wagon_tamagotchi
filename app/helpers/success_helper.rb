# Success page (challenges#show once the quiz is completed).
# The score is computed by Ruby (Challenge#score): these helpers only pick what to show.
module SuccessHelper
  def success_title(score)
    if score >= 4
      "GREAT JOB!"
    elsif score >= 2
      "NICE TRY!"
    else
      "KEEP GOING!"
    end
  end

  # Happy Tama when at least half of the answers are right.
  def success_tama_image(score, level: nil)
    tama_image(score >= 3 ? "HAPPY" : "GOOD", level: level)
  end

  # One [question, correct] pair per question, in quiz order.
  def quiz_results(challenge)
    correct_ids = challenge.correct_answers.pluck("answers.question_id")
    challenge.questions.order(:id).map { |question| [question, correct_ids.include?(question.id)] }
  end
end
