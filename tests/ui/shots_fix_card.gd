# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the failed test card at the size of the devices: the engineer's plan
## the same as the one tap repair (one paid button), and different from it (both,
## with a line under the repair). Needs a window:
##     bash scripts/gpu.sh 200 --path . --script res://tests/ui/shots_fix_card.gd -- --out="<dir>"

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FIRST: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]
const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6},
}

var _out: String = "user://shots_fix/"
## "same": the engineer's plan is the repair; "dearer": another change that costs more
## than the repair (both show); "cheaper": the real engineer, who asks less (one button).
var _mode: String = "same"


class Same:
	extends TrackEngineer
	var wanted: Dictionary = {}
	var calls: int = 0

	func _init(park_in: Park, id_in: int, plan_in: Dictionary) -> void:
		super(park_in, id_in)
		wanted = plan_in

	## The plan comes after a few frames, so the card is seen before and after.
	func step(_budget: int = TrackEngineer.STEP) -> void:
		calls += 1
		if calls < 12:
			return
		plan = wanted
		finished = true


var _texts: Array[int] = [100]
var _modes: Array[String] = ["same", "dearer", "cheaper", "passed"]
var _percent: int = 100


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--modes="):
			_modes.clear()
			for part: String in arg.trim_prefix("--modes=").split(","):
				_modes.append(part)
		if arg.begins_with("--text="):
			_texts.clear()
			for part: String in arg.trim_prefix("--text=").split(","):
				_texts.append(int(part))
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in DEVICES:
		for mode: String in _modes:
			_mode = mode
			var spec: Dictionary = DEVICES[device]
			UiScale.density_override = float(spec["density"])
			UiScale.touch_override = 1
			for percent: int in _texts:
				_percent = percent
				UiSettings.text_percent = percent
				UiSettings.apply_scale()
				await _shot(device, spec["size"])
	quit(0)


func _shot(device: String, size: Vector2i) -> void:
	var sub: SubViewport = SubViewport.new()
	sub.size = size
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sub)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.35, 0.55, 0.35)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.add_child(backdrop)
	await process_frame
	UiScale.measure(sub)
	UiEngineerDesk.reset()
	var park: Park = Fx.park(64)
	var ride: Ride = Fx.layout(park, 30, 30, 0, FIRST.duplicate(), false)
	Fx.run_test(park, ride.id)
	if _mode == "passed":
		# The card after the engineer's fix: Undo the fix, Ride panel, Save design, Keep building.
		ride.track.test_state = TrackRide.TestState.PASSED
		ride.excitement = 286
		ride.intensity = 248
		ride.nausea = 152
		ride.why = PackedStringArray()
		ride.state = Ride.State.CLOSED
		# A park with a coaster goal, this coaster too dull for it: the longest goal line.
		if not OS.get_cmdline_user_args().has("--nogoal"):
			park.scenario.def = DefLoader.new().load_all().scenario("s03_pinecone_hollow")
		ride.needs_test = false
		ride.goal_counted = true
		UiEngineerDesk.factory = Callable()
		UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Put the chain lift on this climb. It carries the train over the top."]))
		UiEngineerDesk.note_fix(park, ride.id, 15300, 4000, 4000)
	elif _mode != "cheaper":
		var fix: Dictionary = TrackArea.repair(park, ride.id)
		var command: Dictionary = (fix["command"] as Dictionary).duplicate(true)
		var cost: int = int(park.check(fix["command"]).cost) + 400
		if _mode == "dearer":
			command["commands"] = (command["commands"] as Array) + [{"type": "track_modify", "ride": ride.id, "segment": 27, "modifier": "brake", "brake_speed": 20}]
			cost += 3000
		var plan: Dictionary = {"command": {"type": "track_engineer", "ride": ride.id, "steps": command["commands"]}, "cost": cost, "fee": 400, "changes": [
			{"segment": 7, "what": "chain", "words": "Put the chain lift on this climb, to carry the train over the top."},
			{"segment": 27, "what": "brakes_added", "words": "Add brakes before the station, set to 2 m/s."}]}
		UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer: return Same.new(park_in, id, plan)
	else:
		UiEngineerDesk.factory = Callable()
	var card: UiTestCard = UiTestCard.new(park, ride, size.y > size.x * 0.75)
	sub.add_child(card)
	var before: Array = []
	var worst: float = 0.0
	for i: int in 400:
		await process_frame
		# Every frame after the first look: where the top and the two buttons are.
		if not before.is_empty() and card.offer != null:
			worst = maxf(worst, maxf(absf(card.card.position.y - float(before[0])), maxf(absf(card.offer.myself_button.global_position.y - float(before[1])), absf(card.offer.engineer_button.global_position.y - float(before[2])))))
		if before.is_empty() and i == 6 and card.offer != null:
			# The plan has not come yet: where the card and its buttons stand.
			before = [card.card.position.y, card.offer.myself_button.global_position.y, card.offer.engineer_button.global_position.y, card.card.size.y]
		if (UiEngineerDesk.state(park, ride.id) == UiEngineerDesk.State.READY or _mode == "passed") and i > 20:
			break
	for i: int in 6:
		await process_frame
	sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_fix_%s_%d.png" % [_out, device, _mode, _percent]))
	if not before.is_empty() and card.offer != null:
		var moved: float = maxf(absf(card.card.position.y - float(before[0])), maxf(absf(card.offer.myself_button.global_position.y - float(before[1])), absf(card.offer.engineer_button.global_position.y - float(before[2]))))
		print("shots fix card: %s %s the card grew from %d to %d px; its top and the buttons moved by %.1f px at the end, by %.1f px at most in any frame" % [device, _mode, int(before[3]), int(card.card.size.y), moved, worst])
	print("shots fix card: %s %s %d%% state %d card height %d of %d, top %d, bottom margin %d, scrolls %s, compact %s, fix box visible %s" % [device, _mode, _percent, UiEngineerDesk.state(park, ride.id), int(card.card.size.y), size.y, int(card.card.position.y), size.y - int(card.card.position.y + card.card.size.y), str(card._wrapped), str(card.compact), str(card._fix_box.visible) if card._fix_box != null else "none"])
	card.queue_free()
	sub.queue_free()
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = Callable()
	await process_frame
