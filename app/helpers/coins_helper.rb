# Coin balance of the signed-in player, shared by the dashboard, the shop
# and the success page (one SQL query per page).
module CoinsHelper
  def coin_wallet
    @coin_wallet ||= CoinWallet.new(current_user)
  end

  # The player's purchases by item key: { "cap" => #<Purchase> }
  def shop_purchases
    @shop_purchases ||= current_user.purchases.index_by(&:item_key)
  end

  # Stacking order of the overlays, from bottom to top: the boots cover the
  # scarf, and the head item is drawn last (as in the equipment designs).
  LAYER_ORDER = { "neck" => 0, "feet" => 1, "head" => 2 }.freeze

  # Items worn by a player's Tamagotchi, in stacking order (shared/_tama_figure)
  def equipped_items_for(user)
    user.purchases.equipped.filter_map(&:item).sort_by { |item| LAYER_ORDER.fetch(item.slot, 0) }
  end

  # 48 x 48 overlay of an item for a stage: "accessories/baby/cap.svg"
  def accessory_overlay_path(stage, key)
    "accessories/#{stage}/#{key}.svg"
  end

  # What the Tamagotchi wears, by slot: { "head" => #<Purchase cap> }
  # Purchases of items that left the catalog (item nil) are skipped.
  def equipped_by_slot
    shop_purchases.values.select { |purchase| purchase.equipped? && purchase.item }
                  .index_by { |purchase| purchase.item.slot }
  end
end
