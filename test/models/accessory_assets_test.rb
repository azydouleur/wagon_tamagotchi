require "test_helper"

# Safety net: every item of the shop needs its drawings, otherwise the Tama
# or the shop would show a broken image.
class AccessoryAssetsTest < ActiveSupport::TestCase
  STAGES = TamagotchisHelper::FORMS_BY_LEVEL.values.uniq
  IMAGES = Rails.root.join("app/assets/images/accessories")

  test "every shop item has an overlay for every stage and a shop icon" do
    ShopItem.keys.each do |key|
      STAGES.each do |stage|
        assert IMAGES.join(stage, "#{key}.svg").exist?, "missing overlay accessories/#{stage}/#{key}.svg"
      end
      assert IMAGES.join("icons", "#{key}.svg").exist?, "missing icon accessories/icons/#{key}.svg"
    end
  end

  test "overlays use the 48 x 48 grid of the sprites" do
    Dir[IMAGES.join("{baby,teen,adult}", "*.svg")].each do |path|
      assert_includes File.read(path), 'viewBox="0 0 48 48"', "#{path} is not on the 48 x 48 grid"
    end
  end
end
