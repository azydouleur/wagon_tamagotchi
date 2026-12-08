require "test_helper"
require_relative "../support/chat_test_helpers"

class PurchasesControllerTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("buyer@example.com", level: 1)
    sign_in @user
  end

  test "buys an item the player can afford" do
    4.times { answer_all_questions(build_challenge(@user), @user, correct: 5) } # 60 coins

    assert_difference "@user.purchases.count", 1 do
      post purchases_path, params: { item_key: "cap" } # 50
    end

    assert_redirected_to shop_path
    assert_equal "Cap bought! It's in your bag.", flash[:notice]
    assert_equal 10, CoinWallet.new(@user).balance
  end

  test "refuses an item the player can't afford" do
    answer_all_questions(build_challenge(@user), @user, correct: 5) # 15 coins

    assert_no_difference "Purchase.count" do
      post purchases_path, params: { item_key: "cap" }
    end

    assert_equal "Not enough coins for the cap yet.", flash[:alert]
  end

  test "refuses to sell the same item twice" do
    4.times { answer_all_questions(build_challenge(@user), @user, correct: 5) } # 60 coins
    post purchases_path, params: { item_key: "bow" }

    assert_no_difference "Purchase.count" do
      post purchases_path, params: { item_key: "bow" }
    end

    assert_equal "You already own the bow.", flash[:alert]
  end

  test "spending twice is impossible: the second item needs the remaining coins" do
    4.times { answer_all_questions(build_challenge(@user), @user, correct: 5) } # 60 coins
    post purchases_path, params: { item_key: "bow" } # 40 -> 20 left

    assert_no_difference "Purchase.count" do
      post purchases_path, params: { item_key: "cap" } # 50
    end
  end

  test "refuses an item locked by the level" do
    assert_no_difference "Purchase.count" do
      post purchases_path, params: { item_key: "crown" } # level 3 at 80%
    end

    assert_equal "The crown unlocks at level 3 at 80%.", flash[:alert]
  end

  test "refuses an unknown item" do
    assert_no_difference "Purchase.count" do
      post purchases_path, params: { item_key: "rocket" }
    end

    assert_equal "This item doesn't exist.", flash[:alert]
  end

  test "visitors are sent to the login page" do
    sign_out @user

    post purchases_path, params: { item_key: "cap" }

    assert_redirected_to new_user_session_path
  end

  test "equips an owned item" do
    cap = @user.purchases.create!(item_key: "cap")

    patch equip_purchase_path(cap)

    assert_redirected_to shop_path
    assert_equal "Cap equipped!", flash[:notice]
    assert cap.reload.equipped?
  end

  test "takes an item off" do
    cap = @user.purchases.create!(item_key: "cap", equipped: true)

    patch unequip_purchase_path(cap)

    assert_equal "Cap taken off.", flash[:notice]
    assert_not cap.reload.equipped?
  end

  test "can't equip another player's item" do
    other = create_player("other@example.com")
    cap = other.purchases.create!(item_key: "cap")

    patch equip_purchase_path(cap)

    assert_response :not_found
    assert_not cap.reload.equipped?
  end
end
