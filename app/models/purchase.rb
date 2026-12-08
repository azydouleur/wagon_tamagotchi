# An item of the shop owned by a player.
# Bought with PurchasesController (coins checked by CoinWallet).
class Purchase < ApplicationRecord
  belongs_to :user

  validates :item_key, inclusion: { in: ->(_purchase) { ShopItem.keys } },
                       uniqueness: { scope: :user_id }
  validate :item_unlocked, on: :create

  scope :equipped, -> { where(equipped: true) }

  # The catalog entry (name, slot, price) of this purchase
  def item
    ShopItem.find(item_key)
  end

  # Puts the item on the Tamagotchi: one item per slot (head, neck, feet),
  # so the item already worn on that slot is taken off.
  # Lock on the player: two clicks at the same time can't leave 2 items on one slot.
  def equip!
    user.with_lock do
      same_slot_keys = ShopItem.all.select { |other| other.slot == item.slot }.map(&:key)
      user.purchases.where(item_key: same_slot_keys).where.not(id: id).update_all(equipped: false, updated_at: Time.current)
      update!(equipped: true)
    end
  end

  def unequip!
    update!(equipped: false)
  end

  private

  # The crown needs level 3 at 80% (ShopItem#locked_for?)
  def item_unlocked
    return if item.nil? || user.nil?

    errors.add(:item_key, "is locked until #{item.unlock_requirement}") if item.locked_for?(user)
  end
end
