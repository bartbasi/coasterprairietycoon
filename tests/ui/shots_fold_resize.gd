# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The test card in a live scene while the screen changes under it, as when the
## Fold5 folds and opens: the SubViewport goes from the inner screen to the cover
## screen and back, twice, with the density of each. After every change: a picture,
## the card inside the screen, the nodes of the card counted (no leftovers, none
## orphaned) and the engineer's button live. At the end a real tap on a button.
## Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x720 --script res://tests/ui/shots_fold_resize.gd -- --out="<dir>"
## Exit code 1 when anything listed under "PROBLEM" was found.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const FIRST: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]
const FOLD: Dictionary = {"size": Vector2i(2176, 1812), "density": 2.4}
const COVER: Dictionary = {"size": Vector2i(2316, 904), "density": 2.6}

var _out: String = "user://shots_resize/"
var _only: String = ""
var _close_with: String = "close"
var _problems: PackedStringArray = PackedStringArray()
var _events: PackedStringArray = PackedStringArray()
var _engineer: Variant = null


class Same:
	extends TrackEngineer
	var wanted: Dictionary = {}
	var calls: int = 0

	func _init(park_in: Park, id_in: int, plan_in: Dictionary) -> void:
		super(park_in, id_in)
		wanted = plan_in

	## The plan comes after a few frames.
	func step(_budget: int = TrackEngineer.STEP) -> void:
		calls += 1
		if calls < 12:
			return
		plan = wanted
		finished = true


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--close="):
			_close_with = arg.trim_prefix("--close=")
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	await _scenario("failed_100", 100, false, "engineer", false)
	await _scenario("failed_150_scrolled", 150, false, _close_with, false)
	await _scenario("passed_after_fix", 100, true, "main", false)
	await _scenario("plan_with_the_resize", 100, false, "myself", true)
	# Let go of the fake engineer before the exit.
	UiEngineerDesk.factory = Callable()
	UiEngineerDesk.reset()
	_engineer = null
	await process_frame
	print("RESIZE events: ", ", ".join(_events))
	for line: String in _problems:
		print("PROBLEM ", line)
	print("RESIZE problems: %d" % _problems.size())
	quit(1 if not _problems.is_empty() else 0)


func _problem(text: String) -> void:
	_problems.append(text)


func _device(sub: SubViewport, spec: Dictionary) -> void:
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = 1
	UiScale.measure(sub)
	sub.size = spec["size"]


func _count(node: Node) -> int:
	return node.find_children("*", "", true, false).size()


func _scenario(title: String, percent: int, passed: bool, finish: String, same_frame: bool) -> void:
	if not _only.is_empty() and not title.begins_with(_only):
		return
	UiSettings.text_percent = percent
	UiSettings.apply_scale()
	var sub: SubViewport = SubViewport.new()
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sub)
	_device(sub, FOLD)
	var backdrop: ColorRect = ColorRect.new()
	backdrop.color = Color(0.35, 0.55, 0.35)
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub.add_child(backdrop)
	await process_frame
	UiEngineerDesk.reset()
	UiTestCard.engineered.clear()
	var park: Park = Fx.park(64)
	park.finance.cash = 100000000
	var ride: Ride = Fx.layout(park, 30, 30, 0, FIRST.duplicate(), false)
	Fx.run_test(park, ride.id)
	_engineer = null
	if passed:
		ride.track.test_state = TrackRide.TestState.PASSED
		ride.excitement = 286
		ride.intensity = 248
		ride.nausea = 152
		ride.why = PackedStringArray()
		ride.state = Ride.State.CLOSED
		UiEngineerDesk.factory = Callable()
		UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Put the chain lift on this climb. It carries the train over the top."]))
		UiEngineerDesk.note_fix(park, ride.id, 15300, 4000, 4000)
	else:
		# The real engineer's plan, handed over a few frames after the card opens, so
		# the command in it is one the park accepts.
		var real: TrackEngineer = TrackEngineer.new(park, ride.id)
		var guard_steps: int = 0
		while not real.finished and guard_steps < 100000:
			real.step(TrackEngineer.STEP * 50)
			guard_steps += 1
		var plan: Dictionary = real.plan
		if plan.is_empty():
			_problem("%s: the real engineer found no plan" % title)
		UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
			var made: Same = Same.new(park_in, id, plan)
			_engineer = made
			return made
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	card.engineer_requested.connect(func(_id: int) -> void: _events.append("%s: engineer" % title))
	card.myself_requested.connect(func(_id: int, _seg: int) -> void: _events.append("%s: myself" % title))
	card.ride_it_requested.connect(func(_id: int) -> void: _events.append("%s: main" % title))
	card.connect_requested.connect(func(_id: int) -> void: _events.append("%s: main" % title))
	card.open_requested.connect(func(_id: int) -> void: _events.append("%s: main" % title))
	card.closed.connect(func() -> void: _events.append("%s: closed" % title))
	sub.add_child(card)
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var specs: Array[Dictionary] = [FOLD, COVER, FOLD, COVER, FOLD]
	var names: Array[String] = ["fold", "cover", "fold", "cover", "fold"]
	var counts: Dictionary = {}
	var step: int = 0
	if same_frame:
		# The card opens, and the screen changes in the very frame the plan arrives.
		var guard: int = 0
		while guard < 200 and (_engineer == null or (_engineer as Same).calls < 11):
			await process_frame
			guard += 1
		step = 1
		_device(sub, specs[step])
	else:
		for i: int in 60:
			await process_frame
			if passed or UiEngineerDesk.state(park, ride.id) == UiEngineerDesk.State.READY:
				break
	for i: int in 10:
		await process_frame
	while step < specs.size():
		_check(title, step, names[step], sub, card, park, ride, passed, counts, orphans_before)
		var shot: String = ProjectSettings.globalize_path("%s%s_%d_%s.png" % [_out, title, step, names[step]])
		sub.get_texture().get_image().save_png(shot)
		step += 1
		if step < specs.size():
			# The tutorial points at the card's close button: a hold on it must stay good
			# for the rest of the frame the card is built again in.
			var held: Control = null
			if is_instance_valid(card) and card.body.get_child_count() > 0:
				var head: Node = card.body.get_child(0)
				held = head.get_child(head.get_child_count() - 1) as Control
			_device(sub, specs[step])
			if held != null and not is_instance_valid(held):
				_problem("%s step %d: the close button a tutorial held was freed at once" % [title, step])
			elif held != null:
				var again: Control = held as Control
				if again == null:
					_problem("%s step %d: the held close button could not be read" % [title, step])
			for i: int in 10:
				await process_frame
	# A real tap on a button at the end.
	await _finish(title, sub, card, finish)
	# The screen stays up (freeing a viewport with a picture just taken crashed the
	# exit of this run, not the game): the next scenario adds its own.
	sub.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await process_frame


## The card inside the screen, its nodes counted, the engineer's button live.
func _check(title: String, step: int, device: String, sub: SubViewport, card: UiTestCard, park: Park, ride: Ride, passed: bool, counts: Dictionary, orphans_before: int) -> void:
	var where: String = "%s step %d (%s)" % [title, step, device]
	if not is_instance_valid(card):
		_problem("%s: the card is gone" % where)
		return
	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(sub.size)).grow(1.0)
	var rect: Rect2 = card.card.get_global_rect()
	if not screen.encloses(rect):
		_problem("%s: the card is outside the screen: %s of %s" % [where, str(rect), str(screen)])
	var n: int = _count(card.card)
	var key: String = "%s_%s" % [device, "wrapped" if card._wrapped else "plain"]
	if counts.has(key) and int(counts[key]) != n:
		_problem("%s: %d nodes, %d the last time at this layout (%s)" % [where, n, int(counts[key]), key])
	counts[key] = n
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > orphans_before:
		_problem("%s: orphan nodes rose from %d to %d" % [where, orphans_before, orphans])
	if card.offer != null:
		if not card.offer.visible or card.offer.engineer_button.disabled:
			_problem("%s: the engineer's button is %s" % [where, "hidden" if not card.offer.visible else "grey"])
		if UiEngineerDesk.state(park, ride.id) != UiEngineerDesk.State.READY:
			_problem("%s: the engineer's plan is not ready" % where)
	elif not passed:
		_problem("%s: no engineer offer on the failed card" % where)
	print("RESIZE %s: nodes %d, card %s of %s, compact %s, scrolls %s, orphans %d" % [where, n, str(rect.size), str(Vector2(sub.size)), str(card.compact), str(card._wrapped), orphans])


## A tap with the pointer on the control's centre, as the finger does.
func _tap(sub: SubViewport, control: Control) -> void:
	var scroller: Node = control.get_parent()
	while scroller != null and not (scroller is ScrollContainer):
		scroller = scroller.get_parent()
	if scroller != null:
		(scroller as ScrollContainer).ensure_control_visible(control)
		await process_frame
	var at: Vector2 = control.get_global_rect().get_center()
	var move: InputEventMouseMotion = InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	sub.push_input(move, true)
	await process_frame
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		sub.push_input(event, true)
		await process_frame


func _finish(title: String, sub: SubViewport, card: UiTestCard, finish: String) -> void:
	if not is_instance_valid(card):
		return
	var target: UiButton = null
	match finish:
		"engineer":
			target = card.offer.engineer_button
		"myself":
			target = card.offer.myself_button
		"main":
			target = _primary(card)
		"close":
			var head: Node = card.body.get_child(0)
			target = head.get_child(head.get_child_count() - 1) as UiButton
	if target == null:
		_problem("%s: no %s button to press" % [title, finish])
		return
	# Focus: where the control takes it, it keeps it on this layout.
	if target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()
		await process_frame
		if sub.gui_get_focus_owner() != target:
			_problem("%s: the %s button did not take focus" % [title, finish])
	else:
		print("RESIZE %s: the %s button has no keyboard focus by design" % [title, finish])
	var before: int = _events.size()
	await _tap(sub, target)
	for i: int in 4:
		await process_frame
	var said: PackedStringArray = _events.slice(before)
	print("RESIZE %s: tapped %s, events %s" % [title, finish, str(said)])
	var wanted: String = "%s: %s" % [title, "closed" if finish == "close" else finish]
	if not said.has(wanted):
		_problem("%s: tapping %s did not give '%s' (got %s)" % [title, finish, wanted, str(said)])
	if is_instance_valid(card) and not card.is_queued_for_deletion():
		_problem("%s: the card is still open after the tap" % title)


func _primary(card: UiTestCard) -> UiButton:
	var head: Node = card.body.get_child(0)
	for child: Node in head.get_children():
		if child is UiButton and (child as UiButton).look == UiButton.Look.PRIMARY:
			return child as UiButton
	for node: Node in card.find_children("*", "UiButton", true, false):
		if (node as UiButton).look == UiButton.Look.PRIMARY and node.is_visible_in_tree():
			return node as UiButton
	return null
