# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The rules of the park screen's layout that a test without a window can hold:
## the Land bar puts its options above every line of its modes (the open Fold5
## is 829 by 690 dp, and six modes wrap there), and a card too tall for either
## side of the fold keeps its buttons out of the hinge band. The whole park
## screen, every bar, panel and sheet, at the Fold5, its cover, a phone and a
## Windows window, at 100, 130 and 150 percent text, is checked with a window by
##     godot --path . --script res://tests/ui/shots.gd -- --audit --device=fold5,cover5,phone,windows --text=100,130,150
## which fails on two buttons that overlap, a button off the safe area, a
## button under 48 dp, a button whose middle another control covers, and a
## button of a fold-aware card in the hinge band.

const Probe = preload("res://tests/ui/layout_probe.gd")
const SHAPES: Array[Array] = [
	["fold5", Vector2i(2176, 1812), 2.625, 1],
	["cover5", Vector2i(2316, 904), 2.625, 1],
	["phone", Vector2i(2340, 1080), 3.0, 1],
	["window", Vector2i(1280, 720), 1.0, 0],
]
const TEXTS: Array[float] = [1.0, 1.3, 1.5]


func after_each() -> void:
	Probe.reset()
	UiScale.k = 1.0


func test_the_land_bar_puts_its_options_above_every_line_of_its_modes() -> void:
	for shape: Array in SHAPES:
		for text: float in TEXTS:
			for mode: int in [LandTool.Mode.RAISE, LandTool.Mode.WATER, LandTool.Mode.PAINT]:
				Probe.use(shape)
				UiScale.text_scale = text
				var form: int = UiScale.form_of(Vector2(shape[1]) / float(shape[2]))
				var bar: UiLandBar = UiLandBar.new()
				var land: LandTool = LandTool.new()
				land.mode = mode as LandTool.Mode
				bar.rebuild(form, false)
				bar.bind(land)
				bar.size = Vector2(shape[1])
				bar._lay_out()
				# Offsets from the bottom edge: the bottom of each row. The rows stand
				# one over the other on a screen that is not Compact, at normal text.
				var where: String = "%s %d%% mode %d" % [shape[0], roundi(text * 100.0), mode]
				if form != UiScale.Form.COMPACT and text <= 1.3:
					var reach: float = maxf(bar._row_h, bar.wrapped_height(bar._modes, bar.size.x * 0.5 - UiScale.dp(9.0)))
					var gap: float = -bar._options.offset_bottom - (-bar._modes.offset_bottom)
					assert_true(gap + 0.5 >= reach, "%s: the options start %.0f over the modes, the modes are %.0f tall" % [where, gap, reach])
				bar.free()


func test_the_wrapped_height_counts_lines() -> void:
	var shape: Array = SHAPES[0]
	Probe.use(shape)
	var bar: UiLandBar = UiLandBar.new()
	bar.rebuild(UiScale.form_of(Vector2(shape[1]) / float(shape[2])), false)
	var one_line: float = bar.wrapped_height(bar._modes, UiScale.dp(2000.0))
	var two_lines: float = bar.wrapped_height(bar._modes, UiScale.dp(400.0))
	assert_true(two_lines > one_line * 1.8, "six modes in 400 dp take two lines: %.0f against %.0f" % [two_lines, one_line])
	bar.free()


func test_a_card_too_tall_for_either_side_keeps_its_buttons_out_of_the_hinge() -> void:
	var shape: Array = SHAPES[0]
	Probe.use(shape)
	var holder: Control = Control.new()
	var modal: UiModal = UiModal.new(420.0)
	modal.avoid_hinge = true
	modal.add_title("Paused", false)
	for i: int in 6:
		modal.body.add_child(UiKit.button("Row %d" % i, UiButton.Look.NORMAL, &"", 120.0, 56.0))
	holder.add_child(modal)
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	var size_dp: Vector2 = Vector2(shape[1]) / float(shape[2])
	var band: Vector2 = UiScale.hinge_band(size_dp.y)
	var safe: Rect2 = Probe.safe(shape)
	modal.card.size = Vector2(UiScale.dp(420.0), 0.0)
	var tall: float = modal.body.get_combined_minimum_size().y + UiScale.dp(32.0)
	# Six rows do not fit on either side of the band: this is the case.
	assert_true(tall > UiScale.dp(band.x) - safe.position.y and tall > safe.end.y - UiScale.dp(band.y), "the card is taller than both sides: %.0f, sides %.0f and %.0f" % [tall, UiScale.dp(band.x) - safe.position.y, safe.end.y - UiScale.dp(band.y)])
	modal._gap_over_band(safe, band)
	assert_not_null(modal._hinge_gap, "a gap went in")
	modal.card.size = Vector2(UiScale.dp(420.0), 0.0)
	Probe.sort_tree(holder)
	var top: float = modal.card.position.y
	var inside_top: float = UiScale.dp(band.x)
	var inside_bottom: float = UiScale.dp(band.y)
	assert_true(top >= safe.position.y and top + modal.card.size.y <= safe.end.y + 1.0, "the card stays in the safe area: top %.0f height %.0f" % [top, modal.card.size.y])
	for button: UiButton in Probe.buttons(modal):
		var rel: float = button.get_global_rect().position.y - modal.card.get_global_rect().position.y
		var from: float = top + rel
		var to: float = from + button.size.y
		assert_false(to > inside_top + 1.0 and from < inside_bottom - 1.0, "'%s' lies in the band: %.0f to %.0f, band %.0f to %.0f" % [button.label, from, to, inside_top, inside_bottom])
	modal._drop_hinge_gap()
	assert_null(modal._hinge_gap, "the gap goes when the card is fit again")
	holder.free()
