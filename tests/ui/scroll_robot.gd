# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A finger robot for every scrolling menu. It puts the real app in the real
## window, pushes real touch events through Input (touch emulates the mouse, as on
## the phone), drags from random points at random times and compares the way of
## the finger with the way of the list. It counts what went wrong and why.
##     godot --headless --path . --script res://tests/ui/scroll_robot.gd -- --trials=60
## Options: --device=fold5,phone --menus=a,b --trials=N --speed=1 --seed=N --list
## The app is started as the game starts it: scenes/main.tscn (window, Main, shell),
## with a save folder of its own that is removed at the end. --order prints the order
## in which a touch and its mouse twin reach the input and the controls.
## --text=150 sets the text size in percent. --churn makes the menu build its rows
## again every few frames while a finger is down (a live refresh, worse than any
## real one). Menus without a list are said so with the reason.
## Exit code 0 means no drag failed (the count is printed per menu and cause).

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")
const EditorShots: GDScript = preload("res://tests/ui/shots_editor.gd")
const ShowShots: GDScript = preload("res://tests/ui/shots_show.gd")

const DEVICES: Dictionary = {
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625, "inset": Vector4(0, 0, 0, 0)},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625, "inset": Vector4(0, 0, 0, 0)},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "inset": Vector4(11, 0, 0, 5)},
}
const MENUS: PackedStringArray = [
	"settings", "info", "about", "campaign", "start", "saves",
	"build_gentle", "build_thrill", "build_coasters", "build_food", "scenery", "paths",
	"finance", "guests", "staffpage", "rides", "goal", "research", "marketing", "rating", "vip",
	"news", "pause", "park_card", "savelist", "settings_park",
	"ride_0", "ride_1", "ride_2", "ride_3", "stall_0", "stall_1", "guest_0", "guest_1", "staff_0", "staff_1",
	"editor_list", "show_page", "show_editor",
]
## Parts of a menu that keep a drag for themselves (a slider moves its knob).
const CLAIMERS: PackedStringArray = ["LineEdit", "UiShowTimeline", "UiRideView", "HSlider", "UiTrendBars"]

var _devices: PackedStringArray = PackedStringArray(["fold5"])
var _menus: PackedStringArray = MENUS
var _trials: int = 60
var _speed: int = 1
var _seed: int = 7
var _shell: UiAppShell
var _screen: UiParkScreen
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _frame_no: int = 0
var _world_on: bool = false
var _stats: Dictionary = {}
var _notes: PackedStringArray = PackedStringArray()
var _bad: int = 0
var _hover_diff: int = 0
var _text: int = 100
var _churn: bool = false
var _finger_down: bool = false
var _churn_host: Node = null
var _churns: int = 0
var _order: bool = false
var _main: Node = null
var _dev_folder: String = ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--menus="):
			_menus = arg.trim_prefix("--menus=").split(",")
		elif arg.begins_with("--trials="):
			_trials = int(arg.trim_prefix("--trials="))
		elif arg.begins_with("--text="):
			_text = int(arg.trim_prefix("--text="))
		elif arg == "--order":
			_order = true
		elif arg == "--churn":
			_churn = true
		elif arg.begins_with("--speed="):
			_speed = int(arg.trim_prefix("--speed="))
		elif arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg == "--list":
			print(", ".join(MENUS))
			quit(0)
			return
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	_dev_folder = "scroll_robot_%d" % OS.get_process_id()
	SaveStore.use_dev_folder(_dev_folder)
	_rng.seed = _seed
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Input.emulate_mouse_from_touch = true
	# The phone has a touch screen. The engine only scrolls lists by touch when it has one.
	Input.emulate_touch_from_mouse = true
	for device: String in _devices:
		var spec: Dictionary = DEVICES[device]
		UiScale.density_override = float(spec["density"])
		UiScale.touch_override = 1
		var inset: Vector4 = spec["inset"]
		UiScale.has_inset_override = inset != Vector4.ZERO
		UiScale.inset_override = inset
		UiSettings.text_percent = _text
		UiSettings.apply_scale()
		var size: Vector2i = spec["size"]
		root.size = size
		await _frames(3)
		await _start_main()
		if _shell == null:
			print("The app did not come up.")
			_bad += 1
			break
		if _order:
			await _order_probe()
			break
		for menu: String in _menus:
			await _menu(device, menu)
		_screen = null
		_main.queue_free()
		await _frames(5)
	_remove_dir("user://dev/%s" % _dev_folder)
	_report()
	quit(0 if _bad == 0 else 1)


## Starts the app as the game does: the main scene, then the shell it loads.
func _start_main() -> void:
	_shell = null
	_main = (ResourceLoader.load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(_main)
	for i: int in 1800:
		if _main.get("_shell") != null:
			break
		await process_frame
	_shell = _main.get("_shell") as UiAppShell
	await _frames(6)


func _remove_dir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		_remove_dir(path.path_join(sub))
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## Records what a touch does on its way: the input of every node, then the controls.
class OrderProbe extends Node:
	var seen: PackedStringArray = PackedStringArray()

	func _input(event: InputEvent) -> void:
		if event is InputEventMouseButton or event is InputEventScreenTouch:
			seen.append("input %s%s" % [event.get_class().trim_prefix("InputEvent"), " (mouse twin)" if event.device == InputEvent.DEVICE_ID_EMULATION else ""])


func _order_probe() -> void:
	var probe: OrderProbe = OrderProbe.new()
	root.add_child(probe)
	var pad: Control = Control.new()
	pad.position = Vector2(300, 300)
	pad.size = Vector2(300, 300)
	pad.z_index = 100
	root.add_child(pad)
	pad.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton or e is InputEventScreenTouch:
			probe.seen.append("gui %s" % e.get_class().trim_prefix("InputEvent")))
	_touch(Vector2(400, 400), true)
	await _frames(2)
	_touch(Vector2(400, 400), false)
	await _frames(2)
	for line: String in probe.seen:
		print("ORDER ", line)
	pad.queue_free()
	probe.queue_free()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
		_frame_no += 1
		if _world_on and _screen != null and is_instance_valid(_screen) and _screen.park != null:
			for t: int in _speed:
				_screen.park.tick()
			if _frame_no % 15 == 0:
				_screen._refresh()
		# A live rebuild under the finger: what a refresh does to a page, as often as we can.
		if _churn and _finger_down and _frame_no % 4 == 0 and _churn_host != null and is_instance_valid(_churn_host):
			_churns += 1
			if _churn_host is UiManageScreen:
				# A change in what the page shows: the page rebuilds, as it does live.
				var manage: UiManageScreen = _churn_host as UiManageScreen
				manage._sig = ""
				manage.refresh(false)
			elif _churn_host is UiInfoPanel:
				(_churn_host as UiInfoPanel).refresh()


# Opening menus ----------------------------------------------------------------

func _park() -> void:
	if _screen != null and is_instance_valid(_screen):
		return
	_shell._begin_new("clover_meadow_slice")
	await _frames(4)
	_screen = _shell.park_screen
	_screen.set_speed(0)
	var park: Park = _screen.park
	park.finance.cash = 50_000_000
	var bot: RefCounted = Autopilot.new()
	bot.run(park, 2 * SimClock.TICKS_PER_MONTH)
	park.weather.start(park, "temperate")
	park.finance.max_loan = 5000000
	park.finance.loan_rate = 600
	park.rating.live = true
	var def: ScenarioDef = park.scenario.def
	var locked: PackedStringArray = PackedStringArray()
	for id: Variant in park.defs.rides.keys():
		if not def.available.has(str(id)) and locked.size() < 5:
			locked.append(str(id))
	def.research = locked
	park.research.start(park)
	await _frames(6)


func _clear_park() -> void:
	if _screen == null or not is_instance_valid(_screen):
		return
	for layer: Control in _screen.layers.duplicate():
		if is_instance_valid(layer):
			layer.queue_free()
	for panel: UiInfoPanel in _screen.panels.duplicate():
		_screen.close_panel(panel)
	if _screen.tools.tool_name() != "":
		_screen.tools.close_tool()
	await _frames(3)


## Opens the menu and returns the node its lists live under.
func _open(menu: String) -> Node:
	_world_on = false
	var shell_menus: PackedStringArray = ["settings", "info", "about", "campaign", "start", "saves"]
	if menu in shell_menus:
		if _screen != null and is_instance_valid(_screen):
			await _clear_park()
		_shell._free_park()
		_screen = null
		await _frames(2)
		match menu:
			"settings":
				_shell.show_screen(UiAppShell.Screen.FRONT)
				_shell.open_settings()
			"info":
				_shell.show_screen(UiAppShell.Screen.INFO)
			"about":
				_shell.show_screen(UiAppShell.Screen.ABOUT)
			"campaign":
				_shell.show_screen(UiAppShell.Screen.CAMPAIGN)
			"start":
				_shell.show_screen(UiAppShell.Screen.START)
			"saves":
				_shell.show_screen(UiAppShell.Screen.FRONT)
				_shell.open_saves()
		await _frames(2)
		return _shell
	if menu == "editor_list":
		if _screen != null and is_instance_valid(_screen):
			await _clear_park()
		_shell._free_park()
		_screen = null
		await EditorShots.page(_shell, "editor_list", self)
		return _shell
	await _park()
	await _clear_park()
	_world_on = true
	var sheet: UiBuildSheet = null
	match menu:
		"build_gentle", "build_thrill", "build_coasters", "build_food":
			_screen._open_build()
			await _frames(2)
			sheet = _screen.layers.back() as UiBuildSheet
			sheet._pick_group({"build_gentle": "Gentle", "build_thrill": "Thrill", "build_coasters": "Coasters", "build_food": "Food and drink"}[menu])
		"scenery":
			_screen._open_scenery()
		"paths":
			_screen._open_paths()
		"finance", "guests", "staffpage", "rides", "goal", "research", "marketing", "rating", "vip":
			_screen.open_manage({"staffpage": "staff"}.get(menu, menu))
		"news":
			_screen.add_news("Carousel passed its test.", false)
			_screen.add_news("Done: Open 2 rides.", false)
			_screen._open_news()
		"pause":
			_screen.open_pause_menu()
		"park_card":
			_screen._open_park()
		"savelist":
			_screen.open_save_list(UiSaveList.Kind.LOAD)
		"settings_park":
			_screen.open_settings()
		"show_page", "show_editor":
			await ShowShots.prepare(_screen, menu, self)
		_:
			var parts: PackedStringArray = menu.split("_")
			var kind: String = parts[0]
			var index: int = int(parts[1])
			var park: Park = _screen.park
			var ids: Array[int] = []
			match kind:
				"ride":
					for rid: int in park.rides.ids:
						ids.append(rid)
				"stall":
					for sid: int in park.stalls.ids:
						ids.append(sid)
				"staff":
					for fid: int in park.staff.ids:
						ids.append(fid)
				"guest":
					for gid: int in park.guests.ids:
						if park.guests.guest(gid).inside:
							ids.append(gid)
			if ids.is_empty():
				return null
			_screen.open_panel(kind, ids[0])
			await _frames(4)
			for panel: UiInfoPanel in _screen.panels:
				panel.select_tab(index if kind == "ride" else 0)
			return _screen.panels[0] if not _screen.panels.is_empty() else null
	await _frames(2)
	if not _screen.layers.is_empty():
		return _screen.layers.back() as Node
	return _screen


# Finding things to drag --------------------------------------------------------

func _lists(node: Node, out: Array[Dictionary]) -> void:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is ScrollContainer:
		var list: ScrollContainer = node as ScrollContainer
		if list.is_visible_in_tree() and list.size.x > 40.0 and list.size.y > 40.0:
			var rect: Rect2 = list.get_global_rect()
			if Rect2(Vector2.ZERO, Vector2(root.size)).encloses(rect.grow(-1.0)) or true:
				if list.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and _span(list, true) >= 40.0:
					out.append({"list": list, "vertical": true})
				if list.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED and _span(list, false) >= 40.0:
					out.append({"list": list, "vertical": false})
	for child: Node in node.get_children():
		_lists(child, out)


func _span(list: ScrollContainer, vertical: bool) -> float:
	var bar: ScrollBar = list.get_v_scroll_bar() if vertical else list.get_h_scroll_bar()
	return bar.max_value - bar.page


func _place(list: ScrollContainer, vertical: bool) -> float:
	if not is_instance_valid(list):
		return -1.0
	return float(list.scroll_vertical if vertical else list.scroll_horizontal)


func _hit(node: Node, point: Vector2) -> Control:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return null
	var kids: Array[Node] = node.get_children()
	for i: int in range(kids.size() - 1, -1, -1):
		var found: Control = _hit(kids[i], point)
		if found != null:
			return found
	if node is Control:
		var control: Control = node as Control
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
			return control
	return null


## What a touch at a point reaches, found again here on purpose and not by the
## game's own function: the last drawn control that takes the mouse, in the highest
## canvas layer, with every clipping list around it respected. Plain nodes are walked.
func _top(node: Node, point: Vector2) -> Control:
	var best: Array = [null, -2147483648]
	_scan(node, point, Rect2(-1e7, -1e7, 2e7, 2e7), 0, best)
	return best[0] as Control


func _scan(node: Node, point: Vector2, cut: Rect2, layer: int, best: Array) -> void:
	if node is Node3D or node is SubViewport:
		return
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	var here: int = layer
	if node is CanvasLayer:
		if not (node as CanvasLayer).visible:
			return
		here = (node as CanvasLayer).layer
	var inside: Rect2 = cut
	if node is Control:
		var control: Control = node as Control
		if control.clip_contents:
			inside = cut.intersection(control.get_global_rect())
		if not inside.has_point(point):
			return
		if control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point) and here >= int(best[1]):
			best[0] = control
			best[1] = here
	for child: Node in node.get_children():
		_scan(child, point, inside, here, best)


func _chain(control: Control, list: ScrollContainer) -> String:
	if not is_instance_valid(control):
		return "freed"
	var parts: PackedStringArray = PackedStringArray()
	var up: Node = control
	while up != null and up != list and parts.size() < 5:
		var label: String = up.get_class()
		var script: Script = up.get_script() as Script
		if script != null and script.get_global_name() != &"":
			label = str(script.get_global_name())
		if up is ScrollContainer:
			label += "[scroll]"
		parts.append(label)
		up = up.get_parent()
	return ">".join(parts)


func _kind_of(control: Control, list: ScrollContainer) -> String:
	var up: Node = control
	while up != null and up != list:
		var cls: String = up.get_class()
		var script: Script = up.get_script() as Script
		if script != null and script.get_global_name() != &"":
			cls = str(script.get_global_name())
		if cls in CLAIMERS:
			return "claim:" + cls
		if cls == "UiButton" and (up as UiButton).hold_repeat:
			return "repeat"
		up = up.get_parent()
	var name_own: String = control.get_class()
	var script_own: Script = control.get_script() as Script
	if script_own != null and script_own.get_global_name() != &"":
		name_own = str(script_own.get_global_name())
	if control is UiButton:
		return "button"
	if control is PanelContainer:
		return "card"
	if control is Label:
		return "label"
	if control is ScrollContainer:
		return "list"
	if name_own == "Control":
		return "gap"
	return name_own


# One menu -----------------------------------------------------------------------

func _menu(device: String, menu: String) -> void:
	var host: Node = await _open(menu)
	var opened_at: int = _frame_no
	if host == null:
		print("%s %s: nothing to open" % [device, menu])
		return
	var tried: int = 0
	var starved: int = 0
	var key: String = "%s/%s" % [device, menu]
	for trial: int in _trials * 3:
		if tried >= _trials:
			break
		var fresh: bool = trial % 3 == 0
		if fresh and trial > 0:
			host = await _open(menu)
			opened_at = _frame_no
			if host == null:
				break
			await _frames(_rng.randi_range(0, 60))
		elif trial == 0:
			await _frames(_rng.randi_range(0, 60))
		if not is_instance_valid(host):
			host = await _open(menu)
			opened_at = _frame_no
			if host == null:
				break
		var found: Array[Dictionary] = []
		_lists(host, found)
		if found.is_empty():
			starved += 1
			if starved > 3:
				break
			host = await _open(menu)
			opened_at = _frame_no
			continue
		var pick: Dictionary = found[_rng.randi() % found.size()]
		var done: bool = await _drag(key, pick["list"], bool(pick["vertical"]), host, opened_at, fresh)
		if done:
			tried += 1
	if tried == 0:
		print("%s: no scrolling list to try. %s" % [key, _why_no_list(host)])


## Says why a menu has nothing to drag: the panel is not there, or its content fits.
func _why_no_list(host: Node) -> String:
	if host == null or not is_instance_valid(host):
		return "the panel did not open"
	var all: Array[Node] = host.find_children("*", "ScrollContainer", true, false)
	var shown: PackedStringArray = PackedStringArray()
	for node: Node in all:
		var list: ScrollContainer = node as ScrollContainer
		if list.is_visible_in_tree():
			shown.append("%dx%d span v=%d h=%d" % [int(list.size.x), int(list.size.y), int(_span(list, true)), int(_span(list, false))])
	if shown.is_empty():
		return "it opened (%s) and has no list at all, so its content is fixed" % host.get_class()
	return "it opened and the content fits, lists: %s" % "; ".join(shown)


func _drag(key: String, list: ScrollContainer, vertical: bool, host: Node, opened_at: int, fresh: bool) -> bool:
	var rect: Rect2 = list.get_global_rect().intersection(Rect2(Vector2(8, 8), Vector2(root.size) - Vector2(16, 16)))
	if rect.size.x < 40.0 or rect.size.y < 40.0:
		return false
	if not fresh:
		list.scroll_vertical = _rng.randi_range(0, int(_span(list, true))) if vertical else list.scroll_vertical
		list.scroll_horizontal = _rng.randi_range(0, int(_span(list, false))) if not vertical else list.scroll_horizontal
		await _frames(3)
	var start: Vector2 = Vector2(_rng.randf_range(rect.position.x + 4.0, rect.end.x - 4.0), _rng.randf_range(rect.position.y + 4.0, rect.end.y - 4.0))
	var span0: float = _span(list, vertical)
	var cur0: float = _place(list, vertical)
	if span0 < 40.0:
		return false
	# Forward means the list moves on, which the finger does by moving back.
	var forward: bool = _rng.randf() < 0.5
	if cur0 <= 1.0:
		forward = true
	elif cur0 >= span0 - 1.0:
		forward = false
	var dist: float = _rng.randf_range(70.0, 520.0)
	var limit: float = (root.size.y if vertical else root.size.x) - 16.0
	var axis_pos: float = start.y if vertical else start.x
	var room: float = axis_pos - 8.0 if forward else limit - axis_pos
	dist = minf(dist, room)
	if dist < 50.0:
		return false
	var sign_f: float = 1.0 if forward else -1.0
	var delta: Vector2 = Vector2(0.0, -sign_f * dist) if vertical else Vector2(-sign_f * dist, 0.0)
	var fast: bool = _rng.randf() < 0.5
	var steps: int = 4 if fast else 16
	var every: int = 1 if fast else 3
	var hit: Control = _top(root, start)
	if hit == null or (hit != list and not list.is_ancestor_of(hit)):
		# Another control (the HUD, a card above) has this point.
		return false
	# A list inside this one that can go the finger's way has the drag, rightly.
	for inner: Node in list.find_children("*", "ScrollContainer", true, false):
		var inner_list: ScrollContainer = inner as ScrollContainer
		if inner_list.is_visible_in_tree() and inner_list.get_global_rect().has_point(start) and inner_list.has_method("can_scroll") and bool(inner_list.call("can_scroll", vertical, 1 if forward else -1)):
			return false
	var hit_id: int = hit.get_instance_id() if hit != null else 0
	var kind: String = _kind_of(hit, list) if hit != null else "none"
	var since_open: int = _frame_no - opened_at
	# Finger down.
	_churn_host = host
	_touch(start, true)
	_finger_down = true
	await _frames(2)
	var hovered: Control = root.gui_get_hovered_control()
	var hover_note: String = "same"
	if hovered != hit:
		_hover_diff += 1
		hover_note = _chain(hovered, null) if hovered != null else "nothing"
	var last: Vector2 = start
	var owners: PackedStringArray = PackedStringArray()
	for k: int in steps:
		var next: Vector2 = start + delta * float(k + 1) / float(steps)
		var drag: InputEventScreenDrag = InputEventScreenDrag.new()
		drag.index = 0
		drag.position = next
		drag.relative = next - last
		drag.velocity = drag.relative * 60.0 / float(every)
		last = next
		Input.parse_input_event(drag)
		await _frames(every)
		if k == steps - 1:
			for other: Node in root.find_children("*", "ScrollContainer", true, false):
				if other.has_method("is_dragged") and bool(other.call("is_dragged")):
					owners.append("%s%s" % ["PICK" if other == list else "OTHER", _chain(other as Control, null)])
	await _frames(1)
	var got: float = _place(list, vertical)
	var span1: float = _span(list, vertical)
	var rebuilt: bool = hit_id != 0 and (not is_instance_valid(instance_from_id(hit_id)) or not (instance_from_id(hit_id) as Node).is_inside_tree())
	_finger_down = false
	_touch(last, false)
	await _frames(2)
	var after: float = _place(list, vertical)
	await _frames(40)
	var settled: float = _place(list, vertical)
	var expect: float = clampf(cur0 + sign_f * dist, 0.0, span1)
	var want: float = expect - cur0
	var verdict: String = "ok"
	if absf(got - expect) > maxf(6.0, 0.04 * dist) and absf(want) >= 30.0:
		var moved: float = (got - cur0) / want
		if moved < 0.1:
			verdict = "none"
		elif moved < 0.9:
			verdict = "partial"
		elif moved > 1.1:
			verdict = "over"
		else:
			verdict = "ok"
	var cause: String = kind
	if rebuilt:
		cause = "rebuilt"
	elif since_open < 45:
		cause = "justopen"
	if kind.begins_with("claim:"):
		cause = kind
		verdict = "claim_" + ("moved" if absf(got - cur0) > 20.0 else "kept")
	var glide: String = ""
	if verdict == "ok" and fast and absf(want) >= 60.0 and absf(expect - span1) > 1.0 and expect > 1.0:
		glide = "glide" if absf(settled - after) >= 4.0 else "noglide"
	_count(key, cause, verdict)
	if glide != "":
		_count(key, cause, glide)
	if verdict != "ok" and not verdict.begins_with("claim") and _notes.size() < 400:
		_notes.append("%s %s cause=%s kind=%s start=%s dist=%d %s cur0=%d expect=%d got=%d settled=%d span=%d->%d since_open=%d chain=%s owner=%s hover=%s" % [key, verdict, cause, kind, str(start.round()), int(dist), "fast" if fast else "slow", int(cur0), int(expect), int(got), int(settled), int(span0), int(span1), since_open, _chain(hit, list), ";".join(owners), hover_note])
	return true


func _touch(at: Vector2, pressed: bool) -> void:
	var e: InputEventScreenTouch = InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = pressed
	Input.parse_input_event(e)


func _count(key: String, cause: String, verdict: String) -> void:
	var menu_stats: Dictionary = _stats.get(key, {})
	var cause_stats: Dictionary = menu_stats.get(cause, {})
	cause_stats[verdict] = int(cause_stats.get(verdict, 0)) + 1
	menu_stats[cause] = cause_stats
	_stats[key] = menu_stats
	if verdict in ["none", "partial", "over"]:
		_bad += 1


func _report() -> void:
	var totals: Dictionary = {}
	var cause_totals: Dictionary = {}
	for key: String in _stats.keys():
		var line: PackedStringArray = PackedStringArray()
		var menu_stats: Dictionary = _stats[key]
		var sum: Dictionary = {}
		for cause: String in menu_stats.keys():
			var cause_stats: Dictionary = menu_stats[cause]
			for verdict: String in cause_stats.keys():
				sum[verdict] = int(sum.get(verdict, 0)) + int(cause_stats[verdict])
				totals[verdict] = int(totals.get(verdict, 0)) + int(cause_stats[verdict])
				var ck: String = cause + "/" + verdict
				cause_totals[ck] = int(cause_totals.get(ck, 0)) + int(cause_stats[verdict])
				if verdict in ["none", "partial", "over"]:
					line.append("%s %s=%d" % [cause, verdict, int(cause_stats[verdict])])
		print("ROW %s ok=%d none=%d partial=%d over=%d noglide=%d glide=%d claim=%d | %s" % [key, int(sum.get("ok", 0)), int(sum.get("none", 0)), int(sum.get("partial", 0)), int(sum.get("over", 0)), int(sum.get("noglide", 0)), int(sum.get("glide", 0)), int(sum.get("claim_moved", 0)) + int(sum.get("claim_kept", 0)), ", ".join(line)])
	print("TOTAL %s" % str(totals))
	var keys: Array = cause_totals.keys()
	keys.sort()
	for ck: String in keys:
		print("CAUSE %s %d" % [ck, int(cause_totals[ck])])
	for note: String in _notes:
		print("NOTE " + note)
	print("HOVERDIFF %d" % _hover_diff)
	print("CHURNS %d" % _churns)
