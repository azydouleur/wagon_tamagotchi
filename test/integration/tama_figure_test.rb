require "test_helper"
require_relative "../support/chat_test_helpers"

# The Tamagotchi wears its equipped items (shared/_tama_figure): one 48 x 48
# overlay per item, drawn for the Tama's stage, stacked scarf -> boots -> head.
class TamaFigureTest < ActionDispatch::IntegrationTest
  include ChatTestHelpers

  setup do
    @user = create_player("figure@example.com", level: 1)
    sign_in @user
  end

  test "the shop Tama wears the equipped items, not the others" do
    @user.purchases.create!(item_key: "cap", equipped: true)
    @user.purchases.create!(item_key: "scarf", equipped: true)
    @user.purchases.create!(item_key: "boots") # owned, not worn

    get shop_path

    assert_select ".shop__pet-img.tama-figure" do
      assert_select "img.tama-figure__img", 1
      assert_select "img.tama-figure__layer", 2
      assert_select "img.tama-figure__layer--cap[src*=?]", "accessories/baby/cap"
      assert_select "img.tama-figure__layer--scarf[src*=?]", "accessories/baby/scarf"
      assert_select ".tama-figure__layer--boots", 0
    end
  end

  test "overlays are stacked scarf, then boots, then the head item" do
    %w[cap boots scarf].each { |key| @user.purchases.create!(item_key: key, equipped: true) }

    get shop_path

    layers = css_select(".shop__pet-img .tama-figure__layer").map { |img| img["class"][/--(\w+)/, 1] }
    assert_equal %w[scarf boots cap], layers
  end

  test "the overlay follows the stage of the Tama" do
    @user.update!(level: 3)
    @user.purchases.create!(item_key: "shades", equipped: true)

    get shop_path

    assert_select ".shop__pet-img img.tama-figure__layer--shades[src*=?]", "accessories/adult/shades"
  end

  test "the dashboard Tama wears its items and keeps its animation class" do
    @user.purchases.create!(item_key: "bow", equipped: true)

    get root_path

    assert_select ".dashboard__pet-button .dashboard__pet-img.tama-figure img.tama-figure__layer--bow", 1
  end

  test "a Tama without items shows only its picture" do
    get root_path

    assert_select ".dashboard__pet-img .tama-figure__layer", 0
    assert_select ".dashboard__pet-img img.tama-figure__img", 1
  end

  test "the shop icons are the same drawings as the worn items" do
    get shop_path

    assert_select "img.shop__icon[src*=?]", "accessories/icons/cap"
  end
end
