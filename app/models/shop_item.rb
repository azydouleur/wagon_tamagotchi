# Items of the shop. No database table yet: the list is fixed here.
# Buying needs coins, which come with the reward system (not built yet).
class ShopItem
  attr_reader :key, :name, :slot, :price, :min_level, :min_percent

  SNAKE_HAT_KEY = "snake_hat".freeze
  SNAKE_HAT_GOAL = 25 # apples to eat in the Snake easter egg (shared/_snake_easter_egg)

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
    { key: "rails_skates", name: "Rails skates", slot: "feet", price: 120, min_level: 2 },
    # Secret item: won in the Snake easter egg, never sold, hidden until won
    { key: SNAKE_HAT_KEY, name: "Snake hat", slot: "head", price: 0, secret: true }
  ].freeze

  def self.all
    ITEMS.map { |attributes| new(**attributes) }
  end

  # Items shown in the shop: secret items only once the player owns them
  def self.visible_for(user)
    owned = user.purchases.pluck(:item_key)
    all.reject { |item| item.secret? && !owned.include?(item.key) }
  end

  # ShopItem.find("cap") => the Cap item, nil if the key is unknown
  def self.find(key)
    all.find { |item| item.key == key.to_s }
  end

  def self.keys
    ITEMS.map { |attributes| attributes[:key] }
  end

  def initialize(key:, name:, slot:, price:, min_level: nil, min_percent: nil, secret: false)
    @key = key
    @name = name
    @slot = slot
    @price = price
    @min_level = min_level
    @min_percent = min_percent
    @secret = secret
  end

  # Secret items can't be bought, only won
  def secret?
    @secret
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
