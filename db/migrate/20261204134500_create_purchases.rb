# Items of the shop bought by a player (validated by the team on 04/12).
# The coin balance stays computed (CoinWallet): no coins column.
class CreatePurchases < ActiveRecord::Migration[8.1]
  def change
    create_table :purchases do |t|
      t.references :user, null: false, foreign_key: true
      # Key of the ShopItem ("cap", "bow"...): the catalog is not a table
      t.string :item_key, null: false
      # Worn by the Tamagotchi (one item per slot, see Purchase)
      t.boolean :equipped, null: false, default: false

      t.timestamps
    end

    # The database itself refuses to sell the same item twice to a player,
    # even if two requests arrive at the same time
    add_index :purchases, [ :user_id, :item_key ], unique: true
  end
end
