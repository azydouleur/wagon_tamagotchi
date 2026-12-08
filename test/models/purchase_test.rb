require "test_helper"
require_relative "../support/chat_test_helpers"

class PurchaseTest < ActiveSupport::TestCase
  include ChatTestHelpers

  setup do
    @user = create_player("purchase@example.com", level: 1)
  end

  test "a player can own an item of the shop" do
    purchase = @user.purchases.create!(item_key: "cap")

    assert_equal "Cap", purchase.item.name
    assert_not purchase.equipped?
  end

  test "an unknown item is refused" do
    purchase = @user.purchases.new(item_key: "rocket")

    assert_not purchase.valid?
    assert purchase.errors[:item_key].any?
  end

  test "the same item can't be bought twice" do
    @user.purchases.create!(item_key: "cap")
    duplicate = @user.purchases.new(item_key: "cap")

    assert_not duplicate.valid?
  end

  test "the database also refuses a duplicate (simultaneous requests)" do
    @user.purchases.create!(item_key: "cap")

    assert_raises(ActiveRecord::RecordNotUnique) do
      Purchase.insert!({ user_id: @user.id, item_key: "cap", equipped: false })
    end
  end

  test "an item locked by the level is refused" do
    purchase = @user.purchases.new(item_key: "crown") # level 3 at 80%

    assert_not purchase.valid?
    assert_includes purchase.errors[:item_key], "is locked until level 3 at 80%"
  end

  test "the crown stays locked at level 3 below 80%" do
    master_questions(level: 1)
    master_questions(level: 2)
    master_questions(level: 3, count: 47) # 47 / 60 = 78%

    assert_not @user.purchases.new(item_key: "crown").valid?
  end

  test "the crown unlocks at level 3 from 80%" do
    master_questions(level: 1)
    master_questions(level: 2)
    master_questions(level: 3, count: 48) # 48 / 60 = 80%

    assert @user.purchases.new(item_key: "crown").valid?
  end

  test "two players can own the same item" do
    other = create_player("other@example.com")
    @user.purchases.create!(item_key: "cap")

    assert other.purchases.create(item_key: "cap").persisted?
  end

  test "ShopItem.find returns the catalog entry, nil if unknown" do
    assert_equal "Bow", ShopItem.find("bow").name
    assert_nil ShopItem.find("rocket")
  end

  test "equip! puts the item on and takes off the other item of the same slot" do
    cap = @user.purchases.create!(item_key: "cap")     # head
    bow = @user.purchases.create!(item_key: "bow")     # head
    scarf = @user.purchases.create!(item_key: "scarf") # neck
    cap.equip!
    scarf.equip!

    bow.equip!

    assert bow.reload.equipped?
    assert_not cap.reload.equipped?
    assert scarf.reload.equipped?, "another slot is not touched"
  end

  test "unequip! takes the item off" do
    cap = @user.purchases.create!(item_key: "cap", equipped: true)

    cap.unequip!

    assert_not cap.reload.equipped?
  end

  private

  # Answers correctly the first `count` questions of the quiz bank for this level
  # (all of them by default), in challenges of the size of a real quiz.
  def master_questions(level:, count: nil)
    questions = ChallengeBuilder.bank.flat_map do |category, levels|
      levels[level].map { |entry| [ category, entry["question"] ] }
    end

    questions.first(count || questions.size).group_by(&:first).each do |category, entries|
      entries.each_slice(Challenge::QUESTIONS_COUNT) do |slice|
        challenge = @user.challenges.create!(category: category, level: level)
        slice.each do |_category, content|
          question = challenge.questions.create!(content: content)
          answer = question.answers.create!(content: "Right", score: Answer::CORRECT_SCORE)
          UserAnswer.create!(user: @user, answer: answer)
        end
      end
    end
  end
end
