require "test_helper"

class DuelRankingTest < ActiveSupport::TestCase
  setup do
    @alice = create_player("alice")
    @bob = create_player("bob")
    @carol = create_player("carol")
    @dave = create_player("dave") # never played a duel
  end

  test "points, wins, ties and losses come from the finished duels" do
    finish_duel(@alice, @bob, 4, 2)   # Alice wins: 20
    finish_duel(@carol, @alice, 3, 3) # tie: 10 each

    ranking = DuelRanking.new
    alice = ranking.row_for(@alice)

    assert_equal [30, 1, 1, 0], [alice.points, alice.wins, alice.ties, alice.losses]
    assert_equal [0, 0, 0, 1], ranking.row_for(@bob).to_h.values_at(:points, :wins, :ties, :losses)
    assert_equal 10, ranking.row_for(@carol).points
  end

  test "best first, and players with the same points share the same rank" do
    finish_duel(@alice, @bob, 4, 2)
    finish_duel(@carol, @alice, 3, 3)

    rows = DuelRanking.new.rows
    assert_equal [@alice, @carol, @bob, @dave], rows.map(&:user)
    assert_equal [1, 2, 3, 3], rows.map(&:rank)
  end

  test "a running duel gives no points yet" do
    duel = DuelCreator.new(challenger: @alice, opponent: @bob).call
    play(duel.challenger_challenge, correct: 5)

    assert_equal 0, DuelRanking.new.row_for(@alice).points
  end

  test "rivals are the players already met, with the player, by rank" do
    finish_duel(@alice, @bob, 4, 2)
    DuelCreator.new(challenger: @carol, opponent: @alice).call # still running

    assert_equal [@alice, @bob, @carol], DuelRanking.new.rivals_of(@alice).map(&:user)
    
    assert_empty DuelRanking.new.rivals_of(@dave).reject { |row| row.user == @dave }
  end

  test "no rematch while a duel between the two players is running" do
    duel = DuelCreator.new(challenger: @alice, opponent: @bob).call
    assert DuelRanking.new.running_between?(@bob, @alice)

    play(duel.challenger_challenge, correct: 3)
    play(duel.start_opponent_challenge!, correct: 1)
    assert_not DuelRanking.new.running_between?(@alice, @bob)
  end

  test "DuelPoints gives the same total as the ranking" do
    finish_duel(@alice, @bob, 4, 2)
    finish_duel(@carol, @alice, 3, 3)

    assert_equal DuelRanking.new.row_for(@alice).points, DuelPoints.new(@alice).total
  end

  private

  def create_player(name)
    User.create!(email: "#{name}@example.com", password: "password123", tama_name: name,
                 level: 1, xp: 0, satisfaction: 5)
  end

  def finish_duel(challenger, opponent, challenger_score, opponent_score)
    duel = DuelCreator.new(challenger: challenger, opponent: opponent).call
    play(duel.challenger_challenge, correct: challenger_score)
    play(duel.start_opponent_challenge!, correct: opponent_score)
  end

  def play(challenge, correct:)
    challenge.questions.order(:id).each_with_index do |question, index|
      answer = question.answers.find_by!(score: index < correct ? 1 : 0)
      challenge.user.user_answers.create!(answer: answer)
    end
  end
end
