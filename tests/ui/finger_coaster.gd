# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Builds a coaster the way a player does on a phone: from an empty field, by
## tapping the real buttons with mouse events pushed into the viewport at the
## size of the device. It picks the type from the Build list, lays the track,
## closes the circuit, places the gates, tests, reads the result card and opens
## the ride. Nothing here sends a command itself. Needs a window:
##     bash scripts/gpu.sh 400 --path . --script res://tests/ui/finger_coaster.gd
## Options after "--": --device=fold,phone --types=corkscrew_coaster,launched_coaster,looping_coaster
## --out=user://fingerc/. Exit code 0 means every coaster was built and opened.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0},
}
const TRIES: int = 2

## What each type gets: [button id or label, count]. "lift" and "elements:Name"
## and "extras:Name" use the trays. "down" taps Down and Build until the track
## is within 5 m of the ground, then picks flat, because Down is a long slope on most types. The
## circuit is closed with the Close button.
const PLANS: Dictionary = {
	"looping_coaster": [
		["lift", 7], ["s0", 1], ["s-1", 7], ["s0", 1], ["t1", 2], ["s0", 2],
	],
	"corkscrew_coaster": [
		["lift", 3], ["s0", 1], ["elements:Corkscrew", 1], ["s0", 1], ["down", 1], ["s0", 1],
	],
	"launched_coaster": [
		["extras:Launch", 1], ["s0", 2], ["t1", 2], ["s0", 1],
	],
	# The tracked rides that are not coasters, each with only its own pieces.
	"go_karts": [
		["s0", 3], ["t1", 1], ["s0", 2],
	],
	# A flat channel: the drops are covered by the reach test. A flume that ends
	# 1 or 2 m above its station finds no way back (reported to the lead).
	"log_flume": [
		["s0", 3], ["t1", 1], ["s0", 2],
	],
	"monorail": [
		["s0", 3], ["t1", 1], ["s0", 2],
	],
	# A second station: a run of platform pieces out from the first, then the
	# circuit closes and each station gets its gates.
	"monorail_2": [
		["s0", 3], ["elements:Station platform", 4],
	],
}

var _devices: PackedStringArray = PackedStringArray(["fold", "phone"])
var _types: PackedStringArray = PackedStringArray(["corkscrew_coaster", "launched_coaster"])
var _out: String = "user://fingerc/"
## Text size in percent, 100 to 200.
var _percent: int = 100
var _sub: SubViewport
var _shell: UiAppShell
var _screen: UiParkScreen
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger")
var _taps: int = 0
var _lost_focus: bool = false
var _text: String = ""
## Launch speed in tenths of a meter per second to set before the test, or 0.
var _launch: int = 0
## The ride type for a plan whose name has a suffix, like monorail_2.
const BASE_TYPES: Dictionary = {"monorail_2": "monorail"}


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--types="):
			_types = arg.trim_prefix("--types=").split(",")
		elif arg.begins_with("--launch="):
			_launch = int(arg.trim_prefix("--launch="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	root.focus_exited.connect(func() -> void: _lost_focus = true)
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		UiSettings.text_percent = _percent
		UiSettings.apply_scale()
		for type_id: String in _types:
			for i: int in TRIES:
				var before: int = _failed
				_lost_focus = false
				await _try(device, spec["size"], type_id)
				if _failed == before or not _lost_focus or i == TRIES - 1:
					break
				print("finger: the window lost focus, trying again")
				_failed = before
	print("finger: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * _types.size()))


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _say(device: String, type_id: String, ok: bool, words: String) -> void:
	_guard.step()
	print("finger: %s %s %s: %s (%d taps)" % ["ok  " if ok else "FAIL", device, type_id, words, _taps])
	if not ok:
		_failed += 1


func _try(device: String, size: Vector2i, plan_id: String) -> void:
	var type_id: String = BASE_TYPES.get(plan_id, plan_id)
	_taps = 0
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
	_screen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return
	var park: Park = _screen.park
	_screen.set_speed(0)
	var w: World = park.world
	# Every plan needs level ground and room for long slopes, so it goes to the
	# nearest big level square.
	var spot: Vector2i = _flat_spot(w)
	var site: Vector3 = Vector3(spot.x * World.TILE + 2.0, 0.0, spot.y * World.TILE + 2.0)
	site.y = w.ground_at(site.x, site.z)
	_screen.view.camera().focus_on(site, true)
	await _frames(3)
	# Build, then the card of the type.
	await _tap(_find_under(_screen, "Build"))
	await _frames(4)
	# A ride that is not a coaster lives on another tab of the list.
	var def: RideDef = park.defs.rides.get(type_id)
	if def != null and def.category != "coaster":
		var chip: UiButton = _find_under(_screen, {"water": "Water", "transport": "Transport", "thrill": "Thrill"}.get(def.category, "Gentle"))
		if chip != null:
			await _tap(chip)
			await _frames(4)
	var card_button: UiButton = _card_button(type_id)
	for i: int in 30:
		if card_button != null:
			break
		await _frames(2)
		card_button = _card_button(type_id)
	if card_button == null:
		_say(device, type_id, false, "no New track button for the type in the Build list")
		await _close()
		return
	# The list is long: scroll to the card, as one swipe would (counted as one tap).
	var sheet: UiBuildSheet = _screen.layers.back() as UiBuildSheet
	if sheet != null and not _screen.get_viewport_rect().encloses(card_button.get_global_rect()):
		sheet._scroller.ensure_control_visible(card_button)
		_taps += 1
		await _frames(4)
	await _snap(device, type_id, "1_list")
	await _tap(card_button)
	await _frames(6)
	var panel: UiTrackPanel = _screen.track_panel
	if panel == null or _screen.tools.track == null:
		print("finger: card at %s size %s, track tool %s, panel %s" % [str(card_button.get_global_rect()), str(card_button.size), str(_screen.tools.track), str(panel)])
		_say(device, type_id, false, "no track window opened")
		await _close()
		return
	# The station. A facing with no room is turned with the Right button.
	for turn: int in 4:
		await _tap_id(&"build")
		await _frames(2)
		if _screen.tools.track.ride_id != 0:
			break
		await _tap_id(&"t1")
	var ride_id: int = _screen.tools.track.ride_id
	if ride_id == 0:
		_say(device, type_id, false, "the station was not built: %s" % str(_screen.tools.track.readout().get("line1")))
		await _close()
		return
	var ride: Ride = park.rides.ride(ride_id)
	# The layout.
	for step: Array in PLANS[plan_id]:
		var key: String = str(step[0])
		for i: int in int(step[1]):
			if key == "down":
				for n: int in 8:
					var tip: Vector3 = ride.track.end_position(true)
					if tip.y - park.world.ground_at(tip.x, tip.z) <= 5.0:
						break
					await _tap_id(&"s-1")
					await _tap_id(&"build")
				await _tap_id(&"s0")
			elif key == "lift":
				# The lift stays selected between pieces, so tap it once.
				if str(_screen.tools.track.selection.get("modifier", "")) != "lift":
					await _tap_id(&"lift")
				await _tap_id(&"s1")
			elif key.begins_with("elements:"):
				await _tap_id(&"elements")
				await _tap(_find_under(panel._tray, key.trim_prefix("elements:")))
			elif key.begins_with("extras:"):
				await _tap_id(&"extras")
				await _tap(_find_under(panel._tray, key.trim_prefix("extras:")))
			else:
				await _tap_id(StringName(key))
			var before: int = ride.track.segments.size()
			await _tap_id(&"build")
			var tail: Vector3 = ride.track.end_position(true)
			print("finger: %s: end height %.1f m, ground %.1f m, tile (%d, %d), map %d by %d" % [key, tail.y, park.world.ground_at(tail.x, tail.z), floori(tail.x / World.TILE), floori(tail.z / World.TILE), park.world.width, park.world.height])
			if ride.track.segments.size() <= before:
				print("finger: nothing built for %s: %s" % [key, str(_screen.tools.track.readout().get("line1"))])
	if _launch > 0:
		print("finger: launch speed %d set: %s" % [_launch, str(_screen.tools.track.set_speed("launch", _launch))])
	await _snap(device, type_id, "2_track")
	# Close the circuit with the context button.
	await _tap_id(&"context")
	var waited: int = 0
	while _screen.tools.track.is_searching() and waited < 900:
		await _frames(1)
		waited += 1
	print("finger: after the search the strip says '%s', build says '%s'" % [str(_screen.tools.track.readout().get("line1")), str(panel.controls[&"build"].label)])
	await _tap_id(&"build")
	if not bool(_screen.tools.track.readout().get("closed", false)):
		_say(device, type_id, false, "the circuit did not close: %s" % str(_screen.tools.track.readout().get("line1")))
		await _snap(device, type_id, "3_open")
		await _close()
		return
	# One Place for each gate: two for a single station, two more for each other.
	for i: int in 8:
		if not str(panel.controls[&"build"].label).begins_with("Place"):
			break
		await _tap_id(&"build")
	await _frames(3)
	# The game offers to draw a path to the ride. Not now: this test opens the ride.
	var offer: UiConfirm = null
	for i: int in 30:
		for layer: Control in _screen.layers:
			if is_instance_valid(layer) and layer is UiConfirm:
				offer = layer
		if offer != null:
			break
		await _frames(1)
	if offer != null:
		print("finger: offer shown, accept '%s', cancel '%s'" % [offer.accept_button.label, offer.cancel_button.label])
		# "Connect for me" joins the ride to the paths. With no path near, the offer
		# is to draw one, which this test does not do.
		await _tap(offer.accept_button if offer.accept_button.label.begins_with("Connect") else offer.cancel_button)
		await _frames(4)
	await _snap(device, type_id, "3_gates")
	print("finger: stations %d, problem for each: %s" % [RideLink.station_count(ride), str([RideLink.problem(park, ride, 0), RideLink.problem(park, ride, 1) if RideLink.station_count(ride) > 1 else "-"])])
	# Test, with the real button, then let the lap run.
	var test_button: UiButton = panel.controls[&"context"]
	if str(test_button.label) != "Test":
		_say(device, type_id, false, "no Test button, the context button says '%s'" % test_button.label)
		await _close()
		return
	var names: PackedStringArray = PackedStringArray()
	for layer: Control in _screen.layers:
		if is_instance_valid(layer):
			names.append("%s %s" % [layer.get_class(), str(layer.get_script().get_global_name()) if layer.get_script() != null else ""])
	print("finger: layers before Test: %s, Test button at %s visible %s" % [str(names), str(test_button.get_global_rect()), str(test_button.is_visible_in_tree())])
	await _tap(test_button)
	await _frames(4)
	print("finger: after Test: state %s, strip '%s', entrance %s exit %s, problem '%s', ride state %s, check %s" % [str(ride.track.test_state), str(_screen.tools.track.readout().get("line1")), str(ride.entrance), str(ride.exit), RideLink.problem(park, ride), str(ride.state), park.check(RideArea.ride_test(ride.id, false)).error])
	var guard: int = 0
	while ride.track.test_state != TrackRide.TestState.PASSED and ride.track.test_state != TrackRide.TestState.FAILED and guard < 400:
		for t: int in 200:
			park.tick()
		await process_frame
		guard += 1
	var card: UiTestCard = _result_card()
	for i: int in 90:
		if card != null:
			break
		await _frames(1)
		card = _result_card()
	var passed: bool = ride.track.test_state == TrackRide.TestState.PASSED
	print("finger: test %s, excitement %d intensity %d nausea %d, %s" % [str(ride.track.test_state), ride.excitement, ride.intensity, ride.nausea, ride.test_fail])
	await _snap(device, type_id, "4_result")
	if not passed:
		_say(device, type_id, false, "the test failed: %s (card %s)" % [ride.test_fail, "shown" if card != null else "missing"])
		await _close()
		return
	if card == null:
		_say(device, type_id, false, "the test passed but no result card showed")
		await _close()
		return
	await _tap(_find_under(card, "Just open"))
	await _frames(4)
	var opened: bool = ride.state == Ride.State.OPEN
	_say(device, type_id, opened, "opened" if opened else "state %s" % str(ride.state))
	await _close()


## The middle of the owned square nearest the gate that is level, so the plan never
## meets a hill and a path is near. Prints how flat.
func _flat_spot(w: World) -> Vector2i:
	var best: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 14
	var best_range: int = 1000
	var best_dist: int = 1000000
	var span: int = 40
	for y: int in range(2, w.height - span - 2, 3):
		for x: int in range(2, w.width - span - 2, 3):
			var low: int = 1000
			var high: int = -1000
			var owned: bool = true
			for yy: int in range(y, y + span, 2):
				for xx: int in range(x, x + span, 2):
					var h: int = w.tile_top(Vector2i(xx, yy))
					low = mini(low, h)
					high = maxi(high, h)
					if not w.is_owned(Vector2i(xx, yy)):
						owned = false
			var middle: Vector2i = Vector2i(x + span / 2, y + span / 2)
			var dist: int = (middle - w.gate_tile).length_squared()
			var flat: int = high - low
			if owned and (flat < best_range or (flat == best_range and dist < best_dist)):
				best_range = flat
				best_dist = dist
				best = middle
	print("finger: site %s, ground varies by %d m over %d tiles" % [str(best), best_range, span])
	return best


func _result_card() -> UiTestCard:
	for layer: Node in _screen.track_panel.get_children():
		if layer is UiTestCard and is_instance_valid(layer):
			return layer
	return null


func _card_button(type_id: String) -> UiButton:
	var def: RideDef = _screen.park.defs.rides.get(type_id)
	if def == null:
		return null
	var name_label: Label = null
	for node: Node in _all(_screen):
		if node is Label and (node as Label).text == def.name and (node as Label).is_visible_in_tree():
			name_label = node
			break
	if name_label == null:
		return null
	var card: Node = name_label.get_parent()
	while card != null and _first_button(card, "New track") == null:
		card = card.get_parent()
	return _first_button(card, "New track") if card != null else null


func _first_button(root_node: Node, label: String) -> UiButton:
	for node: Node in _all(root_node):
		if node is UiButton and (node as UiButton).label == label and (node as UiButton).is_visible_in_tree():
			return node
	return null


func _find_under(root_node: Node, label: String) -> UiButton:
	return _first_button(root_node, label)


func _all(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		out.append(n)
		for c: Node in n.get_children():
			stack.append(c)
	return out


func _close() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _tap_id(id: StringName) -> void:
	var panel: UiTrackPanel = _screen.track_panel
	var button: UiButton = panel.controls.get(id) if panel != null else null
	if button == null or not button.is_visible_in_tree() or button.disabled:
		print("finger: button %s is %s" % [id, "missing" if button == null else ("hidden" if not button.is_visible_in_tree() else "off: " + button.reason)])
		return
	await _tap(button)


## A button is pressed with a mouse event, which is what Godot makes of a
## touch on a control.
func _tap(button: UiButton) -> void:
	if button == null or not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
		print("finger: a button was not there to tap")
		return
	_taps += 1
	# A strip that scrolls (the Build tabs at 200%) is scrolled to the button first.
	var up: Node = button.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(button)
		await _frames(3)
	var at: Vector2 = button.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var e: InputEventMouseButton = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = pressed
		_sub.push_input(e, true)
		await _frames(2)
	await _frames(2)


func _snap(device: String, type_id: String, name_text: String) -> void:
	await _frames(3)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s_%s.png" % [_out, device, type_id, name_text]))
