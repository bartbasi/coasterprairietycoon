# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The Connect card's new words in a real window: the note and price of a far way, too
## little money, water beside the station (Move), one free tile for two gates, and a
## long look with its moving dots. For each: the card lies inside the screen, every line
## of its words shows, and its buttons are 48 dp or more. Pictures in
## user://card_words/. Defaults to the cover at 150% text and the open Fold at 100%.
##     BATCH_OFF=1 bash scripts/gpu.sh 600 --path . --script res://tests/ui/shot_card_words.gd
## Exit code 0 means every check passed.

const Far: GDScript = preload("res://tests/tools/test_ride_link_far.gd")
const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}
const OUT: String = "user://card_words/"

var _sub: SubViewport
var _shell: UiAppShell
var _guard: FingerGuard = FingerGuard.new("card words")
var _failed: int = 0
var _runs: Array = [["cover", 150], ["fold", 100]]


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(tag: String, what: String, ok: bool, text: String) -> void:
	_guard.step()
	if not ok:
		_failed += 1
	print("card words: %s %s %s: %s" % ["ok  " if ok else "FAIL", tag, what, text])


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for run: Array in _runs:
		var spec: Dictionary = DEVICES[str(run[0])]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = int(run[1])
		UiSettings.apply_scale()
		await _device("%s%d" % [run[0], run[1]], spec["size"])
	print("card words: %d failed" % _failed)
	quit(_guard.finish(_failed, _runs.size() * 5 * 3))


func _device(tag: String, size: Vector2i) -> void:
	_sub = SubViewport.new()
	_sub.size = size
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(1)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	if _guard.loaded(_shell, tag):
		await _cards(tag, _shell.park_screen)
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _cards(tag: String, screen: UiParkScreen) -> void:
	var p: Park = screen.park
	var far: Variant = Far.new()
	RideLink.forget()
	var comet: Ride = far._coaster(p, Vector2i(42, 20), 1, Far.COMET)
	if comet == null:
		_say(tag, "setup", false, "the coaster by the pond")
		return
	p.finance.cash = 50_000_000
	# 1. A far way: the note, then the price.
	var plan: Dictionary = screen.tools.plan_connect(comet.id, true)
	await _show(tag, "1_far_note", screen, comet.id, plan)
	# 2. Too little money.
	var price: int = int(plan["cost"])
	RideLink.forget()
	p.finance.cash = price - 37400
	await _show(tag, "2_short", screen, comet.id, screen.tools.plan_connect(comet.id, true))
	p.finance.cash = 50_000_000
	RideLink.forget()
	# 3. Water beside a station.
	var res: CommandResult = p.execute(TrackArea.track_start("junior_coaster", 42, 19, 12, 1, 6))
	if res.ok:
		var wet: Ride = p.rides.ride(int(res.data["id"]))
		var f: TrackFinisher = TrackFinisher.new(p, wet.id, TrackFinisher.Style.SIMPLE)
		while not f.step(1000000):
			pass
		if not f.route.is_empty() and p.execute(f.command()).ok:
			await _show(tag, "3_water", screen, wet.id, screen.tools.plan_connect(wet.id, true))
		else:
			_say(tag, "3_water", false, "the station over the pond did not close")
	else:
		_say(tag, "3_water", false, "station: %s" % res.error)
	# 4. One free tile for two gates.
	var placed: CommandResult = p.execute(RideArea.ride_place("carousel", 30, 40, 0))
	if placed.ok:
		var r: Ride = p.rides.ride(int(placed.data["id"]))
		var w: World = p.world
		var body: Array[Vector2i] = r.body_tiles()
		var keep: Vector2i = Vector2i(-1, -1)
		for b: Vector2i in body:
			if not body.has(b + World.DIRS[2]):
				keep = b + World.DIRS[2]
				break
		for b: Vector2i in body:
			for d: int in 4:
				var t: Vector2i = b + World.DIRS[d]
				if not body.has(t) and t != keep and t != keep + World.DIRS[2]:
					w.owned[t.y * w.width + t.x] = 0
		RideLink.forget()
		await _show(tag, "4_one_tile", screen, r.id, screen.tools.plan_connect(r.id, true))
	else:
		_say(tag, "4_one_tile", false, "carousel: %s" % placed.error)
	# 5. A long look, with its dots.
	RideLink.forget()
	screen.tools.offer_now = comet.id
	var card: UiConnectCard = UiConnectCard.new(screen, comet.id)
	screen.tools.offer_now = 0
	card.avoid_hinge = true
	screen.add_layer(card)
	card._look_since = Time.get_ticks_msec() - UiConnectCard.LIVING_MS - 10
	await _frames(4)
	_check(tag, "5_looking", card)
	await _snap("%s_5_looking" % tag)
	_say(tag, "5_looking bar", card.living_bar != null and card.living_bar.visible or not bool(card.state["looking"]), "bar shown")
	card.cancel_button.pressed.emit()
	await _frames(2)


func _show(tag: String, what: String, screen: UiParkScreen, ride_id: int, plan: Dictionary) -> void:
	var card: UiConnectCard = UiConnectCard.new(screen, ride_id, plan)
	card.avoid_hinge = true
	screen.add_layer(card)
	await _frames(4)
	_check(tag, what, card)
	await _snap("%s_%s" % [tag, what])
	print("card words: %s %s words: %s | %s" % [tag, what, str(card.state["words"]), card.accept_button.label])
	card.quiet = false
	card.close()
	await _frames(2)


func _check(tag: String, what: String, card: UiConnectCard) -> void:
	var screen_rect: Rect2 = Rect2(Vector2.ZERO, Vector2(_sub.size))
	var box: Rect2 = card.card.get_global_rect()
	_say(tag, what + " inside", screen_rect.encloses(box), "card %s in %s" % [box, screen_rect.size])
	var label: Label = card.message_label
	_say(tag, what + " words", label.get_visible_line_count() >= label.get_line_count(), "%d of %d lines" % [label.get_visible_line_count(), label.get_line_count()])
	var least: float = UiScale.dp(48.0)
	var ok: bool = card.accept_button.size.y >= least - 0.5 and card.cancel_button.size.y >= least - 0.5 and card.accept_button.size.x >= least - 0.5
	_say(tag, what + " buttons", ok, "%s and %s, least %.0f" % [card.accept_button.size, card.cancel_button.size, least])


func _snap(name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s.png" % [OUT, name_text]))
