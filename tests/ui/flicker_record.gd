# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Records the notices of a busy park frame by frame and counts every reversal: a notice
## that fades down and up again, shows and hides and shows again, or moves and comes back
## within a second, with no new notice in between. Run from the repo root:
##     BATCH_OFF=1 godot --headless --fixed-fps 60 --path . --script res://tests/ui/flicker_record.gd -- --device=fold5,cover5 --text=100,150 --speed=1,4 --cycles=4
## The park is built by the bot for two months, then a script of building, panels, folding
## and bursts of news runs for the cycles (each is 1800 frames, 30 s). The recorder
## samples the message line, the next step line and the hint card every frame.
## "reversals: N" at the end is the sum, and the exit code is 1 when it is not 0.

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

const DEVICES: Dictionary = {
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625, "touch": 1},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625, "touch": 1},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0},
}
const CYCLE: int = 1800
## A reversal is a change that comes back within this many frames (one second).
const WINDOW: int = 60
static var _show_at: bool = false

var _devices: PackedStringArray = PackedStringArray(["fold5", "cover5"])
var _texts: Array[int] = [100, 150]
var _speeds: Array[int] = [1, 4]
var _cycles: int = 4
var _months: int = 2
var _verbose: bool = false
var _total: int = 0
var _moves: int = 0
var _sub: SubViewport
var _shell: UiAppShell
var _frame: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_texts.clear()
			for part: String in arg.trim_prefix("--text=").split(","):
				_texts.append(int(part))
		elif arg.begins_with("--speed="):
			_speeds.clear()
			for part2: String in arg.trim_prefix("--speed=").split(","):
				_speeds.append(int(part2))
		elif arg.begins_with("--cycles="):
			_cycles = int(arg.trim_prefix("--cycles="))
		elif arg.begins_with("--months="):
			_months = int(arg.trim_prefix("--months="))
		elif arg == "--verbose":
			_verbose = true
			_show_at = true
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	CampaignProgress.path_override = "user://dev/flicker_campaign.json"
	for percent: int in _texts:
		for device: String in _devices:
			for speed: int in _speeds:
				await _session(device, percent, speed)
	print("reversals: %d (moves seen: %d)" % [_total, _moves])
	quit(1 if _total > 0 else 0)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _session(device: String, percent: int, speed: int) -> void:
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	UiScale.has_inset_override = false
	UiSettings.text_percent = percent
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
	_shell._begin_new("clover_meadow_slice")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	var bot: RefCounted = Autopilot.new()
	bot.run(screen.park, _months * SimClock.TICKS_PER_MONTH)
	screen._end_shown = true
	screen.set_speed(speed)
	_frame = 0
	screen.next_clock = func() -> int: return _frame * 17
	await _frames(4)
	var names: Array[String] = ["toast", "next", "hint"]
	var series: Dictionary = {"toast": [], "next": [], "hint": []}
	var total_frames: int = _cycles * CYCLE
	for f: int in total_frames:
		_frame = f
		_script(screen, f % CYCLE, f / CYCLE, device)
		_money_burst(screen, f % CYCLE)
		await process_frame
		if not is_instance_valid(screen):
			break
		_sample(screen, series)
	var found: int = 0
	for key: String in names:
		var counts: Dictionary = _count(series[key], key)
		var line: int = int(counts["visible"]) + int(counts["alpha"]) + int(counts["place"]) + int(counts["size"]) + int(counts["jump"]) + int(counts["settle"])
		found += line
		_moves += int(counts["moved"])
		print("  %s %s text %d speed %dx: %s" % [device, key, percent, speed, JSON.stringify(counts)])
	_total += found
	if is_instance_valid(screen) and screen.view != null:
		# A live floating money word that was taken away is a blink too.
		_total += _count_of(screen.view, "money_restarted")
		print("  %s money words text %d speed %dx: started %d, skipped %d, restarted live %d" % [device, percent, speed, _count_of(screen.view, "money_started"), _count_of(screen.view, "money_skipped"), _count_of(screen.view, "money_restarted")])
	print("%s text %d speed %dx: %d reversals" % [device, percent, speed, found])
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


## What happens at a frame of the cycle: news, a ride panel, a page, a tool, a fold.
func _script(screen: UiParkScreen, at: int, cycle: int, device: String) -> void:
	match at:
		60:
			screen.add_news("Copper Comet opened.", true)
		120:
			screen.add_news("Copper Comet opened.", true)
		126:
			screen.add_news("Hedge Maze 1 passed its test.", true)
		300:
			if not screen.park.rides.ids.is_empty():
				screen.open_panel("ride", screen.park.rides.ids[0])
		330:
			screen.add_news("A guest was sick on Hedge Maze 1.", true)
		450:
			for panel: UiInfoPanel in screen.panels.duplicate():
				screen.close_panel(panel)
		600:
			screen.add_news("Cash is low. Tap to see.", true, screen.open_cash_card)
		780:
			screen.tools.start_place("ride", "carousel")
		840:
			screen.add_news("Done: first ride open.", true)
		900:
			screen.handle_back()
		960:
			screen.open_manage("finance")
		1050:
			screen.hint("Arrivals is kept by month only.", 3.0)
		1100:
			screen.handle_back()
		1150:
			_fold(device, true)
		1260:
			screen.add_news("The weather turned: heavy rain.", true)
		1300:
			_fold(device, false)
		1400:
			screen.hud.celebrate("Copper Comet passed its test. It is ready to open.")
		1500:
			for i: int in 4:
				screen.add_news("Burst news number %d." % (i + 1), true)
		1640:
			screen.hint("Not enough cash.", 3.0)
		1641:
			screen.hint("Still not enough cash.", 3.0)


## The name of the first control the message line lies over, for the verbose dump.
func _blocker(hud: UiHud) -> String:
	if hud.toast_panel == null or not hud.toast_panel.visible:
		return "-"
	var line: Rect2 = hud.toast_panel.get_global_rect()
	for item: Control in hud.avoid:
		if item != null and is_instance_valid(item) and item.is_visible_in_tree():
			var cut: Rect2 = line.intersection(item.get_global_rect())
			if cut.size.x > 1.0 and cut.size.y > 1.0:
				return "%s %s" % [item.name, str(item.get_global_rect())]
	return "-"


## A counter of the view by name, 0 when this version of the view has none.
func _count_of(view: Object, name: String) -> int:
	var value: Variant = view.get(name)
	return int(value) if value != null else 0


## A burst of money words, three a frame for a second and a half (what a very busy
## park could send). The sim sends them only for what the player pays, so this is
## a stress test of the view, not a count of what a player sees.
func _money_burst(screen: UiParkScreen, frame_in_cycle: int) -> void:
	if frame_in_cycle < 1700 or frame_in_cycle >= 1790 or screen.view == null:
		return
	var events: Array[Dictionary] = []
	for i: int in 3:
		events.append({"kind": "money.spent", "data": {"amount": 1500, "pos": Vector3(18.0 + float(i), 0.0, 24.0 + float(frame_in_cycle % 7))}})
	screen.view._events(events)


func _fold(device: String, narrow: bool) -> void:
	var other: String = "cover5" if device == "fold5" else ("fold5" if device == "cover5" else device)
	var spec: Dictionary = DEVICES[other if narrow else device]
	_sub.size = spec["size"]


func _sample(screen: UiParkScreen, series: Dictionary) -> void:
	var hud: UiHud = screen.hud
	var row: Array = _row(hud.toast_panel, hud.shown_serial)
	row.append(1 if screen.has_layer() else 0)
	row.append(_blocker(hud))
	(series["toast"] as Array).append(row)
	var step_id: int = hash(str(hud.next_line.step.get("id", ""))) if hud.next_line != null else 0
	(series["next"] as Array).append(_row(hud.next_line, step_id))
	(series["hint"] as Array).append(_row(screen._hint_panel, screen.hint_serial))


## [shown, alpha, x, y, w, h, serial] of a control.
func _row(item: Control, serial: int) -> Array:
	if item == null or not is_instance_valid(item):
		return [0, 0.0, 0.0, 0.0, 0.0, 0.0, serial]
	var shown: int = 1 if item.is_visible_in_tree() else 0
	var rect: Rect2 = item.get_global_rect()
	return [shown, item.modulate.a, rect.position.x, rect.position.y, rect.size.x, rect.size.y, serial]


## Counts the reversals of one control: shown, hidden and shown again; faded down and up
## again; moved and back; resized and back, each within WINDOW frames with no new
## notice (serial) between.
static func _count(rows: Array, key: String) -> Dictionary:
	var out: Dictionary = {"visible": 0, "alpha": 0, "place": 0, "size": 0, "moved": 0, "jump": 0, "settle": 0}
	var n: int = rows.size()
	var on: Array[bool] = []
	for r: Array in rows:
		on.append(int(r[0]) == 1 and float(r[1]) > 0.02)
	# A hard cut: the drawn alpha changes by more than a third in one frame.
	for k0: int in range(1 if key == "toast" else n, n):
		var was: float = float(rows[k0 - 1][1]) if int(rows[k0 - 1][0]) == 1 else 0.0
		var now: float = float(rows[k0][1]) if int(rows[k0][0]) == 1 else 0.0
		if absf(now - was) > 0.34:
			out["jump"] = int(out["jump"]) + 1
			if _show_at:
				print("    jump at frame %d (cycle frame %d): %.2f to %.2f" % [k0, k0 % CYCLE, was, now])
	# The next step line settles in one frame: a run of two or more frames in a row
	# with a change of place or size is a line that finds its size slowly.
	if key == "next":
		var run: int = 0
		for k3: int in range(1, n + 1):
			var changed: bool = false
			if k3 < n and on[k3 - 1] and on[k3]:
				for c: int in [2, 3, 4, 5]:
					if absf(float(rows[k3][c]) - float(rows[k3 - 1][c])) > 1.0:
						changed = true
			if changed:
				run += 1
			else:
				if run >= 2:
					out["settle"] = int(out["settle"]) + 1
					if _show_at:
						print("    next line settled over %d frames ending at %d (cycle frame %d)" % [run, k3 - 1, (k3 - 1) % CYCLE])
						for q: int in range(k3 - run - 2, mini(n, k3 + 1)):
							print("      f%d on=%d a=%.2f pos=(%.0f,%.0f) size=(%.0f,%.0f)" % [q, int(rows[q][0]), float(rows[q][1]), float(rows[q][2]), float(rows[q][3]), float(rows[q][4]), float(rows[q][5])])
				run = 0
	# Shown or hidden and back.
	var i: int = 1
	while i < n:
		if on[i] != on[i - 1]:
			var j: int = i + 1
			while j < n and j <= i + WINDOW:
				if on[j] != on[i]:
					break
				j += 1
			if j < n and j <= i + WINDOW and _same_serial(rows, i, j) and _cover_same(rows, i, j):
				out["visible"] = int(out["visible"]) + 1
				if _show_at:
					for q: int in range(maxi(0, i - 3), mini(n, j + 2)):
						print("      f%d on=%d a=%.2f pos=(%.0f,%.0f) size=(%.0f,%.0f) serial=%d cover=%s block=%s" % [q, int(rows[q][0]), float(rows[q][1]), float(rows[q][2]), float(rows[q][3]), float(rows[q][4]), float(rows[q][5]), int(rows[q][6]), str(rows[q][7]) if rows[q].size() > 7 else "?", str(rows[q][8]) if rows[q].size() > 8 else "?"])
					print("    visible reversal at frame %d (cycle frame %d), back at %d" % [i, i % CYCLE, j])
				i = j
		i += 1
	# Alpha down, then up.
	for k: int in range(1, n):
		var down: bool = on[k - 1] and on[k] and float(rows[k][1]) < float(rows[k - 1][1]) - 0.02
		if not down:
			continue
		for m: int in range(k + 1, mini(n, k + WINDOW)):
			if not (on[m - 1] and on[m]):
				break
			if float(rows[m][1]) > float(rows[m - 1][1]) + 0.02 and _same_serial(rows, k, m):
				out["alpha"] = int(out["alpha"]) + 1
				break
	# Place and size: a change while shown, and back within the window.
	for k2: int in range(1, n):
		if not (on[k2 - 1] and on[k2]):
			continue
		var moved: bool = absf(float(rows[k2][2]) - float(rows[k2 - 1][2])) > 1.0 or absf(float(rows[k2][3]) - float(rows[k2 - 1][3])) > 1.0
		var resized: bool = absf(float(rows[k2][4]) - float(rows[k2 - 1][4])) > 1.0 or absf(float(rows[k2][5]) - float(rows[k2 - 1][5])) > 1.0
		if moved:
			out["moved"] = int(out["moved"]) + 1
			if _comes_back(rows, on, k2, 2, 3):
				out["place"] = int(out["place"]) + 1
		if resized and _comes_back(rows, on, k2, 4, 5):
			out["size"] = int(out["size"]) + 1
			if _show_at:
				for q: int in range(k2 - 2, mini(n, k2 + 12)):
					print("      f%d on=%d a=%.2f pos=(%.0f,%.0f) size=(%.0f,%.0f)" % [q, int(rows[q][0]), float(rows[q][1]), float(rows[q][2]), float(rows[q][3]), float(rows[q][4]), float(rows[q][5])])
	return out


## A card opened or closed over the park between the two frames: a line that goes
## under a card, or comes back when it goes, is not a blink.
static func _cover_same(rows: Array, a: int, b: int) -> bool:
	if rows[a].size() < 8:
		return true
	for q: int in range(a, b + 1):
		if int(rows[q][7]) != int(rows[a][7]):
			return false
	return true


static func _same_serial(rows: Array, a: int, b: int) -> bool:
	return int(rows[a][6]) == int(rows[b][6]) and int(rows[a - 1][6]) == int(rows[a][6])


## True when the pair of columns at frame k changed from the value before it and goes
## back to that value within the window while shown and with no new notice.
static func _comes_back(rows: Array, on: Array[bool], k: int, c1: int, c2: int) -> bool:
	var home1: float = float(rows[k - 1][c1])
	var home2: float = float(rows[k - 1][c2])
	var serial: int = int(rows[k][6])
	for m: int in range(k + 1, mini(rows.size(), k + WINDOW)):
		if not on[m] or int(rows[m][6]) != serial:
			return false
		if absf(float(rows[m][c1]) - home1) <= 1.0 and absf(float(rows[m][c2]) - home2) <= 1.0:
			return true
	return false
