class CreateDuels < ActiveRecord::Migration[8.1]
  def change
    create_table :duels do |t|
      t.references :challenger, null: false, foreign_key: { to_table: :users }
      t.references :opponent, null: false, foreign_key: { to_table: :users }
      t.references :challenger_challenge, null: false,
                   foreign_key: { to_table: :challenges }, index: { unique: true }
      # Created only when the challenged player starts the duel
      t.references :opponent_challenge, null: true,
                   foreign_key: { to_table: :challenges }, index: { unique: true }

      t.timestamps
    end
  end
end
