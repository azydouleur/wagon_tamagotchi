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
    purchase = @user.purchases.new(item_key: "crown") # level 5

    assert_not purchase.valid?
    assert_includes purchase.errors[:item_key], "is locked until level 5"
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
end
