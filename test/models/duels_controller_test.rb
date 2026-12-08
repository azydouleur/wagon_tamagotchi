require "test_helper"

class DuelsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @alice = create_player("alice")
    @bob = create_player("bob")
    sign_in @alice
  end

  test "the player list shows the other players without their email" do
    get new_duel_url

    assert_response :success
    assert_select ".duel-list__item", 1
    assert_no_match "bob@example.com", response.body
  end

  test "challenging a player starts the challenger's quiz" do
    assert_difference "Duel.count", 1 do
      post duels_url(opponent_id: @bob.id)
    end

    assert_redirected_to challenge_url(Duel.last.challenger_challenge)
  end

  test "the challenged player sees the badge and plays their own copy" do
    post duels_url(opponent_id: @bob.id)
    sign_in @bob

    get root_url
    assert_select "#duel-badge:not([hidden])", text: /1/

    get duels_url
    assert_response :success

    post play_duel_url(Duel.last)
    assert_redirected_to challenge_url(Duel.last.opponent_challenge)
  end

  test "the duels page starts with my ranking and my rivals" do
    get duels_url
    assert_select ".ranking-me dd", text: "#1"
    assert_select ".ranking__empty"

    post duels_url(opponent_id: @bob.id)
    get duels_url

    assert_select ".ranking__row", 2
    assert_select ".ranking__row--me .ranking__name", text: "alice"
    # Bob is in a running duel with Alice: no rematch button yet
    assert_select ".ranking__row button.ranking__duel[disabled]", 1
  end

  test "an outsider cannot play someone else's duel" do
    post duels_url(opponent_id: @bob.id)
    sign_in create_player("carol")

    post play_duel_url(Duel.last)
    assert_response :not_found
  end

  private

  def create_player(name)
    User.create!(email: "#{name}@example.com", password: "password123", tama_name: name,
                 level: 1, xp: 0, satisfaction: 5)
  end
end
