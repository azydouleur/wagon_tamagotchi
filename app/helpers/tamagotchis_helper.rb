module TamagotchisHelper
  FORMS_BY_LEVEL = { 1 => "baby", 2 => "teen", 3 => "adult" }.freeze
  GROWN_SPRITES = { "SLEEPY" => "starving", "HUNGRY" => "hungry", "HAPPY" => "full" }.freeze
  BABY_SPRITES = GROWN_SPRITES.merge("SLEEPY" => "blink", "HAPPY" => "happy").freeze

  def tama_form(level)
    FORMS_BY_LEVEL.fetch(level, "baby")
  end

  def tama_image(feeling, level: nil)
    form = tama_form(level)
    sprites = form == "baby" ? BABY_SPRITES : GROWN_SPRITES
    sprite = sprites.fetch(feeling, "normal")
    "tamagotchi/tamagotchi_#{form}_#{sprite}.svg"
  end
end
