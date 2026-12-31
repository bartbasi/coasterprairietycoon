# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A tap on Undo while the Connect card is up puts the card away and undoes,
## in one tap (UX 5.11): after placing a ride and after moving one. A card
## that asks a question keeps the tap beside it for itself. The taps on the
## real screen are in tests/tools/finger_move.gd (a window is needed for
## where the buttons are); here the rule and which cards have it.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var screen: UiParkScreen


func before_each() -> void:
	UiParkScreen.saving_enabled = false
	UiSettings.persist = false
	park = Fx.park(96)
	screen = UiParkScreen.new()
	assert_eq(screen.start_test(park.defs, null, park), "")


func after_each() -> void:
	screen.free()
	UiSettings.persist = true
	UiParkScreen.saving_enabled = true


func test_the_rule() -> void:
	var card: Rect2 = Rect2(300, 200, 400, 300)
	var undo: Rect2 = Rect2(20, 620, 64, 64)
	assert_true(UiParkScreen.undo_goes_through(Vector2(50, 650), card, undo, true), "on Undo, beside the card")
	assert_false(UiParkScreen.undo_goes_through(Vector2(50, 650), card, undo, false), "Undo off: nothing")
	assert_false(UiParkScreen.undo_goes_through(Vector2(150, 400), card, undo, true), "beside the card, not on Undo")
	assert_false(UiParkScreen.undo_goes_through(Vector2(320, 220), card, Rect2(300, 200, 64, 64), true), "on the card itself")


func _hooked(card: Control) -> bool:
	return not card.gui_input.get_connections().is_empty()


func test_the_connect_card_lets_undo_through_and_a_question_does_not() -> void:
	var res: CommandResult = screen.tools.run(RideArea.ride_place("carousel", 30, 30, 0), "Place Carousel")
	if not res.ok:
		fail("placed: %s" % res.error)
		return
	var id: int = int(res.data["id"])
	screen._on_queue_offered(id)
	var card: UiConfirm = screen.layers.back() as UiConfirm
	assert_not_null(card, "the Connect card is up")
	if card == null:
		return
	assert_true(_hooked(card), "a tap on Undo goes through it")
	card.close()
	var question: UiConfirm = UiConfirm.new("Demolish it?", "It goes for good.", "Demolish", "Keep it")
	screen.add_layer(question)
	assert_false(_hooked(question), "a question keeps the tap beside it")
