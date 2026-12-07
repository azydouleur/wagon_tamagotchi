# Items of the shop. No database table yet: the list is fixed here.
# Buying needs coins, which come with the reward system (not built yet).
class ShopItem
  attr_reader :key, :name, :slot, :price, :min_level

  ITEMS = [
    { key: "cap", name: "Cap", slot: "head", price: 50 },
    { key: "boots", name: "Boots", slot: "feet", price: 80 },
    { key: "scarf", name: "Scarf", slot: "neck", price: 60 },
    { key: "shades", name: "Shades", slot: "head", price: 150 },
    { key: "bow", name: "Bow", slot: "head", price: 40 },
    { key: "crown", name: "Crown", slot: "head", price: 300, min_level: 5 }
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

  def initialize(key:, name:, slot:, price:, min_level: nil)
    @key = key
    @name = name
    @slot = slot
    @price = price
    @min_level = min_level
  end

  def locked_for?(user)
    min_level.present? && user.level.to_i < min_level
  end
end
