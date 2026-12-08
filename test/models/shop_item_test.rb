require "test_helper"
require_relative "../support/chat_test_helpers"

# The developer items (duck hat, headset, Rails skates) unlock at level 2.
class ShopItemTest < ActiveSupport::TestCase
  include ChatTestHelpers

  LEVEL_2_ITEMS = %w[duck_hat headset rails_skates].freeze

  setup do
    @user = create_player("shop-items@example.com", level: 1)
  end

  test "the developer items are in the shop, unlocked at level 2" do
    LEVEL_2_ITEMS.each do |key|
      item = ShopItem.find(key)
      assert_not_nil item, "#{key} is missing from the shop"
      assert_equal 2, item.min_level
      assert_equal "level 2", item.unlock_requirement
    end
    assert_equal "head", ShopItem.find("headset").slot
    assert_equal "feet", ShopItem.find("rails_skates").slot
  end

  test "a level 1 player can't buy them yet" do
    LEVEL_2_ITEMS.each do |key|
      assert ShopItem.find(key).locked_for?(@user), "#{key} should be locked at level 1"
      assert_not @user.purchases.new(item_key: key).valid?
    end
  end

  test "they unlock once the player reaches level 2" do
    master_level_one!(@user)
    assert_equal 2, LevelProgress.new(@user).level

    LEVEL_2_ITEMS.each do |key|
      assert_not ShopItem.find(key).locked_for?(@user), "#{key} should be unlocked at level 2"
    end
  end

  private

  # Answers right every level 1 question of the real bank (LevelProgress uses it),
  # 5 questions per quiz like the game.
  def master_level_one!(user)
    ChallengeBuilder.bank.each do |category, levels|
      levels[1].each_slice(Challenge::QUESTIONS_COUNT) do |entries|
        challenge = build_challenge(user, category: category, level: 1)
        challenge.questions.order(:id).zip(entries) do |question, entry|
          question.update!(content: entry["question"])
        end
        answer_all_questions(challenge, user, correct: Challenge::QUESTIONS_COUNT)
      end
    end
  end
end
