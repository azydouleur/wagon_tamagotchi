# Buys an item of the shop with the player's coins (CoinWallet).
class PurchasesController < ApplicationController
  # Technical protection against repeated clicks or scripts
  rate_limit to: 10, within: 1.minute, only: %i[create snake_reward],
             by: -> { current_user.id },
             with: -> { redirect_to shop_path, status: :see_other, alert: "Slow down a little! Try again in a minute." }

  before_action :set_purchase, only: %i[equip unequip]

  # POST /purchases
  def create
    item = ShopItem.find(params[:item_key])
    # Secret items (Snake hat) can't be bought, only won
    return redirect_to(shop_path, status: :see_other, alert: "This item doesn't exist.") if item.nil? || item.secret?

    purchase = current_user.purchases.new(item_key: item.key)

    # Lock on the player: two clicks at the same time can't spend the same coins twice.
    # The balance is read inside the lock, after the previous purchase is saved.
    status = current_user.with_lock do
      wallet = CoinWallet.new(current_user)
      if wallet.owns?(item)
        :owned
      elsif item.locked_for?(current_user)
        :locked
      elsif !wallet.can_afford?(item)
        :too_expensive
      elsif purchase.save
        :bought
      else
        :invalid
      end
    end

    case status
    when :bought
      redirect_to shop_path, status: :see_other, notice: "#{item.name} bought! It's in your bag."
    when :owned
      redirect_to shop_path, status: :see_other, alert: "You already own the #{item.name.downcase}."
    when :locked
      redirect_to shop_path, status: :see_other, alert: "The #{item.name.downcase} unlocks at #{item.unlock_requirement}."
    when :too_expensive
      redirect_to shop_path, status: :see_other, alert: "Not enough coins for the #{item.name.downcase} yet."
    else
      redirect_to shop_path, status: :see_other, alert: purchase.errors.full_messages.to_sentence
    end
  end

  # POST /purchases/snake_reward (JSON, called by snake_controller.js)
  # Gives the secret Snake hat for free. With equip=1 the Tama also puts it on.
  def snake_reward
    purchase = find_or_create_snake_hat
    purchase.equip! if params[:equip].present?
    render json: { owned: true, equipped: purchase.equipped? }
  end

  # PATCH /purchases/:id/equip
  def equip
    @purchase.equip!
    redirect_to shop_path, status: :see_other, notice: "#{@purchase.item.name} equipped!"
  end

  # PATCH /purchases/:id/unequip
  def unequip
    @purchase.unequip!
    redirect_to shop_path, status: :see_other, notice: "#{@purchase.item.name} taken off."
  end

  private

  # Scoped to the player: another player's purchase raises RecordNotFound -> 404
  def set_purchase
    @purchase = current_user.purchases.find(params[:id])
  end

  # Two requests at the same time can't create the hat twice (unique index)
  def find_or_create_snake_hat
    current_user.purchases.find_or_create_by!(item_key: ShopItem::SNAKE_HAT_KEY)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    current_user.purchases.find_by!(item_key: ShopItem::SNAKE_HAT_KEY)
  end
end
