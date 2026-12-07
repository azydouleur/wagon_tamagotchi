require "test_helper"
require_relative "../support/chat_test_helpers"

class CoinsTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("coins@example.com")
    sign_in @user
  end

  test "the menu shows the coin balance next to the shop link" do
    answer_all_questions(build_challenge(@user), @user, correct: 5) # 15 coins

    get root_path

    assert_select ".dropdown-item.app-navbar__shop[href=?]", shop_path do
      assert_select "span", "Shop"
      assert_select ".coins__amount", "15"
    end
  end

  test "the success page shows the coins won by the quiz" do
    challenge = build_challenge(@user)
    answer_all_questions(challenge, @user, correct: 4)

    get challenge_path(challenge)

    assert_select ".success-page__coins", "+8 COINS"
  end

  test "the shop shows the balance and what is still missing" do
    answer_all_questions(build_challenge(@user), @user, correct: 5) # 15 coins

    get shop_path

    assert_select ".subpage__header .coins__amount", "15"
    assert_select ".shop__buy", text: "Need 25 more" # bow: 40 coins
    assert_select ".shop__buy--affordable", 0
  end

  test "items the player can afford have a BUY button" do
    4.times { answer_all_questions(build_challenge(@user, category: "Ruby"), @user, correct: 5) } # 60 coins

    get shop_path

    assert_select ".coins__amount", "60"
    assert_select "form[action=?] button.shop__buy--affordable", purchases_path, 3 # bow 40, cap 50, scarf 60
    assert_select "form input[name=item_key][value=bow]", 1
  end

  test "bought items can be equipped and the balance goes down" do
    4.times { answer_all_questions(build_challenge(@user, category: "Ruby"), @user, correct: 5) } # 60 coins
    bow = @user.purchases.create!(item_key: "bow") # 40

    get shop_path

    assert_select ".coins__amount", "20"
    assert_select "form[action=?] button.shop__buy--owned", equip_purchase_path(bow), text: "EQUIP"
  end

  test "the slots show what the Tamagotchi wears" do
    @user.purchases.create!(item_key: "scarf", equipped: true)

    get shop_path

    assert_select ".shop__slot--filled", 1
    assert_select ".shop__slot--filled", text: /NECK\s*SCARF/
    assert_select "form[action=?] button.shop__buy--equipped", unequip_purchase_path(@user.purchases.first), text: "UNEQUIP"
  end
end
