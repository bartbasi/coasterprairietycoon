# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Cards open in the track builder through a change of shape, in a real window on the
## real shell, through UiParkScreen.rebuild_ui(). For each card (the failed test card,
## the passed card, the Demolish question, the ride stats, the effects card, and a card
## nobody gave a way to ask again) the window goes inner, cover, inner, cover. After
## every change the card must still be open, inside the screen, and its buttons at
## least 48 dp. Then a button is really pressed. A picker tray the player closes in
## the frame after a change must close, and the cards stay.
##     bash scripts/gpu.sh 600 --path . --script res://tests/ui/finger_cards.gd
## Exit code 0 means every check passed.

const Shots: GDScript = preload("res://tests/ui/shots_engineer.gd")
const SHAPES: Dictionary = {
	"inner": {"size": Vector2i(1920, 1598), "density": 2.316},
	"cover": {"size": Vector2i(2765, 1080), "density": 3.136},
	# The real Fold inside: 829 by 690 dp, hinge band 321 to 369 dp.
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625},
}

var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
var _checks: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("cards FAIL: ", what)


func _shape(name_text: String) -> void:
	UiScale.density_override = float(SHAPES[name_text]["density"])
	_sub.size = SHAPES[name_text]["size"]
	await create_timer(0.7).timeout
	await _frames(4)


func _buttons(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return out
	if node is UiButton:
		out.append(node as UiButton)
	for child: Node in node.get_children():
		out.append_array(_buttons(child))
	return out


## A fresh shell and a coaster open in the builder, its test failed or passed.
func _begin(failed: bool, shape: String = "inner") -> UiParkScreen:
	if _shell != null:
		_shell.queue_free()
		await _frames(2)
	await _shape(shape)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	screen.park.finance.cash = 50_000_000
	var ride: Ride = Shots.TrackFx.layout(screen.park, 30, 30, Shots.clear_z(screen.park), Shots.IDS.duplicate(), false)
	_say(ride != null, "a coaster to edit")
	if ride == null:
		return null
	Shots.TrackFx.run_test(screen.park, ride.id)
	if not failed and ride.track.test_state != TrackRide.TestState.PASSED:
		ride.track.test_state = TrackRide.TestState.PASSED
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = Shots.make
	screen.tools.edit_track(ride.id)
	await _frames(8)
	return screen


func _cards(screen: UiParkScreen) -> Array[UiModal]:
	return screen.track_panel.open_cards()


func _inside(screen: UiParkScreen, what: String) -> void:
	var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
	for card: UiModal in _cards(screen):
		_say(view.grow(0.5).encloses(card.get_global_rect()), "%s: the card %s is not inside the screen %s" % [what, card.get_global_rect(), view])
		for button: UiButton in _buttons(card):
			var rect: Rect2 = button.get_global_rect()
			if rect.size.x < 1.0:
				continue
			var name_text: String = button.label if not button.label.is_empty() else str(button.icon)
			_say(view.grow(0.5).encloses(rect), "%s: '%s' is off the screen %s" % [what, name_text, rect])
			_say(rect.size.x >= minimum and rect.size.y >= minimum, "%s: '%s' is %.0f x %.0f dp" % [what, name_text, rect.size.x / UiScale.k, rect.size.y / UiScale.k])


func _open_card(screen: UiParkScreen, kind: String, ride: Ride) -> void:
	var p: UiTrackPanel = screen.track_panel
	match kind:
		"failed", "passed":
			p.show_result(ride)
		"demolish":
			p.add_child(p._demolish_card("It takes the last piece."))
		"stats":
			p._show_stats()
		"effects":
			p.open_effects(1)
		"plain":
			# A card that never said how to ask again.
			var plain: UiConfirm = UiConfirm.new("A plain card", "Nobody can ask this again.", "Yes", "No", false)
			p.add_child(plain)
	await _frames(6)


func _walk(kind: String) -> void:
	var screen: UiParkScreen = await _begin(kind != "passed")
	if screen == null:
		return
	var ride: Ride = screen.park.rides.ride(screen.tools.track.ride_id)
	await _open_card(screen, kind, ride)
	var before: int = _cards(screen).size()
	_say(before >= 1, "%s: a card is open to start with" % kind)
	if before == 0:
		return
	await _inside(screen, "%s first" % kind)
	for name_text: String in ["cover", "inner", "cover", "inner"]:
		await _shape(name_text)
		_say(_cards(screen).size() == before, "%s on the %s: %d cards open, %d before" % [kind, name_text, _cards(screen).size(), before])
		await _inside(screen, "%s on the %s" % [kind, name_text])
	# Press a real button on the card after the turns.
	var pressed: bool = false
	for card: UiModal in _cards(screen):
		var target: UiButton = null
		for button: UiButton in _buttons(card):
			if button.label in ["Keep building", "Cancel", "No", "Done"] or button.tooltip_text == "Close":
				target = button
		if target != null and target.get_global_rect().size.x > 1.0:
			# A real tap at the middle of the button.
			await _tap_at(target.get_global_rect().get_center())
			pressed = true
	await _frames(6)
	_say(pressed, "%s: a closing button was found after the turns" % kind)
	var left: int = 0
	for card2: UiModal in _cards(screen):
		if not card2.is_queued_for_deletion():
			left += 1
	_say(left == 0 or kind == "failed", "%s: the card closed when its button was pressed (%d left)" % [kind, left])


## The layers of the park screen (the pause menu, the build menu, the park list, the
## Leave card) through the same turns. After each one the layer is still up, inside
## the screen, its buttons at least 48 dp, and every button as big as in a layer
## opened fresh at that shape.
func _layer_walk(kind: String) -> void:
	if _shell != null:
		_shell.queue_free()
		await _frames(2)
	await _shape("inner")
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	await _open_layer(screen, kind)
	var layer: Control = screen.layers[screen.layers.size() - 1] if not screen.layers.is_empty() else null
	_say(layer != null and is_instance_valid(layer), "%s: a layer is open to start with" % kind)
	if layer == null:
		return
	for name_text: String in ["cover", "inner", "cover", "inner"]:
		await _shape(name_text)
		_say(is_instance_valid(layer) and not layer.is_queued_for_deletion() and screen.layers.has(layer), "%s on the %s: the layer is still open" % [kind, name_text])
		if not is_instance_valid(layer):
			return
		var view: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
		var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 0.5
		for button: UiButton in _buttons(layer):
			var rect: Rect2 = button.get_global_rect()
			if rect.size.x < 1.0:
				continue
			var label: String = button.label if not button.label.is_empty() else str(button.icon)
			# The part a finger reaches: cut by every scroll list the button is in.
			var reach: Rect2 = rect
			var up: Node = button.get_parent()
			while up != null:
				if up is ScrollContainer:
					reach = reach.intersection((up as Control).get_global_rect())
				up = up.get_parent()
			if reach.size.x > 1.0 and reach.size.y > 1.0:
				_say(view.grow(0.5).encloses(reach), "%s on the %s: '%s' is off the screen %s" % [kind, name_text, label, reach])
			_say(rect.size.x >= minimum and rect.size.y >= minimum, "%s on the %s: '%s' is %.0f x %.0f dp" % [kind, name_text, label, rect.size.x / UiScale.k, rect.size.y / UiScale.k])
	# At the last shape, the same layer opened fresh has the same buttons.
	var kept: Dictionary = _sizes(layer)
	layer.queue_free()
	await _frames(4)
	await _open_layer(screen, kind)
	var fresh_layer: Control = screen.layers[screen.layers.size() - 1] if not screen.layers.is_empty() else null
	if fresh_layer == null:
		return
	var fresh: Dictionary = _sizes(fresh_layer)
	for label2: String in kept:
		if fresh.has(label2):
			var a: Vector2 = kept[label2]
			var b: Vector2 = fresh[label2]
			_say(absf(a.x - b.x) <= 3.0 and absf(a.y - b.y) <= 3.0, "%s: '%s' is %s after the turns, %s when opened fresh" % [kind, label2, str(a), str(b)])


## A popover stands next to the button that opened it. After the window changes
## shape that place is gone, so it must be closed: none may be left open.
func _popover_walk() -> void:
	if _shell != null:
		_shell.queue_free()
		await _frames(2)
	await _shape("inner")
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	for opener: String in ["_open_views", "_open_paths", "_open_date"]:
		screen.call(opener)
		await _frames(6)
		_say(_popovers(screen) == 1, "%s: one popover is open to start with" % opener)
		for name_text: String in ["cover", "inner"]:
			await _shape(name_text)
			_say(_popovers(screen) == 0, "%s: no popover is left open after the turn to the %s (%d)" % [opener, name_text, _popovers(screen)])
			if name_text == "cover":
				screen.call(opener)
				await _frames(6)
				_say(_popovers(screen) == 1, "%s: a popover opened on the cover is up" % opener)
		await _frames(4)


## How many popovers the park screen has open (not already closing).
func _popovers(screen: UiParkScreen) -> int:
	var count: int = 0
	for layer: Control in screen.layers:
		if layer is UiPopover and is_instance_valid(layer) and not layer.is_queued_for_deletion():
			count += 1
	return count


## The size of each labelled button of a layer, by label.
func _sizes(layer: Control) -> Dictionary:
	var out: Dictionary = {}
	for button: UiButton in _buttons(layer):
		if not button.label.is_empty() and button.get_global_rect().size.x > 1.0:
			out[button.label] = button.get_global_rect().size
	return out


func _open_layer(screen: UiParkScreen, kind: String) -> void:
	match kind:
		"pause":
			screen.open_pause_menu()
		"build":
			screen._open_build()
		"list":
			screen.open_save_list(UiSaveList.Kind.LOAD)
		"leave":
			screen.add_layer(UiSaveOpenCard.new("Leave this park and open another one?", true))
	await _frames(8)


func _tap_at(at: Vector2) -> void:
	for down: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		_sub.push_input(e, true)
		await _frames(2)
	await _frames(2)


## The failed card on the open Fold at every text size: no button of it in the hinge
## band (321 to 369 dp), the choices side by side (100 to 130%) or one under the other.
func _band() -> void:
	# Extra height under the buttons makes the card too tall to stand wholly above or
	# below the band, so it has to put the stretch inside or slide.
	for percent: int in [100, 130, 150]:
		for extra: int in ([0, 200, 330] if percent == 150 else [0, 60, 120, 180, 240, 300, 360]):
			UiSettings.text_percent = percent
			UiSettings.apply_scale()
			var screen: UiParkScreen = await _begin(true, "fold5")
			if screen == null:
				continue
			var ride: Ride = screen.park.rides.ride(screen.tools.track.ride_id)
			screen.track_panel.show_result(ride)
			await _frames(10)
			for card0: UiModal in _cards(screen):
				if card0 is UiTestCard and extra > 0:
					var spacer: Control = Control.new()
					spacer.custom_minimum_size.y = UiScale.dp(float(extra))
					card0.body.add_child(spacer)
			await _frames(40)
			var screen_dp: Vector2 = UiScale.size_dp(_sub)
			var band: Vector2 = UiScale.hinge_band(screen_dp.y)
			var seen: int = 0
			for card: UiModal in _cards(screen):
				for button: UiButton in _buttons(card):
					var rect: Rect2 = button.get_global_rect()
					if rect.size.x < 1.0:
						continue
					seen += 1
					var in_band: bool = rect.end.y > UiScale.dp(band.x) and rect.position.y < UiScale.dp(band.y)
					_say(not in_band, "%d%% text, %d dp more: '%s' lies in the hinge band %s" % [percent, extra, button.label, rect])
			_say(seen >= 3, "%d%% text: the failed card has its buttons (%d)" % [percent, seen])
	UiSettings.text_percent = 100
	UiSettings.apply_scale()


## A picker tray open, a change of shape, the player taps Back in the frame after:
## the cards close first, then the tray, one by one, nothing sticks.
func _tray() -> void:
	var screen: UiParkScreen = await _begin(true)
	if screen == null:
		return
	var p: UiTrackPanel = screen.track_panel
	var ride: Ride = screen.park.rides.ride(screen.tools.track.ride_id)
	p.show_result(ride)
	await _frames(4)
	p._show_tray(UiKit.label("Tray", 14.0, UiPal.INK))
	await _frames(2)
	await _shape("cover")
	await _frames(2)
	_say(p.has_tray(), "after the turn something is still open for Back")
	var rounds: int = 0
	while p.has_tray() and rounds < 6:
		p.close_tray()
		await _frames(3)
		rounds += 1
	_say(not p.has_tray(), "Back closes everything the player has open, one by one (%d presses)" % rounds)
	_say(rounds >= 1 and rounds <= 3, "no more than a press per card and tray (%d)" % rounds)
	# A tray opened after the turn is closed by Back in a later frame (the guard
	# only covers the frame of the change).
	p._show_tray(UiKit.label("Tray two", 14.0, UiPal.INK))
	await _frames(2)
	p.close_tray()
	await _frames(2)
	_say(p._tray == null or not is_instance_valid(p._tray) or p._tray.is_queued_for_deletion(), "a tray opened after the turn closes on Back")


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	UiScale.touch_override = 1
	UiSettings.text_percent = 100
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.size = SHAPES["inner"]["size"]
	UiScale.density_override = float(SHAPES["inner"]["density"])
	root.add_child(_sub)
	await _frames(1)
	# --only=band runs just the hinge band check (about two minutes).
	var only_band: bool = OS.get_cmdline_user_args().has("--only=band")
	if not only_band:
		for kind: String in ["failed", "passed", "demolish", "stats", "effects", "plain"]:
			await _walk(kind)
		await _tray()
	await _band()
	if only_band:
		print("cards: %d checks, %d failed" % [_checks, _failed])
		quit(1 if _failed > 0 else 0)
		return
	for layer_kind: String in ["pause", "build", "list", "leave"]:
		await _layer_walk(layer_kind)
	await _popover_walk()
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = Callable()
	print("cards: %d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)
