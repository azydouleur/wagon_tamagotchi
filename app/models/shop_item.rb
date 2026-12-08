# Items of the shop. No database table yet: the list is fixed here.
# Buying needs coins, which come with the reward system (not built yet).
class ShopItem
  attr_reader :key, :name, :slot, :price, :min_level, :min_percent

  ITEMS = [
    { key: "cap", name: "Cap", slot: "head", price: 50 },
    { key: "boots", name: "Boots", slot: "feet", price: 80 },
    { key: "scarf", name: "Scarf", slot: "neck", price: 60 },
    { key: "shades", name: "Shades", slot: "head", price: 150 },
    { key: "bow", name: "Bow", slot: "head", price: 40 },
    { key: "crown", name: "Crown", slot: "head", price: 300, min_level: 3, min_percent: 80 },
    # Developer items, unlocked at level 2
    { key: "duck_hat", name: "Duck hat", slot: "head", price: 100, min_level: 2 },
    { key: "headset", name: "Headset", slot: "head", price: 120, min_level: 2 },
    { key: "rails_skates", name: "Rails skates", slot: "feet", price: 120, min_level: 2 }
  ].freeze

  def self.all
    ITEMS.map { |attributes| new(**attributes) }
  end

  # ShopItem.find("cap") => the Cap item, nil if the key is unknown
  def self.find(key)
    all.find { |item| item.key == key.to_s }
  end

  def self.keys
    ITEMS.map { |attributes| attributes[:key] }
  end

  def initialize(key:, name:, slot:, price:, min_level: nil, min_percent: nil)
    @key = key
    @name = name
    @slot = slot
    @price = price
    @min_level = min_level
    @min_percent = min_percent
  end

  # Locked below min_level, or at min_level while the XP gauge is under min_percent.
  # Both come from LevelProgress, so they always describe the same level.
  def locked_for?(user)
    return false if min_level.nil?

    progress = LevelProgress.new(user)
    progress.level < min_level ||
      (progress.level == min_level && progress.percent < min_percent.to_i)
  end

  # "level 3 at 80%", or "level 3" when there is no percentage to reach
  def unlock_requirement
    [ "level #{min_level}", ("#{min_percent}%" if min_percent) ].compact.join(" at ")
  end
end
