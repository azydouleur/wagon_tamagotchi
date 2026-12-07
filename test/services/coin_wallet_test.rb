require "test_helper"
require_relative "../support/chat_test_helpers"

class CoinWalletTest < ActiveSupport::TestCase
  include ChatTestHelpers

  setup do
    @user = create_player("wallet@example.com")
  end

  test "coins for one quiz: 2 per right answer, +5 for a perfect quiz" do
    assert_equal 0, CoinWallet.coins_for_score(0)
    assert_equal 8, CoinWallet.coins_for_score(4)
    assert_equal 15, CoinWallet.coins_for_score(5)
  end

  test "a new player has no coins" do
    assert_equal 0, CoinWallet.new(@user).balance
  end

  test "completed quizzes add up" do
    answer_all_questions(build_challenge(@user), @user, correct: 5)
    answer_all_questions(build_challenge(@user, category: "SQL"), @user, correct: 3)

    assert_equal 15 + 6, CoinWallet.new(@user).balance
  end

  test "an unfinished quiz earns nothing yet" do
    challenge = build_challenge(@user)
    question = challenge.questions.order(:id).first
    UserAnswer.create!(user: @user, answer: question.answers.find_by!(score: Answer::CORRECT_SCORE))

    assert_equal 0, CoinWallet.new(@user).balance
  end

  test "another player's quizzes don't count" do
    other = create_player("other@example.com")
    answer_all_questions(build_challenge(other), other, correct: 5)

    assert_equal 0, CoinWallet.new(@user).balance
  end

  test "tells what an item costs compared to the balance" do
    answer_all_questions(build_challenge(@user), @user, correct: 5) # 15 coins
    bow = ShopItem.all.find { |item| item.key == "bow" }             # 40 coins

    wallet = CoinWallet.new(@user)
    assert_not wallet.can_afford?(bow)
    assert_equal 25, wallet.missing_for(bow)
  end

  test "the price of bought items is taken from the balance" do
    4.times { answer_all_questions(build_challenge(@user), @user, correct: 5) } # 60 coins
    @user.purchases.create!(item_key: "bow") # 40

    wallet = CoinWallet.new(@user)
    assert_equal 60, wallet.earned
    assert_equal 40, wallet.spent
    assert_equal 20, wallet.balance
    assert wallet.owns?(ShopItem.find("bow"))
    assert_not wallet.owns?(ShopItem.find("cap"))
  end
end
