require "test_helper"
require "turbo/broadcastable/test_helper"

class DuelTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @alice = create_player("alice")
    @bob = create_player("bob")
  end

  test "both players get the same questions and answers" do
    duel = create_duel
    copy = duel.start_opponent_challenge!

    assert_equal @bob, copy.user
    assert_equal content_of(duel.challenger_challenge), content_of(copy)
    assert_equal copy, duel.start_opponent_challenge!
  end

  test "the best score gets 20 points and the other 0" do
    duel = create_duel
    play(duel.challenger_challenge, correct: 4)
    assert_nil duel.points_for(@alice)

    play(duel.start_opponent_challenge!, correct: 2)

    assert_equal 20, duel.points_for(@alice)
    assert_equal 0, duel.points_for(@bob)
    assert_equal 20, DuelPoints.new(@alice).total
    assert_equal 10, CoinWallet.new(@alice).balance
    assert_equal 0, CoinWallet.new(@bob).balance
  end

  test "a tie gives 10 points to each player" do
    duel = create_duel
    play(duel.challenger_challenge, correct: 3)
    play(duel.start_opponent_challenge!, correct: 3)

    assert_equal 10, duel.points_for(@alice)
    assert_equal 10, duel.points_for(@bob)
    assert_equal 5, CoinWallet.new(@alice).balance
    assert_equal 5, CoinWallet.new(@bob).balance
  end

  test "a duel quiz gives no XP and does not fill the XP gauge" do
    duel = create_duel
    play(duel.challenger_challenge, correct: 5)

    assert_not duel.challenger_challenge.user_answers.any?(&:xp_eligible?)
    assert_equal 0, LevelProgress.new(@alice).percent
    assert_equal 0, CoinWallet.new(@alice).balance
  end

  test "a player cannot challenge themselves" do
    assert_raises(ActiveRecord::RecordInvalid) do
      DuelCreator.new(challenger: @alice, opponent: @alice).call
    end
  end

  test "only one running duel between two players" do
    create_duel

    assert_no_difference [ "Duel.count", "Challenge.count" ] do
      assert_raises(ActiveRecord::RecordInvalid) do
        DuelCreator.new(challenger: @bob, opponent: @alice).call
      end
    end
  end

  test "the challenged player's badge is broadcast" do
    assert_turbo_stream_broadcasts [ @bob, :duels ], count: 1 do
      create_duel
    end
    assert_equal 1, Duel.pending_count_for(@bob)
    assert_equal 0, Duel.pending_count_for(@alice)
  end

  test "a player involved in a duel can still delete their account" do
    duel = create_duel
    duel.start_opponent_challenge!

    assert_difference "Duel.count", -1 do
      @bob.destroy!
    end
  end

  private

  def create_player(name)
    User.create!(email: "#{name}@example.com", password: "password123", tama_name: name,
                 level: 1, xp: 0, satisfaction: 5)
  end

  def create_duel
    DuelCreator.new(challenger: @alice, opponent: @bob).call
  end

  def content_of(challenge)
    challenge.questions.order(:id).map do |question|
      [ question.content, question.answers.order(:id).pluck(:content, :score) ]
    end
  end

  def play(challenge, correct:)
    challenge.questions.order(:id).each_with_index do |question, index|
      answer = question.answers.find_by!(score: index < correct ? 1 : 0)
      challenge.user.user_answers.create!(answer: answer)
    end
  end
end
