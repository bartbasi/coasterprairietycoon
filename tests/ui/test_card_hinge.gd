# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A question card with buttons keeps them off the fold's crease (UX 2.6): the
## Demolish card, the Leave this park card and every other two answer card.

const Probe: GDScript = preload("res://tests/ui/layout_probe.gd")

var nodes: Array[Node] = []


func before_each() -> void:
	Probe.use(Probe.DEVICES[0])
	UiScale.k = 2.316


func after_each() -> void:
	for node: Node in nodes:
		if is_instance_valid(node):
			node.free()
	nodes.clear()
	Probe.reset()
	UiScale.k = 1.0


func _cards() -> Dictionary:
	var out: Dictionary = {}
	out["demolish"] = UiConfirm.new("Demolish the last piece?", "Demolishing refunds 50%. Continue?", "Demolish", "Cancel", true)
	out["leave"] = UiSaveOpenCard.new("The park you have open has changes since its last save.", true)
	out["leave_no_save"] = UiSaveOpenCard.new("The park you have open has changes since its last save.", false)
	out["confirm"] = UiConfirm.new("Demolish Clover Loop?", "Clover Loop will be demolished. You get $1,200 back.", "Demolish", "Cancel", true)
	for card: Variant in out.values():
		nodes.append(card as Node)
	return out


func test_the_cards_ask_to_stay_off_the_hinge_band() -> void:
	var cards: Dictionary = _cards()
	for id: Variant in cards.keys():
		assert_true((cards[id] as UiModal).avoid_hinge, str(id))


func test_a_card_moved_below_the_crease_keeps_the_margin_at_the_screen_edge() -> void:
	var screen_dp: Vector2 = Vector2(829.0, 690.0)
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var safe: Rect2 = Rect2(Vector2.ZERO, screen_dp * UiScale.k)
	# A short card, and the tallest one that still fits below the crease with the margin.
	var room: float = screen_dp.y - band.y - 2.0 - 8.0
	for tall: float in [150.0, room - 0.5]:
		var modal: UiModal = UiModal.new()
		nodes.append(modal)
		modal.avoid_hinge = true
		modal.card.size = Vector2(UiScale.dp(440.0), UiScale.dp(tall))
		modal.card.position = safe.position + (safe.size - modal.card.size) * 0.5
		modal._clear_of_hinge(safe, screen_dp)
		var gap: float = safe.end.y - (modal.card.position.y + modal.card.size.y)
		assert_true(modal.card.position.y >= UiScale.dp(band.y), "%.0f dp card is below the band" % tall)
		assert_true(gap >= UiScale.dp(8.0) - 0.5, "%.0f dp card keeps the margin: %.1f px" % [tall, gap])


func test_the_buttons_of_each_card_stay_out_of_the_band_on_the_inner_screen() -> void:
	var screen_dp: Vector2 = Vector2(829.0, 690.0)
	assert_true(UiScale.has_hinge_band(screen_dp))
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var safe: Rect2 = Rect2(Vector2.ZERO, screen_dp * UiScale.k)
	var cards: Dictionary = _cards()
	for id: Variant in cards.keys():
		var modal: UiModal = cards[id] as UiModal
		var holder: Control = Control.new()
		nodes.append(holder)
		Probe.lay_out(modal, holder, safe.size)
		modal.card.size = modal.card.get_combined_minimum_size()
		modal.card.position = safe.position + (safe.size - modal.card.size) * 0.5
		var middle: float = modal.card.position.y + modal.card.size.y * 0.5
		assert_true(middle > UiScale.dp(band.x) and middle < UiScale.dp(band.y), "%s starts on the crease: middle at %.0f dp" % [id, middle / UiScale.k])
		modal._clear_of_hinge(safe, screen_dp)
		Probe.sort_tree(holder)
		var found: Array[UiButton] = Probe.buttons(modal.card)
		assert_true(found.size() >= 2, "%s has its buttons in the walk" % id)
		for button: UiButton in found:
			var top: float = button.global_position.y
			var bottom: float = top + button.size.y
			assert_true(bottom <= UiScale.dp(band.x) or top >= UiScale.dp(band.y), "%s, %s: %.0f to %.0f dp, band %.0f to %.0f" % [id, button.label, top / UiScale.k, bottom / UiScale.k, band.x, band.y])
