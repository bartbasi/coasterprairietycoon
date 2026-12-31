# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Builds below the ground the way a player does on a phone and on the Fold5:
## the real screens and camera at the size of the device, with touch events
## pushed into the viewport. A path goes through a hill, a ramp leads down
## into the ground and another back up, a coaster dives under the ground and
## comes back, and guests walk the tunnel and ride. The hill is the only
## thing made by a command (a fixture); every build is a finger on the
## screen's own buttons. Needs a window:
##     bash scripts/gpu.sh 900 --path . --script res://tests/ui/finger_dig.gd
## Options after "--": --device=fold,phone --text=100|200 --out=user://finger_dig/
## --parts=tunnel,ramps,restroom,coaster,guests (all by default)
## Exit code 0 means every part worked on every device.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "inset": Vector4.ZERO},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "inset": Vector4(11, 0, 0, 5)},
}
## The hill made for the tunnel, north of the sandbox's start path, and its
## top. The sandbox ground is at 12 m.
const HILL: Rect2i = Rect2i(30, 41, 5, 5)
const HILL_TOP: int = 24
const GROUND: int = 12
## The tunnel: from the end of the start path north through the hill.
const TUNNEL_X: int = 32
const TUNNEL_FROM: int = 52
const TUNNEL_TO: int = 34
## The ramps: west off the start path, down, along and up again.
const RAMP_Y: int = 56
## Where the coaster's station goes, facing east.
const STATION: Vector2i = Vector2i(42, 54)
## Real seconds to wait for guests in the tunnel and on the coaster.
const GUEST_LIMIT_S: float = 150.0

var _devices: PackedStringArray = PackedStringArray(["fold", "phone"])
var _parts: PackedStringArray = PackedStringArray(["tunnel", "ramps", "restroom", "coaster", "guests"])
var _out: String = "user://finger_dig/"
var _sub: SubViewport
var _shell: UiAppShell
var _failed: int = 0
## Counts the steps and fails a run that did nothing or had no park screen.
var _guard: FingerGuard = FingerGuard.new("finger dig")
var _device: String = ""
## Text size in percent, 100 to 200.
var _percent: int = 100


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_percent = int(arg.trim_prefix("--text="))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--parts="):
			_parts = arg.trim_prefix("--parts=").split(",")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		_device = device
		await _play(device)
	print("finger dig: %d failed" % _failed)
	quit(_guard.finish(_failed, _devices.size() * 23))


func _play(device: String) -> void:
	await _open_device(device)
	_shell._begin_new("sandbox_meadow")
	await _frames(8)
	var screen: UiParkScreen = _shell.park_screen
	if not _guard.loaded(_shell, "the park"):
		return
	var park: Park = screen.park
	if not Underground.allowed(park):
		_say(false, "the sandbox does not allow underground building")
		await _close_device()
		return
	var hill: CommandResult = park.execute(LandArea.level(HILL, HILL_TOP))
	if not hill.ok:
		_say(false, "the hill fixture: %s" % hill.error)
	await _frames(6)
	await _tap_control(screen.hud.speed_buttons[0])
	if _parts.has("tunnel"):
		await _tunnel(screen)
	if _parts.has("ramps"):
		await _ramps(screen)
	if _parts.has("restroom"):
		await _restroom(screen)
	if _parts.has("coaster"):
		await _coaster(screen)
	if _parts.has("guests"):
		await _guests(screen)
	await _close_device()


# The path through the hill --------------------------------------------------------

func _tunnel(screen: UiParkScreen) -> void:
	var park: Park = screen.park
	screen.tools.bring_span_into_view(_world(park, Vector2i(TUNNEL_X, TUNNEL_FROM), GROUND), _world(park, Vector2i(TUNNEL_X, TUNNEL_TO), GROUND))
	await _frames(6)
	await _open_path_tool(screen)
	await _chip(screen, "Level")
	var points: Array[Vector2] = []
	for y: int in range(TUNNEL_FROM, TUNNEL_TO - 1, -1):
		points.append(_screen_of(screen, Vector2i(TUNNEL_X, y), GROUND))
	await _drag_points(points, false)
	var text: String = str(screen.tools.info().get("text", ""))
	_say(text.contains("Tunnel, ") and text.contains("below ground"), "the strip says the tunnel before building: %s" % text)
	await _snap("1_tunnel_ghost")
	await _lift(points[points.size() - 1])
	var below: int = 0
	for y: int in range(TUNNEL_TO, TUNNEL_FROM):
		for n: PathNode in park.world.paths.nodes_at(Vector2i(TUNNEL_X, y)):
			if Underground.path_state(park.world, n) == Underground.BELOW:
				below += 1
	_say(below >= 3, "the path goes through the hill: %d tiles below the ground" % below)
	_say(not park.world.paths.nodes_at(Vector2i(TUNNEL_X, TUNNEL_TO)).is_empty(), "the path comes out the far side")


# Ramps down and up ------------------------------------------------------------

func _ramps(screen: UiParkScreen) -> void:
	var park: Park = screen.park
	var w: World = park.world
	screen.tools.bring_span_into_view(_world(park, Vector2i(32, RAMP_Y), GROUND), _world(park, Vector2i(20, RAMP_Y), GROUND))
	await _frames(6)
	if screen.tools.path == null:
		await _open_path_tool(screen)
	# Down: each tile 2 m lower, west from beside the start path. The finger
	# is found at the deck of the stroke's end.
	await _chip(screen, "Down")
	screen.view.camera().focus_on(_world(park, Vector2i(29, RAMP_Y), GROUND - 4), true)
	await _frames(4)
	var down: Array[Vector2] = [_screen_of(screen, Vector2i(31, RAMP_Y), GROUND)]
	for i: int in 3:
		# The middle of each new piece's deck, where the player sees it.
		down.append(_screen_of(screen, Vector2i(30 - i, RAMP_Y), GROUND - 2 * (i + 2) + 1))
	await _drag_points(down, false)
	var text: String = str(screen.tools.info().get("text", ""))
	_say(text.contains("below ground"), "the ramp down says how deep: %s" % text)
	_say(screen.tools.underground_on(), "the view went below with the ramp")
	await _snap("2_ramp_down")
	print("finger dig: ramp down pieces %s" % str(screen.tools.path.pieces()))
	await _lift(down[down.size() - 1])
	var foot: Array[PathNode] = w.paths.nodes_at(Vector2i(28, RAMP_Y))
	_say(not foot.is_empty() and Underground.path_state(w, foot[0]) == Underground.BELOW, "the ramp leads below the ground")
	# Along, level, from the ramp's foot seen through the cut.
	var deep: int = GROUND - 8
	await _chip(screen, "Level")
	# Each stroke in the middle of the screen, clear of the chips.
	screen.view.camera().focus_on(_world(park, Vector2i(26, RAMP_Y), deep), true)
	await _frames(4)
	var level: Array[Vector2] = [_screen_of(screen, Vector2i(28, RAMP_Y), deep + 1)]
	for x: int in [27, 26, 25]:
		level.append(_screen_of(screen, Vector2i(x, RAMP_Y), deep))
	await _drag_points(level, false)
	print("finger dig: level pieces %s" % str(screen.tools.path.pieces()))
	await _lift(level[level.size() - 1])
	var along: Array[PathNode] = w.paths.nodes_at(Vector2i(25, RAMP_Y))
	_say(not along.is_empty() and along[0].z == deep, "the tunnel goes on level below the ground: %s" % str(screen.tools.info().get("text", "")))
	await _snap("3_tunnel_level")
	# Up: 2 m a tile out of the ground.
	await _chip(screen, "Up")
	screen.view.camera().focus_on(_world(park, Vector2i(23, RAMP_Y), deep + 4), true)
	await _frames(4)
	var up: Array[Vector2] = [_screen_of(screen, Vector2i(25, RAMP_Y), deep)]
	for i: int in 4:
		up.append(_screen_of(screen, Vector2i(24 - i, RAMP_Y), deep + 2 * i + 1))
	await _drag_points(up, false)
	print("finger dig: up pieces %s" % str(screen.tools.path.pieces()))
	await _lift(up[up.size() - 1])
	var top: Array[PathNode] = w.paths.nodes_at(Vector2i(21, RAMP_Y))
	_say(not top.is_empty() and Underground.path_state(w, top[0]) != Underground.BELOW, "the ramp up comes out of the ground: %s" % str(screen.tools.info().get("text", "")))
	_say(not screen.tools.underground_on(), "the view came up with the path")
	await _snap("4_ramp_up")
	await _tap_control(screen.tool_bar.cancel_button)
	await _frames(4)


# A restroom in the tunnel ---------------------------------------------------------

func _restroom(screen: UiParkScreen) -> void:
	var park: Park = screen.park
	var middle: Vector2i = Vector2i(TUNNEL_X, HILL.get_center().y)
	screen.view.camera().focus_on(_world(park, middle, GROUND), true)
	await _frames(4)
	# The Underground row of the Views list, cut round the middle of the screen.
	await _tap_control(screen.hud.buttons[&"views"])
	var row: UiButton = _labelled(_top(screen), "Underground")
	if row == null:
		_say(false, "the Views list has no Underground row")
		return
	await _tap_control(row)
	screen.tools.start_place("stall", "restroom")
	await _frames(4)
	await _touch_tap(_screen_of(screen, middle + Vector2i(1, 0), GROUND))
	var label: String = str(screen.tools.info().get("label", ""))
	_say(label.begins_with("Dig in, "), "the button says it digs in, with the price: %s" % label)
	await _snap("4b_restroom_ghost")
	await _tap_control(screen.tool_bar.confirm_button)
	var dug: bool = false
	for id: int in park.stalls.ids:
		dug = dug or Underground.stall_below(park.world, park.stalls.stall(id))
	_say(dug, "a restroom is dug in beside the tunnel: %s" % str(screen.tools.info().get("text", "")))
	await _tap_control(screen.tool_bar.cancel_button)
	await _tap_control(screen.hud.buttons[&"views"])
	row = _labelled(_top(screen), "Underground")
	if row != null:
		await _tap_control(row)
	_say(not screen.tools.underground_on(), "the Views row turned the view off")


# The coaster ------------------------------------------------------------------

func _coaster(screen: UiParkScreen) -> void:
	var park: Park = screen.park
	var tools: ToolHost = screen.tools
	tools.start_track("junior_coaster")
	await _frames(6)
	var track: TrackTool = tools.track
	if track == null:
		_say(false, "the track builder did not open")
		return
	var c: Dictionary = screen.track_panel.controls
	tools.bring_into_view(_world(park, STATION, GROUND))
	await _frames(4)
	for i: int in 4:
		if track.station_dir() == 1:
			break
		await _tap_control(c[&"t1"])
	await _touch_tap(_screen_of(screen, STATION, GROUND))
	await _tap_control(c[&"build"])
	if track.placing_station:
		_say(false, "the station: %s" % str(track.info()))
		return
	var ride: Ride = park.rides.ride(track.ride_id)
	# Down into the ground with the same buttons.
	await _tap_control(c[&"s-1"])
	var builds: int = 0
	while track.below_m() < 6 and builds < 12:
		await _tap_control(c[&"build"])
		builds += 1
	var line: String = str(track.readout()["line1"])
	_say(track.below_m() >= 6 and line.contains("below ground"), "the coaster dives: %s" % line)
	_say(tools.underground_on() and screen.view.underground_view_on(), "the view went below by itself")
	await _snap("5_dive")
	await _tap_control(c[&"s0"])
	var warned: bool = false
	for i: int in 3:
		warned = warned or str(track.readout()["warning"]) == TrackTool.TUNNEL_WARNING
		await _tap_control(c[&"build"])
	_say(warned, "the strip warns a tunnel costs more")
	# Turn back under the ground.
	await _tap_control(c[&"t-1"])
	builds = 0
	while not Tutorial.turned_back(ride) and builds < 8:
		await _tap_control(c[&"build"])
		builds += 1
	await _tap_control(c[&"t0"])
	await _tap_control(c[&"build"])
	# And up again, on a lift: the train has no speed left down there.
	await _tap_control(c[&"s1"])
	await _tap_control(c[&"lift"])
	builds = 0
	while (track.below_m() > 0 or int(ride.track.end_state(true)["z"]) < ride.track.station_z) and builds < 14:
		await _tap_control(c[&"build"])
		builds += 1
	await _tap_control(c[&"s0"])
	await _tap_control(c[&"build"])
	_say(track.below_m() == 0 and not tools.underground_on(), "the coaster came up and the view with it: %s" % str(track.readout()["line1"]))
	await _snap("6_up")
	# Close the circuit with the context button.
	if track.context_action() == "close":
		await _tap_control(c[&"context"])
		var until: int = Time.get_ticks_msec() + 8000
		while Time.get_ticks_msec() < until and not track.build_label().begins_with("Build "):
			await _frames(2)
		await _tap_control(c[&"build"])
	_say(ride.track.is_circuit_complete(), "the circuit closed: %s" % str(track.readout()["line1"]))
	# A test, the gates, Connect for me and Open it, by whatever the screen
	# offers, the way the tutorial goes: time running, Test first.
	if tools.is_paused:
		await _tap_control(c[&"pause"])
	var until_open: int = Time.get_ticks_msec() + 90000
	var said: String = ""
	while Time.get_ticks_msec() < until_open and ride.state != Ride.State.OPEN:
		var top: Control = _top(screen)
		var now: String = "top %s, context %s, state %d, tested %s, gates %s, link %s" % [top.get_class() if top != null else "none", track.context_action(), ride.state, ride.excitement >= 0, track.gates != null and track.gates.pending(), RideLink.problem(park, ride)]
		if now != said:
			print("finger dig: %s" % now)
			said = now
		var card: Node = null
		for child: Node in screen.track_panel.get_children():
			if child is UiTestCard and not child.is_queued_for_deletion():
				card = child
		if top is UiConfirm:
			await _tap_control((top as UiConfirm).accept_button)
		elif card != null:
			# The test's result: Keep building, to place the gates.
			var keep: UiButton = _labelled(card, "Keep building")
			if keep != null:
				await _snap("6b_test_result")
				await _tap_control(keep)
			else:
				await _frames(10)
		elif ride.excitement < 0 and track.context_action() == "test":
			await _tap_control(c[&"context"])
		elif ride.excitement < 0:
			await _frames(10)
		elif track.gates != null and track.gates.pending():
			await _tap_control(c[&"build"])
		else:
			await _frames(10)
	_say(RideLink.problem(park, ride).is_empty(), "the coaster's queue and exit are joined: %s" % RideLink.problem(park, ride))
	_say(ride.state == Ride.State.OPEN, "the coaster opened")
	if tools.track != null:
		await _tap_control(c[&"close"])
	await _frames(4)


# Guests ---------------------------------------------------------------------

func _guests(screen: UiParkScreen) -> void:
	var park: Park = screen.park
	if not screen.hud.visible:
		return
	await _tap_control(screen.hud.speed_buttons[4])
	# The Underground row of the Views list.
	await _tap_control(screen.hud.buttons[&"views"])
	var row: UiButton = _labelled(_top(screen), "Underground")
	_say(row != null, "the Views list has Underground")
	if row != null:
		await _tap_control(row)
	_say(screen.tools.underground_on(), "the Views row turned the view on")
	screen.tools.bring_into_view(_world(park, Vector2i(TUNNEL_X, 44), GROUND))
	var walked: bool = false
	var rode: bool = false
	var coaster: Ride = null
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r != null and r.track != null:
			coaster = r
	var shot_walk: bool = false
	var until: int = Time.get_ticks_msec() + roundi(GUEST_LIMIT_S * 1000.0)
	while Time.get_ticks_msec() < until and not (walked and rode):
		await _frames(10)
		for id: int in park.guests.ids:
			var g: Guest = park.guests.by_id.get(id)
			if g == null or not g.is_on_path():
				continue
			var p: Vector3 = g.position_at(park.clock.tick)
			if p.y < park.world.ground_at(p.x, p.z) - 0.5:
				walked = true
				break
		rode = coaster != null and coaster.riders_total > 0
		if walked and not shot_walk:
			shot_walk = true
			await _snap("7_guests_below")
	_say(walked, "guests walk below the ground")
	_say(rode, "guests ride the coaster")
	if coaster != null:
		screen.tools.bring_into_view(_world(park, STATION + Vector2i(8, -2), GROUND))
		await _frames(30)
		await _snap("8_riding")


# Helpers ----------------------------------------------------------------------

func _open_path_tool(screen: UiParkScreen) -> void:
	await _tap_control(screen.hud.buttons[&"paths"])
	var row: UiButton = _labelled(_top(screen), "Path")
	if row == null:
		_say(false, "the Paths list has no Path row")
		return
	await _tap_control(row)
	await _frames(3)


func _chip(screen: UiParkScreen, label: String) -> void:
	var chip: UiButton = _labelled(screen._height_chips, label)
	if chip == null:
		_say(false, "no %s chip" % label)
		return
	await _tap_control(chip)


func _labelled(node: Node, label: String) -> UiButton:
	if node == null:
		return null
	if node is UiButton and (node as UiButton).label == label and (node as UiButton).is_visible_in_tree():
		return node as UiButton
	for child: Node in node.get_children():
		var found: UiButton = _labelled(child, label)
		if found != null:
			return found
	return null


func _top(screen: UiParkScreen) -> Control:
	for i: int in range(screen.layers.size() - 1, -1, -1):
		if is_instance_valid(screen.layers[i]) and not screen.layers[i].is_queued_for_deletion():
			return screen.layers[i]
	return null


func _world(park: Park, t: Vector2i, y: int) -> Vector3:
	return Vector3(t.x * World.TILE + World.TILE * 0.5, float(y), t.y * World.TILE + World.TILE * 0.5)


func _screen_of(screen: UiParkScreen, t: Vector2i, y: int) -> Vector2:
	return screen.view.camera().to_screen(_world(screen.park, t, y))


func _say(ok: bool, text: String) -> void:
	_guard.step()
	print("finger dig: %s %s: %s" % ["ok  " if ok else "FAIL", _device, text])
	if not ok:
		_failed += 1


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _open_device(device: String) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = 1
	var inset: Vector4 = spec["inset"]
	UiScale.has_inset_override = inset != Vector4.ZERO
	UiScale.inset_override = inset
	UiSettings.text_percent = _percent
	UiSettings.apply_scale()
	_sub = SubViewport.new()
	_sub.size = spec["size"]
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_sub)
	await _frames(2)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(4)


func _close_device() -> void:
	_shell.queue_free()
	_sub.queue_free()
	await _frames(3)


func _mouse(at: Vector2, pressed: bool) -> void:
	var e: InputEventMouseButton = InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.global_position = at
	e.pressed = pressed
	_sub.push_input(e, true)


## A touch on a control arrives as a mouse event, which is what Godot makes
## of a touch on a control.
func _tap_control(control: Control) -> void:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		_say(false, "a control was not there to tap")
		return
	# A list that scrolls is scrolled to the control first, as a player would.
	var up: Node = control.get_parent()
	while up != null and not (up is ScrollContainer):
		up = up.get_parent()
	if up != null:
		(up as ScrollContainer).ensure_control_visible(control)
		await _frames(3)
	var at: Vector2 = control.get_global_rect().get_center()
	if not Rect2(Vector2.ZERO, Vector2(_sub.size)).has_point(at):
		_say(false, "a control is off the screen at %s" % str(at))
		return
	_mouse(at, true)
	await _frames(2)
	_mouse(at, false)
	await _frames(3)


func _touch(at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = pressed
	_sub.push_input(e, true)


func _touch_tap(at: Vector2) -> void:
	_touch(at, true)
	await _frames(2)
	_touch(at, false)
	await _frames(3)


## One finger down on the first point, through the others, and up unless
## told not to (then _lift() ends it).
func _drag_points(points: Array[Vector2], lift: bool) -> void:
	_touch(points[0], true)
	await _frames(2)
	for i: int in range(1, points.size()):
		for k: int in 4:
			var e: InputEventScreenDrag = InputEventScreenDrag.new()
			e.index = 0
			e.position = points[i - 1].lerp(points[i], float(k + 1) / 4.0)
			_sub.push_input(e, true)
			await _frames(1)
	if lift:
		await _lift(points[points.size() - 1])
	else:
		await _frames(3)


func _lift(at: Vector2) -> void:
	_touch(at, false)
	await _frames(5)


func _snap(name_text: String) -> void:
	await _frames(4)
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path("%s%s_%s.png" % [_out, _device, name_text]))
