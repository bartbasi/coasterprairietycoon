# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Renders the beta screens to PNG files. Run from the repo root with a real
## window (not headless):
##     godot --path . --script res://tests/ui/shots.gd -- --device=phone
## Options after `--`: --device=phone,fold,cover,windows (default all)
## --screens=front,start,... (default all)  --text=100|125|150|175|200
## --mirror  --out=res://docs/design/beta_screens/
## --audit  also checks every visible button: inside the safe area, not under
## another button. Prints each problem and exits with 1 when there is any.
##
## Layout audit, to run before a build (needs a real window, takes a minute):
##     godot --path . --script res://tests/ui/shots.gd -- --audit --device=phone,fold,windows,cover --out=user://audit/
## "audit problems: 0" and exit code 0 mean every screen passes on every device.
## Add --live=3 to run a bot-built Clover Meadow park for 3 months first, so the
## panels show real guests, queues and money (use --out=res://docs/design/beta_screens/live/).
## Add --text=200 to check the largest text size. The run_tests suite cannot do
## this: controls only lay out once the scene tree is running.
## Each shot renders in a SubViewport the size of the device screen with the
## device's density, so the result does not depend on the window. It never
## writes a save or the settings file.

const Autopilot: GDScript = preload("res://tools/bot/autopilot.gd")

const DEVICES: Dictionary = {
	# size in device pixels, density, touch, insets in dp (left, top, right, bottom)
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1, "inset": Vector4(11, 0, 0, 5)},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0, "inset": Vector4(0, 0, 0, 0)},
	# The Galaxy Z Fold5 as it really reports itself: 829 by 690 dp inside (the
	# hinge band 321 to 369 dp) and 882 by 344 dp outside. fold and cover above
	# are a little roomier, and hid a Land bar that wraps on the real Fold.
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
}
const ALL_SCREENS: PackedStringArray = [
	"front", "start", "start_saved", "campaign", "campaign_b", "campaign_c", "campaign_d", "sheet", "sheet_won", "sheet_saved", "sheet_locked", "sheet_sandbox",
	"info", "about", "settings", "park", "build", "build_gentle", "build_food", "build_coasters", "scenery", "paths", "tool", "ride", "stall", "guest", "staff",
	"finance", "guests", "staffpage", "rides", "goal", "pause", "track", "news", "news_cash", "end",
	"weather", "loans", "research", "marketing", "rating", "locked", "end_win", "end_loss",
	"graphs_empty", "graphs", "graphs_guests", "staffpage_guard", "staff_duties", "staff_zone", "staff_train", "staff_away", "zone_tool", "broken", "nextstep", "nextlines", "land_paint", "park_night",
	"cele_open", "cele_queue", "cele_test", "cele_open_night", "cele_queue_night", "cele_test_night",
	"path_tool", "paint_tool", "paint_on", "win_moment", "reasons",
	"scenery_walls", "scenery_lately", "set_row", "set_row_inside", "hud_night", "follow", "build_many",
	"panel_open", "panel_aside", "goal_coasters", "scenery_on_walls", "scenery_roofs",
	"cash_chip", "cash_card", "cash_last", "finance_cash",
	"land_raise", "land_level", "land_smooth", "land_water", "land_buy",
	"tutorial_look", "tutorial_station", "tutorial_build", "station_warns",
	"ready_goal", "ready_goal_list", "place_goal", "ready_goal_mine",
	"elements", "ride_gate", "ride_both", "park_card_gate",
]
## Not in the default run: drives the track window with its own buttons.
const EXTRA_SCREENS: PackedStringArray = ["coaster", "picker", "picker_b", "picker_c", "picker_locked", "elements", "extras", "slopes", "sizes", "builder_launch", "result_good", "result_fail", "result_fix", "result_nogates", "result_wild", "picker_water", "picker_transport", "builder_karts", "builder_flume", "builder_shuttle", "scenery_items", "ride_trains", "finance_short", "ride_operation", "ride_operation_flat", "ride_music", "finance_chart", "finance_chart_many", "result_brake", "end_win_gates", "connect_card", "ride_status", "engineer", "engineer_real", "engineer_after", "lean", "calm", "undo_fix", "undo_state", "finish", "final", "final_connect", "styles", "wild", "placed_more", "goal_lines", "ride_raise", "engineer_goal", "season_words", "gate_graph", "broken_hire", "grey_hint", "hire_lines", "connect_slope"]
## The staff, graph and notice screens are set up in shots_staff.gd.
const StaffShots: GDScript = preload("res://tests/ui/shots_staff.gd")
## The fireworks editor and VIP screens are set up in shots_show.gd (sandbox park).
const ShowShots: GDScript = preload("res://tests/ui/shots_show.gd")
const TrackFx: GDScript = preload("res://tests/track/track_fixtures.gd")
const CarryTest: GDScript = preload("res://tests/track/test_track_block_carry.gd")
## The track designer and saved design screens are set up in shots_design.gd.
const DesignShots: GDScript = preload("res://tests/ui/shots_design.gd")
## The scenario editor screens are set up in shots_editor.gd.
const EditorShots: GDScript = preload("res://tests/ui/shots_editor.gd")
## The sandbox setup page and the save lists are set up in shots_saves.gd.
const SaveShots: GDScript = preload("res://tests/ui/shots_saves.gd")
## The look screens (colors, program, music) are set up in shots_look.gd.
const LookShots: GDScript = preload("res://tests/ui/shots_look.gd")
## The goal line pictures are set up in shots_goal.gd.
const GoalShots: GDScript = preload("res://tests/ui/shots_goal.gd")
## The park engineer's choices are set up in shots_engineer.gd.
const EngineerShots: GDScript = preload("res://tests/ui/shots_engineer.gd")

var _devices: PackedStringArray = PackedStringArray(["phone", "fold", "cover", "windows"])
var _screens: PackedStringArray = ALL_SCREENS
var _text: int = 100
var _texts: Array[int] = []
var _mirror: bool = false
var _out: String = "res://docs/design/beta_screens/"
var _sub: SubViewport
var _shell: UiAppShell
var _suffix: String = ""
var _audit: bool = false
var _problems: int = 0
var _live_months: int = 0
var _device_now: String = ""
## --part=k/n runs every n-th screen from the k-th (1 to n), so the audit can go in parts.
var _part_k: int = 0
var _part_n: int = 0
## --quick leaves the pictures out (the audit needs the layout, not the file).
var _quick: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--screens="):
			_screens = arg.trim_prefix("--screens=").split(",")
		elif arg.begins_with("--text="):
			for part: String in arg.trim_prefix("--text=").split(","):
				_texts.append(int(part))
			_text = _texts[0]
		elif arg == "--mirror":
			_mirror = true
		elif arg.begins_with("--live="):
			_live_months = int(arg.trim_prefix("--live="))
		elif arg == "--audit":
			_audit = true
		elif arg == "--quick":
			_quick = true
		elif arg.begins_with("--part="):
			var halves: PackedStringArray = arg.trim_prefix("--part=").split("/")
			_part_k = int(halves[0])
			_part_n = int(halves[1]) if halves.size() > 1 else 1
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	_sample_progress()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	if _texts.is_empty():
		_texts.append(_text)
	if _part_n > 1:
		var mine: PackedStringArray = PackedStringArray()
		for i: int in _screens.size():
			if i % _part_n == _part_k - 1:
				mine.append(_screens[i])
		_screens = mine
	for percent: int in _texts:
		_text = percent
		for device: String in _devices:
			await _device(device)
	print("audit problems: %d" % _problems if _audit else "done")
	quit(1 if _problems > 0 else 0)


## The campaign record the shots show: two wins in group A, one goal done in a
## third park. It goes in a file of its own, never the player's.
func _sample_progress() -> void:
	CampaignProgress.path_override = "user://dev/shots_campaign.json"
	var record: CampaignProgress = CampaignProgress.new()
	record.record_win("clover_meadow_slice", 1, 9, 7, 2846000, 5)
	record.record_win("s02_brookside_commons", 2, 2, 14, 3120000, 5)
	record.record_milestones("s03_pinecone_hollow", 3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://dev"))
	record.save_file()


## A record that has opened groups B and C and part of D's rule.
func _late_progress() -> void:
	var record: CampaignProgress = CampaignProgress.load_file()
	record.record_win("s03_pinecone_hollow", 2, 7, 17, 3500000, 5)
	record.record_win("s04_harbor_lights_pier", 2, 10, 20, 4100000, 5)
	record.record_win("s06_saltmarsh_flats", 3, 3, 25, 4800000, 5)
	record.record_win("s07_copperbluff_quarry", 3, 8, 30, 5200000, 5)
	record.record_win("s08_twin_ponds_estate", 4, 1, 35, 6100000, 5)
	record.record_milestones("s11_redrock_canyon", 2)
	record.save_file()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _device(device: String) -> void:
	_device_now = device
	var spec: Dictionary = DEVICES[device]
	var px: Vector2i = spec["size"]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	var inset: Vector4 = spec["inset"]
	UiScale.has_inset_override = inset != Vector4.ZERO
	UiScale.inset_override = inset
	UiSettings.text_percent = _text
	UiSettings.mirror = _mirror
	UiSettings.apply_scale()
	_suffix = ""
	if _text != 100:
		_suffix += "_t%d" % _text
	if _mirror:
		_suffix += "_left"
	_sub = SubViewport.new()
	_sub.size = px
	_sub.own_world_3d = true
	_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub.transparent_bg = false
	root.add_child(_sub)
	await _frames(2)
	_shell = UiAppShell.new()
	_shell.make_audio = false
	_sub.add_child(_shell)
	await _frames(4)
	for name_text: String in _screens:
		await _screen(device, name_text)
	_shell.queue_free()
	_sub.queue_free()
	await _frames(2)


func _snap(device: String, name_text: String) -> void:
	await _frames(4 if _quick else 6)
	await _rest()
	if _largest_weather(true):
		# The tallest card first, then the widest one for the picture and the check below.
		await _rest()
		_check(device, name_text)
		_largest_weather(false)
		await _rest()
	if not _quick:
		var image: Image = _sub.get_texture().get_image()
		var path: String = "%s%s_%s%s.png" % [_out, device, name_text, _suffix]
		var problem: Error = image.save_png(ProjectSettings.globalize_path(path))
		print("%s %s" % [path, "ok" if problem == OK else "FAILED"])
	if _audit:
		_check(device, name_text)


## The message line moves or fades for a moment after a row opens or grows. The
## audit looks at where things stay, so half a second of the line's own time and
## a few frames pass first.
func _rest() -> void:
	await _frames(2)
	for i: int in 16:
		if _audit and _shell.park_screen != null and is_instance_valid(_shell.park_screen) and _shell.park_screen.hud != null:
			_shell.park_screen.hud.tick_toast(0.04)
		await _frames(1)


## The audit measures with the largest weather cards there are. The line for
## tomorrow shows only late in a day, so with the park's own weather a card
## could overlap on one run and not on the next. Tall: a long name today and a
## short one tomorrow (today's words take two lines at large text). Not tall:
## both long, the widest card. False when no weather card is on show.
func _largest_weather(tall: bool) -> bool:
	if not _audit or _shell == null or not is_instance_valid(_shell.park_screen) or _shell.park_screen.park == null:
		return false
	if not _shell.park_screen.park.weather.is_on():
		return false
	var longest: String = ""
	var shortest: String = "Partly cloudy"
	for kind: String in Weather.KIND_NAMES:
		longest = kind if kind.length() > longest.length() else longest
		shortest = kind if kind.length() < shortest.length() else shortest
	var today: String = "%s %s" % [longest, UiHud.degrees(28)]
	var next: String = "%s %s" % [shortest if tall else longest, UiHud.degrees(28)]
	_shell.park_screen.hud._show_weather({"icon": "sun", "text": today, "next": "Tomorrow: " + next})
	return true


func _park() -> UiParkScreen:
	if _shell.park_screen == null or not is_instance_valid(_shell.park_screen):
		_shell._begin_new("clover_meadow_slice")
		await _frames(4)
		if _live_months > 0:
			_run_live(_shell.park_screen.park)
			# The live run may reach the goal: the win moment is for its own picture only.
			_shell.park_screen._end_shown = true
		else:
			_furnish(_shell.park_screen.park)
		await _frames(4)
	return _shell.park_screen


## Puts a few things in the park and lets the clock run so there are guests.
func _furnish(park: Park) -> void:
	var commands: Array[Dictionary] = [
		RideArea.ride_place("carousel", 19, 27, 0),
		RideArea.stall_place("burger_stall", 22, 31, 0),
		RideArea.stall_place("soft_drink_stall", 26, 31, 0),
	]
	for command: Dictionary in commands:
		var outcome: CommandResult = park.execute(command)
		if not outcome.ok:
			print("furnish: %s failed: %s" % [str(command.get("type")), outcome.error])
	for i: int in 2400:
		park.tick()


## The autopilot builds and runs the slice park for some months.
func _run_live(park: Park) -> void:
	var bot: RefCounted = Autopilot.new()
	bot.run(park, _live_months * SimClock.TICKS_PER_MONTH)
	print("live: %d months, %d guests, %d rides, %d stalls, %d staff" % [_live_months, park.guests.ids.size(), park.rides.ids.size(), park.stalls.ids.size(), park.staff.ids.size()])


func _first_ride(park: Park) -> int:
	return park.rides.ids[0] if not park.rides.ids.is_empty() else 0


func _first_stall(park: Park) -> int:
	return park.stalls.ids[0] if not park.stalls.ids.is_empty() else 0


func _first_guest(park: Park) -> int:
	for id: int in park.guests.ids:
		if park.guests.guest(id).inside:
			return id
	return 0


func _clear_park_layers(screen: UiParkScreen) -> void:
	var stars: Node = screen.hud.find_child("Celebration", true, false)
	if stars != null:
		stars.queue_free()
	for layer: Control in screen.layers.duplicate():
		if is_instance_valid(layer):
			layer.queue_free()
	for panel: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(panel)
	if screen.tools.tool_name() != "":
		screen.tools.close_tool()
	await _frames(3)


func _screen(device: String, which: String) -> void:
	match which:
		"front":
			_shell.show_screen(UiAppShell.Screen.FRONT)
			await _snap(device, which)
		"start":
			_shell.show_screen(UiAppShell.Screen.START)
			await _snap(device, which)
		"start_saved":
			_shell.show_screen(UiAppShell.Screen.START)
			var saved: Array[Dictionary] = [{"slot": "clover_meadow_slice", "park_name": "Clover Meadow", "scenario": "clover_meadow_slice", "date_text": "Day 3 of June, Year 1", "guests": 118}]
			var mode: UiStartScreen = UiStartScreen.new(saved, _shell.scenario_names(), "2 of 20 parks won")
			UiKit.clear(_shell._stage)
			_shell.current = mode
			_shell._stage.add_child(mode)
			await _snap(device, which)
		"campaign", "campaign_b", "campaign_c", "campaign_d":
			_sample_progress()
			if which == "campaign_c" or which == "campaign_d":
				_late_progress()
			_shell.show_screen(UiAppShell.Screen.CAMPAIGN)
			await _frames(70)
			var page: UiCampaignPage = _shell.current as UiCampaignPage
			var group: int = {"campaign": 0, "campaign_b": 1, "campaign_c": 2, "campaign_d": 3}[which]
			if group > 0:
				page.scroller.scroll_vertical = maxi(0, roundi(page.grids[group].global_position.y - page.column.global_position.y - UiScale.dp(70.0)))
				await _frames(3)
			await _snap(device, which)
		"sheet", "sheet_won", "sheet_saved", "sheet_locked", "sheet_sandbox":
			_sample_progress()
			_shell.show_screen(UiAppShell.Screen.CAMPAIGN)
			var id: String = {"sheet": "s03_pinecone_hollow", "sheet_won": "s02_brookside_commons", "sheet_saved": "clover_meadow_slice", "sheet_locked": "s08_twin_ponds_estate", "sheet_sandbox": "sandbox_meadow"}[which]
			var entry: Dictionary = {}
			if which == "sheet_saved":
				entry = {"slot": "clover_meadow_slice", "scenario": id, "date_text": "Day 3 of June, Year 1", "guests": 118}
			var sheet: UiScenarioSheet = UiScenarioSheet.new(_shell._book(), _shell._library().scenario(id), entry)
			_shell._open_modal(sheet)
			await _frames(40)
			await _snap(device, which)
			_shell.show_screen(UiAppShell.Screen.FRONT)
		"info":
			_shell.show_screen(UiAppShell.Screen.INFO)
			await _snap(device, which)
		"about":
			_shell.show_screen(UiAppShell.Screen.ABOUT)
			await _snap(device, which)
		"settings":
			_shell.show_screen(UiAppShell.Screen.FRONT)
			_shell.open_settings()
			await _snap(device, which)
			_shell.show_screen(UiAppShell.Screen.FRONT)
		"picker", "picker_b", "picker_c", "picker_locked", "picker_water", "picker_transport", "elements", "extras", "slopes", "sizes", "builder_launch", "builder_karts", "builder_flume", "builder_shuttle":
			await _builder_shots(device, which)
		"result_good", "result_fail", "result_nogates", "result_wild", "result_calm", "result_flume":
			await _result_shots(device, which)
		"result_fix":
			await _fix_shots(device)
		"result_brake":
			await _brake_shots(device)
		"undo_fix":
			var undo_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_undo(undo_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"finish":
			var finish_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_finish(finish_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"final":
			var final_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_final(final_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"station_warns":
			# A station whose open end faces the map edge: the ghost warns, and once
			# it is built all the same the strip says what can be done.
			var warn_screen: UiParkScreen = await _sandbox()
			warn_screen.tools.start_track("looping_coaster")
			await _frames(4)
			var warn_track: TrackTool = warn_screen.tools.track
			warn_track._station_dir = 0
			warn_track._station_length = 6
			warn_track._station_center = Vector2i(20, 5) + World.DIRS[0] * 2
			warn_track.refresh()
			await _frames(14)
			await _snap(device, "station_warns")
			warn_track.build()
			await _frames(14)
			await _snap(device, "station_warns_built")
			# Asked to finish it, the builder says why no way back can come in.
			if warn_screen.track_panel != null and warn_screen.track_panel.controls.has(&"context"):
				warn_screen.track_panel.controls[&"context"].pressed.emit()
				await _frames(14)
				await _snap(device, "station_warns_asked")
			await _clear_park_layers(warn_screen)
			# The fixture of tests/tools/test_track_walled.gd: a station built by the
			# command at (20, 5) facing the map edge, opened from the park and asked
			# to close. Nothing took it there, so only Demolish is left to say.
			var own_screen: UiParkScreen = await _sandbox()
			var own_park: Park = own_screen.park
			own_park.world.set_owned_rect(Rect2i(0, 0, own_park.world.width, own_park.world.height), true)
			own_park.finance.add(own_park, "L01", 5000000)
			var own_made: CommandResult = own_park.execute(TrackArea.track_start("looping_coaster", 20, 5, 0, 0, 6))
			if own_made.ok:
				own_screen.tools.edit_track(int(own_made.data["id"]))
				own_screen.view.camera().focus_on(Vector3(20.0 * World.TILE, 0.0, 5.0 * World.TILE), true)
				await _frames(14)
				var own_track: TrackTool = own_screen.tools.track
				print("station_warns_own: can_close ", own_track.can_close(), ", context ", own_track.context_action(), ", no way back: ", own_track._no_way_back())
				if own_track.can_close():
					own_track.run_context()
					await _frames(30)
				else:
					# A station alone cannot be closed yet. A failed search leaves exactly
					# these words in the builder's line, so they are set the same way.
					own_track._finish_open = true
					own_track._finish_words = own_track._no_way_back()
					own_track.say(own_track._finish_words)
					own_track.refresh()
					await _frames(14)
				await _snap(device, "station_warns_own")
			else:
				print("station_warns_own: the station was not built: ", own_made.error)
			await _clear_park_layers(own_screen)
		"goal_lines":
			await GoalShots.goal_lines(device, self)
		"ride_raise":
			await GoalShots.ride_raise(device, self)
		"engineer_goal":
			await GoalShots.engineer_goal(device, self)
		"season_words":
			await GoalShots.season_words(device, self)
		"gate_graph":
			await GoalShots.gate_graph(device, self)
		"broken_hire":
			await GoalShots.broken_hire(device, self)
		"grey_hint":
			await GoalShots.grey_hint(device, self)
		"hire_lines":
			await GoalShots.hire_lines(device, self)
		"connect_slope":
			await GoalShots.connect_slope(device, self)
		"placed_more":
			# A stall taken from the Build sheet and placed: the ghost hides, Cancel is Done.
			var more_screen: UiParkScreen = await _sandbox()
			more_screen.tools.start_place("stall", NextStep._cheapest_stall(more_screen.park, "food"))
			await _frames(4)
			more_screen.tools.placer.confirm()
			await _frames(6)
			await _snap(device, "placed_more")
			await _clear_park_layers(_shell.park_screen)
		"styles":
			var styles_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_styles(styles_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"wild":
			var wild_shots: Array[Image] = []
			for beginner: int in [13, 15, 36]:
				await EngineerShots.prepare_beginner(device, self, beginner, wild_shots)
			EngineerShots.save_sheet(wild_shots, device, self, "wild_sheet", 3)
		"final_connect":
			var final_connect_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_final_connect(final_connect_screen, device, self)
			await _clear_park_layers(final_connect_screen)
		"undo_state":
			var state_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_undo_state(state_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"calm":
			var calm_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_calm(calm_screen, device, self)
			await _clear_park_layers(calm_screen)
		"lean":
			var lean_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_lean(lean_screen, device, self)
			await _clear_park_layers(_shell.park_screen)
		"engineer_after":
			var after_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_after(after_screen, device, self)
			await _clear_park_layers(after_screen)
		"engineer_real":
			var real_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_real(real_screen, device, self)
			await _clear_park_layers(real_screen)
		"engineer":
			var engineer_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare(engineer_screen, device, self)
			await _clear_park_layers(engineer_screen)
			var above_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_myself(above_screen, device, self, false)
			await _clear_park_layers(above_screen)
			var under_screen: UiParkScreen = await _sandbox()
			await EngineerShots.prepare_myself(under_screen, device, self, true)
			await _clear_park_layers(under_screen)
		"end_win_gates":
			var gates_screen: UiParkScreen = await _sandbox()
			gates_screen.park.scenario.def = gates_screen.defs.scenario(UiCampaignBook.TUTORIAL_ID)
			gates_screen._end_shown = true
			gates_screen.park.scenario.outcome = ScenarioState.Outcome.WON
			gates_screen.park.scenario.won_value = 2846000
			gates_screen._opened_group = ""
			gates_screen._show_end_card()
			await _frames(30)
			await _snap(device, which)
			await _clear_park_layers(gates_screen)
		"connect_card":
			var connect_screen: UiParkScreen = await _sandbox()
			var placed_ride: CommandResult = connect_screen.park.execute(RideArea.ride_place("carousel", 30, 30, 0))
			if placed_ride.ok:
				connect_screen._on_queue_offered(int(placed_ride.data.get("id", 0)))
			await _frames(6)
			await _snap(device, which)
			await _clear_park_layers(connect_screen)
		"ride_status":
			var status_screen: UiParkScreen = await _sandbox()
			var status_ride: CommandResult = status_screen.park.execute(RideArea.ride_place("carousel", 30, 30, 0))
			if status_ride.ok:
				status_screen.open_panel("ride", int(status_ride.data.get("id", 0)))
			await _frames(10)
			for found_status: Node in status_screen.find_children("*", "ScrollContainer", true, false):
				if (found_status as ScrollContainer).vertical_scroll_mode == ScrollContainer.SCROLL_MODE_AUTO:
					(found_status as ScrollContainer).scroll_vertical = 100000
			await _frames(4)
			await _snap(device, which)
			await _clear_park_layers(status_screen)
		"show_page", "show_page_nopad", "show_new_card", "show_editor", "show_editor_empty", "show_card", "show_nopad", "show_preview", "show_fill_ask", "vip_coming", "vip_visiting", "vip_result", "vip_news":
			var show_screen: UiParkScreen = await _sandbox()
			await ShowShots.prepare(show_screen, which, self)
			await _snap(device, which)
			await _clear_park_layers(show_screen)
		"tutorial_look", "tutorial_station", "tutorial_build":
			await _tutorial(device, which)
		"ready_goal", "ready_goal_list", "place_goal", "ready_goal_mine":
			# Pinecone Hollow asks for 3 coaster types at excitement 4.00. Two types
			# count already, so their ready made coasters are left out of the marks.
			var goal_screen: UiParkScreen = await _pinecone_two_counted()
			goal_screen._open_build()
			await _frames(2)
			var goal_sheet: UiBuildSheet = goal_screen.layers.back() as UiBuildSheet
			if which == "ready_goal_list":
				goal_sheet._pick_group(UiBuildSheet.READY)
			elif which == "ready_goal_mine":
				goal_sheet._pick_group(UiBuildSheet.DESIGNS)
			else:
				goal_sheet._pick_group("Coasters")
			goal_sheet.build_all()
			await _frames(40)
			if which == "place_goal":
				var rows: Array[Dictionary] = UiReadyCards.buildable(UiReadyCards.ready_rows(UiDesignWords.rows(goal_screen.park, goal_screen.defs)))
				if rows.is_empty() or not bool(rows[0]["goal"]):
					_problem("place_goal: no ready made coaster counts for the goal")
				else:
					goal_sheet._place_design(str(rows[0]["slot"]))
					await _frames(40)
					# The words of the strip are at most three lines on every shape.
					var strip_label: Label = goal_screen.tool_bar.strip_text
					if strip_label.get_line_count() > 3:
						_problem("%s: the placing strip says %d lines" % [device, strip_label.get_line_count()])
			await _snap(device, which)
			await _clear_park_layers(_shell.park_screen)
		"goal_coasters":
			await _goal_coasters()
			await _snap(device, which)
			await _clear_park_layers(_shell.park_screen)
		"design_page", "design_page_work", "design_copy", "design_delete", "design_rename":
			await DesignShots.page(_shell, which, self)
			await _snap(device, which)
		"look_ride", "look_ride_painted", "look_picker", "look_picker_all", "look_picker_set", "look_stall", "look_style", "look_tray", "look_tray_picker", "look_extras", "look_overhaul", "look_stall_menu", "look_records", "look_badge", "look_status", "look_night", "look_sign", "look_sign_box", "look_cars":
			var look_screen: UiParkScreen = await LookShots.park(_shell, which, self)
			await _snap(device, which)
			LookShots.cleanup(look_screen)
			await _clear_park_layers(look_screen)
		"design_field", "design_edit", "design_save", "design_save_kb", "design_list", "design_list_off", "design_ghost", "design_ghost_bad", "join_s08", "join_s10", "join_held", "ride_cable", "views_popover", "views_legend", "views_legend_land":
			var design_screen: UiParkScreen = await DesignShots.park(_shell, which, self)
			await _snap(device, which)
			UiDesignNameSheet.keyboard_override = -1
			await _clear_park_layers(design_screen)
		"sandbox_setup", "sandbox_off", "sandbox_saved", "start_saves", "saves_load", "saves_empty", "saves_save", "saves_full", "saves_replace", "saves_delete", "saves_delete_park", "saves_open", "saves_name", "saves_name_kb", "saves_failed":
			await SaveShots.prepare(_shell, which, self)
			await _snap(device, which)
			SaveShots.close_cards(_shell)
			SaveShots.cleanup()
		"editor_list", "editor_list_empty", "editor_copy", "editor_delete":
			await EditorShots.page(_shell, which, self)
			await _snap(device, which)
			EditorShots.cleanup()
		"editor_map", "editor_sale", "editor_park", "editor_content", "editor_content_open", "editor_rules", "editor_rules_more", "editor_name", "editor_name_bad", "editor_menu", "editor_test", "editor_ride_start":
			var editor_screen: UiParkScreen = await EditorShots.park(_shell, which, self)
			await _snap(device, which)
			await _clear_park_layers(editor_screen)
		_:
			await _park_screen(device, which)


## First Gates with its step card: the first step, the coaster step (the Ready to
## ride button) and the Build sheet over it. The earlier steps are marked skipped.
func _tutorial(device: String, which: String) -> void:
	if _shell.park_screen != null and is_instance_valid(_shell.park_screen):
		await _clear_park_layers(_shell.park_screen)
	_shell._free_park()
	await _frames(3)
	_shell._begin_new(UiCampaignBook.TUTORIAL_ID)
	await _frames(6)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	if which != "tutorial_look" and screen.tutorial != null:
		for id: String in ["look", "ride", "connect", "open", "rider", "thoughts", "stalls", "tidy", "staff", "path"]:
			screen.tutorial.tutorial.skipped[id] = true
		screen.tutorial.tutorial.update(screen.park)
		screen.tutorial._show_step()
		await _frames(4)
	if which == "tutorial_build":
		screen._open_build()
		await _frames(6)
	await _snap(device, which)
	await _clear_park_layers(screen)
	_shell._free_park()
	await _frames(3)


## The goal page of a park whose goal is coasters of different types, with four
## coasters on it: two that count, one of the same type, one too dull.
func _goal_coasters() -> void:
	if _shell.park_screen != null and is_instance_valid(_shell.park_screen):
		await _clear_park_layers(_shell.park_screen)
	_shell._free_park()
	await _frames(3)
	_shell._begin_new("s03_pinecone_hollow")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	var park: Park = screen.park
	park.finance.cash = 50000000
	var types: Array[String] = ["wild_mouse", "mine_train", "wild_mouse", "junior_coaster"]
	var excitement: Array[int] = [452, 417, 460, 380]
	var made: int = 0
	var last_error: String = ""
	for spot: Vector2i in _goal_spots():
		if made >= types.size():
			break
		var result: CommandResult = park.execute(TrackArea.track_start(types[made], spot.x, spot.y, park.world.tile_top(spot), 1, 6))
		if not result.ok:
			last_error = result.error
			continue
		var ride: Ride = park.rides.ride(int(result.data["id"]))
		ride.needs_test = false
		ride.goal_counted = true
		ride.excitement = excitement[made]
		made += 1
	if made < types.size():
		_problem("goal_coasters: only %d coasters could be placed: %s" % [made, last_error])
	screen.open_manage("goal")
	await _frames(30)
	# Scrolled so the coaster card fills the screen.
	for layer: Control in screen.layers:
		var page: UiManageScreen = layer as UiManageScreen
		if page != null:
			var rows: Node = page.find_child("CoasterSummary", true, false)
			if rows is Control:
				page.scroller.scroll_vertical = maxi(0, roundi((rows as Control).global_position.y - page.scroller.global_position.y + page.scroller.scroll_vertical - UiScale.dp(40.0)))
	await _frames(4)


## Spots in rows from the park's own land outwards, for stations that must fit.
## Pinecone Hollow with a wild mouse and a mine train that count for its goal.
func _pinecone_two_counted() -> UiParkScreen:
	if _shell.park_screen != null and is_instance_valid(_shell.park_screen):
		await _clear_park_layers(_shell.park_screen)
	_shell._free_park()
	await _frames(3)
	_shell._begin_new("s03_pinecone_hollow")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	var park: Park = screen.park
	park.finance.cash = 50000000
	var types: Array[String] = ["wild_mouse", "mine_train"]
	var excitement: Array[int] = [452, 417]
	var made: int = 0
	for spot: Vector2i in _goal_spots():
		if made >= types.size():
			break
		var result: CommandResult = park.execute(TrackArea.track_start(types[made], spot.x, spot.y, park.world.tile_top(spot), 1, 6))
		if not result.ok:
			continue
		var ride: Ride = park.rides.ride(int(result.data["id"]))
		ride.needs_test = false
		ride.goal_counted = true
		ride.excitement = excitement[made]
		made += 1
	if made < types.size():
		_problem("pinecone_two_counted: only %d coasters could be placed" % made)
	return screen


func _goal_spots() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y: int in range(10, 60, 6):
		for x: int in range(8, 70, 8):
			out.append(Vector2i(x, y))
	return out


## A bare field park with every coaster offered, for the pick a coaster list and
## the builder's pickers.
func _sandbox() -> UiParkScreen:
	if _shell.park_screen != null and is_instance_valid(_shell.park_screen):
		await _clear_park_layers(_shell.park_screen)
	_shell._free_park()
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	screen.set_speed(0)
	var w: World = screen.park.world
	var spot: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 14
	var site: Vector3 = Vector3(spot.x * World.TILE + 2.0, 0.0, spot.y * World.TILE + 2.0)
	site.y = w.ground_at(site.x, site.z)
	screen.view.camera().focus_on(site, true)
	await _frames(3)
	return screen


## The after-test card for a good ride, a failed one and one with no gates.
func _result_shots(device: String, which: String) -> void:
	var screen: UiParkScreen = await _sandbox()
	var ride: Ride = Ride.new()
	ride.id = 1
	ride.name = "Test coaster"
	if which == "result_wild":
		ride.def = screen.park.defs.ride("launched_coaster")
	if which == "result_calm":
		ride.def = screen.park.defs.ride("monorail")
	if which == "result_flume":
		ride.def = screen.park.defs.ride("log_flume")
	ride.track = TrackRide.new()
	ride.track.measurements = RideMeasurements.new()
	if which == "result_fail":
		ride.track.test_state = TrackRide.TestState.FAILED
		ride.test_fail = "The train rolled back on a hill. Use a lift or a lower hill."
		ride.track.hazard_segment = 4
	else:
		ride.track.test_state = TrackRide.TestState.PASSED
		ride.excitement = 712
		ride.intensity = 640
		ride.nausea = 310
		var m: RideMeasurements = ride.track.measurements
		m.inversions = 2
		m.biggest_drop = 31.0
		m.airtime = 3.4
		m.top_speed = 24.0
		ride.why = PackedStringArray(["Big drop (31 m)", "Lateral forces too high (1.9 g)"])
		if which == "result_wild":
			ride.excitement = 258
			ride.intensity = 863
			ride.nausea = 457
			ride.track.launch_speed = 22.0
			ride.why = PackedStringArray(["Fast launch (22 m/s)", "Forces too high (3.1 g)"])
		if which == "result_calm":
			ride.excitement = 310
			ride.intensity = 180
			ride.nausea = 40
			ride.why = PackedStringArray(["Scenery near the track"])
			m.length = 640.0
			m.lap_time = 96.0
		if which == "result_flume":
			ride.excitement = 420
			ride.intensity = 300
			ride.nausea = 120
			ride.why = PackedStringArray(["Fast boats (9 m/s)"])
		if which == "result_good" or which == "result_wild" or which == "result_calm" or which == "result_flume":
			ride.entrance = Vector2i(3, 3)
			ride.exit = Vector2i(4, 4)
	var card: UiTestCard = UiTestCard.new(screen.park, ride, false)
	screen.add_layer(card)
	await _frames(4)
	await _snap(device, which)
	card.close()
	await _frames(2)


## A real coaster that fails its test, with the one tap repair: the test card
## and the ride panel both show the main button with its price.
func _fix_shots(device: String) -> void:
	var screen: UiParkScreen = await _sandbox()
	var park: Park = screen.park
	var ids: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
		"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
		"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
		"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
		"curve_large_r", "straight", "curve_small_l"]
	var ride: Ride = TrackFx.layout(park, 30, 30, 0, ids, false)
	if ride == null:
		print("PROBLEM %s result_fix: the coaster did not build" % device)
		return
	TrackFx.run_test(park, ride.id)
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	screen.add_layer(card)
	await _frames(4)
	await _snap(device, "result_fix")
	card.close()
	await _frames(2)
	screen.open_panel("ride", ride.id)
	await _frames(4)
	await _snap(device, "result_fix_panel")


## A test that failed because the train left a block brake too slowly: the card
## names the brake, and Show piece goes to it.
func _brake_shots(device: String) -> void:
	var screen: UiParkScreen = await _sandbox()
	# The ride is built on the test fixtures' flat park. The card only reads it.
	var park: Park = TrackFx.park(96)
	var carry: Variant = CarryTest.new()
	var ride: Ride = carry._hill_ride(park, "block", 0)
	if ride == null:
		print("PROBLEM %s result_brake: the coaster did not build" % device)
		return
	var card: UiTestCard = UiTestCard.new(park, ride, false)
	screen.add_layer(card)
	await _frames(4)
	await _snap(device, "result_brake")
	card.close()
	await _frames(2)


## Every line the next step line can say, with the longest ride name, one
## after the other. The audit looks at each: text in a column too narrow,
## cut off, or the line over a button.
func _next_lines(device: String, screen: UiParkScreen) -> void:
	var longest: String = "Ride"
	for def: Variant in screen.park.defs.rides.values():
		if (def as RideDef).name.length() > longest.length():
			longest = (def as RideDef).name
	var name_text: String = "%s 12" % longest
	# Every text and button the game can show, from the same place the game takes them.
	var lines: Array = NextStep.sample_lines(name_text)
	screen.set_process(false)
	var index: int = 0
	for entry: Array in lines:
		index += 1
		var step: Dictionary = {"id": "x", "text": entry[0], "button": entry[1], "action": "open", "target": 0, "def": "", "stage": 1}
		for k: int in 6:
			# The message line has the room first, so keep it away.
			screen.hud.toast_panel.visible = false
			screen.hud.show_next(step)
			await _frames(1)
		if not screen.hud.next_line.visible:
			_problem("%s: next line %d is not shown: %s" % [device, index, str(entry[0]).left(50)])
		await _snap(device, "nextline_%d" % index)
	screen.set_process(true)


func _builder_shots(device: String, which: String) -> void:
	var screen: UiParkScreen = await _sandbox()
	var park: Park = screen.park
	# The scenario definition is shared, so research from an earlier shot must go.
	park.scenario.def.research = PackedStringArray()
	if which.begins_with("picker"):
		if which == "picker_locked":
			var def: ScenarioDef = park.scenario.def
			def.research = PackedStringArray(["corkscrew_coaster", "inverted_coaster", "hyper_coaster", "launched_coaster"])
			park.research.start(park)
		screen._open_build()
		await _frames(2)
		var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
		sheet._pick_group({"picker_water": "Water", "picker_transport": "Transport"}.get(which, "Coasters"))
		await _frames(45)
		if which != "picker" and which != "picker_water" and which != "picker_transport":
			var scroller: ScrollContainer = sheet._scroller
			scroller.scroll_vertical = roundi(float(scroller.get_v_scroll_bar().max_value) * (1.0 if which == "picker_c" else 0.5))
			await _frames(4)
		await _snap(device, which)
		park.scenario.def.research = PackedStringArray()
		sheet.queue_free()
		await _frames(2)
		return
	var type_id: String = "launched_coaster" if which == "builder_launch" else "corkscrew_coaster"
	if which == "builder_karts":
		type_id = "go_karts"
	elif which == "builder_flume":
		type_id = "log_flume"
	elif which == "builder_shuttle":
		type_id = "twin_spike"
	if which == "slopes":
		type_id = "launched_coaster"
	screen.tools.start_track(type_id)
	await _frames(3)
	var panel: UiTrackPanel = screen.track_panel
	await _press(panel, &"build")
	await _frames(3)
	match which:
		"elements":
			panel.toggle_elements()
		"extras", "builder_launch", "builder_karts":
			panel.toggle_extras()
		"builder_flume":
			await _press(panel, &"s-2")
		"builder_shuttle":
			# A few straights: the button reads Finish the track, the strip says what is missing.
			for i: int in 3:
				await _press(panel, &"build")
		"slopes":
			await _press(panel, &"s2")
			panel.show_slope_list(1)
		"sizes":
			await _press(panel, &"t1")
			panel.show_sizes(1)
	await _frames(4)
	await _snap(device, which)
	panel.close_tray()
	screen.tools.close_tool()
	await _frames(3)


func _park_screen(device: String, which: String) -> void:
	var screen: UiParkScreen = await _park()
	await _clear_park_layers(screen)
	var park: Park = screen.park
	match which:
		"park":
			pass
		"cele_open", "cele_queue", "cele_test", "cele_open_night", "cele_queue_night", "cele_test_night":
			if which.ends_with("_night"):
				park.clock.tick = 8 * DayNight.CYCLE_TICKS + 8400
				for i: int in 60:
					park.tick()
				await _frames(30)
			var line: String = "Carousel is open! Guests can ride it now."
			if which.begins_with("cele_queue"):
				line = "Carousel is connected. Guests will queue for it."
			elif which.begins_with("cele_test"):
				line = "Whirligig passed its test. It is ready to open."
			screen.hud.toast_panel.visible = false
			# A picture of each, so none waits behind an earlier one.
			screen.hud._celebrating = false
			screen.hud._celebrate_waiting.clear()
			screen.hud.celebrate(line)
			# A slow machine must not run the message out before the picture.
			screen.hud._toast_left_s = 60.0
			await _frames(3)
			# Stop the stars at their best moment, all out and still rising.
			var burst: UiSparkle = screen.hud.find_child("Celebration", true, false) as UiSparkle
			if burst == null:
				_problem("%s: no stars at the message" % device)
			else:
				burst.set_process(false)
				burst.time_s = 1.45
		"park_night":
			# Late evening: the lights are on and the guests walk by them.
			park.clock.tick = 8 * DayNight.CYCLE_TICKS + 8400
			for i: int in 60:
				park.tick()
			await _frames(30)
		"weather":
			_systems_on(park)
			for i: int in 10:
				park.tick()
			await _frames(10)
		"loans":
			_systems_on(park)
			screen.open_manage("finance")
		"research":
			_systems_on(park)
			screen.open_manage("research")
		"marketing":
			_systems_on(park)
			park.marketing.start(park, "park_ads", 2, 0, "")
			screen.open_manage("marketing")
		"rating":
			_systems_on(park)
			park.rating.awards.append({"id": "sparkling_paths", "year": 1})
			park.rating.awards.append({"id": "litter_warning", "year": 1})
			screen.open_manage("rating")
		"locked":
			_systems_on(park)
			screen._open_build()
			await _frames(2)
			var locked_sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
			locked_sheet._pick_group("Thrill")
			await _frames(40)
		"build":
			screen._open_build()
			await _frames(30)
		"build_gentle", "build_food", "build_coasters":
			screen._open_build()
			await _frames(2)
			var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
			sheet._pick_group("Gentle" if which == "build_gentle" else ("Coasters" if which == "build_coasters" else "Food and drink"))
			# Let the pictures render, a few per frame.
			await _frames(40)
		"build_many":
			# A long menu: the real entries and 70 made up copies of thrill rides.
			var many: Array[Dictionary] = UiCatalog.build_entries(screen.park, screen.defs)
			var extra: Array[Dictionary] = []
			for i: int in 70:
				var copy: Dictionary = many[i % many.size()].duplicate()
				if str(copy["kind"]) != "ride" or bool(copy["tracked"]):
					continue
				copy["id"] = "extra_%d" % i
				copy["name"] = "%s %d" % [copy["name"], i]
				copy["group"] = "Thrill"
				copy["heat"] = UiCatalog.HEATS[i % 3]
				copy["cost"] = 1000 + (i * 137) % 9000
				extra.append(copy)
			many.append_array(extra)
			UiBuildSheet.prefer_group("Build", "Thrill")
			var long_sheet: UiBuildSheet = UiBuildSheet.new("Build", many, UiCatalog.BUILD_GROUPS)
			screen._wire_sheet(long_sheet)
			await _frames(40)
		"scenery":
			screen._open_scenery()
			await _frames(40)
		"scenery_walls", "scenery_lately", "scenery_on_walls", "scenery_roofs", "scenery_items":
			if which == "scenery_lately":
				for lately: String in ["tree_birch", "bush_round", "flower_bed"]:
					UiCatalog.note_recent(lately)
				UiBuildSheet._last.clear()
			screen._open_scenery()
			await _frames(5)
			var sheet: UiBuildSheet = screen.layers.back() as UiBuildSheet
			if which == "scenery_walls" and sheet != null:
				sheet._pick_theme("fairground")
				sheet._pick_group("Walls and fences")
			if which == "scenery_items" and sheet != null:
				sheet._pick_group("Path items")
			if which == "scenery_on_walls" and sheet != null:
				sheet._pick_theme("fairground")
				sheet._pick_group(UiCatalog.ON_WALLS)
			if which == "scenery_roofs" and sheet != null:
				sheet._pick_theme("fairground")
				sheet._pick_group("Roofs")
			await _frames(150 if which in ["scenery_on_walls", "scenery_items"] else 40)
		"set_row", "set_row_inside":
			var ids: Array = park.defs.scenery.keys()
			ids.sort()
			for sid: Variant in ids:
				var def: SceneryDef = park.defs.scenery_item(str(sid))
				if def.theme == "fairground" and WorldArea.is_edge_def(def) and not def.cap and def.role != "gate":
					screen.tools.start_place("scenery", def.id)
					if not screen.tools.set_pieces().is_empty():
						break
			if which == "set_row_inside":
				screen.tools.set_see_inside(true)
			await _frames(40)
		"panel_open", "panel_aside":
			screen.open_panel("ride", _first_ride(park))
			await _frames(10)
			if which == "panel_aside":
				screen.tools.start_path(true, "")
			await _frames(30)
		"hud_night":
			park.day_night.enabled = true
			park.rating.live = true
			park.clock.tick = 8 * DayNight.CYCLE_TICKS + 8400
			for i: int in 5:
				park.tick()
			await _frames(30)
		"follow":
			var who: int = _first_guest(park)
			screen.open_panel("guest", who)
			await _frames(10)
			for found: Node in screen.find_children("*", "UiGuestPanel", true, false):
				(found as UiInfoPanel).toggle_follow()
			await _frames(20)
		"paths":
			screen._open_paths()
		"tool":
			screen.tools.start_place("ride", "carousel")
		"path_tool":
			screen.tools.start_path(false, "")
			screen.tools.set_path_style("brick")
			await _frames(10)
		"paint_tool", "paint_on":
			screen.tools.start_place("scenery", "bush_round")
			if which == "paint_on":
				screen.tools.set_painting(true)
			await _frames(10)
		"ride":
			screen.open_panel("ride", _first_ride(park))
		"ride_gate", "ride_both":
			# Where guests pay at the gate: the ride page says so in place of the price.
			park.finance.admission = "entrance" if which == "ride_gate" else "both"
			park.finance.entrance_fee = 900
			screen.open_panel("ride", _first_ride(park))
			await _frames(10)
			var gate_panel: UiRidePanel = null
			for found_panel: Node in screen.panels:
				gate_panel = found_panel as UiRidePanel
			if gate_panel != null:
				var shown_box: Control = gate_panel._gate_box if which == "ride_gate" else gate_panel._price_box
				for found_page: Node in gate_panel.find_children("*", "ScrollContainer", true, false):
					if (found_page as ScrollContainer).is_ancestor_of(shown_box):
						(found_page as ScrollContainer).scroll_vertical = maxi(0, roundi(shown_box.global_position.y - (found_page as ScrollContainer).global_position.y + (found_page as ScrollContainer).scroll_vertical - UiScale.dp(20.0)))
			await _frames(4)
		"park_card_gate":
			park.finance.admission = "entrance"
			park.finance.entrance_fee = 900
			screen._open_park()
		"stall":
			screen.open_panel("stall", _first_stall(park))
		"guest":
			screen.open_panel("guest", _first_guest(park))
		"staff":
			if park.staff.ids.is_empty():
				park.execute(StaffArea.staff_hire("handyman"))
				park.execute(StaffArea.staff_hire("mechanic"))
				for i: int in 200:
					park.tick()
			screen.open_panel("staff", park.staff.ids[0] if not park.staff.ids.is_empty() else 0)
		"finance":
			screen.open_manage("finance")
		"finance_short":
			# Cash below zero in a park with loans: the page opens on the loan.
			park.finance.enabled = true
			park.finance.max_loan = 5_000_000
			park.finance.loan_rate = 600
			park.finance.cash = -20_300
			screen.open_manage("finance")
			await _frames(30)
		"finance_chart", "finance_chart_many":
			park.finance.enabled = true
			park.finance.cash = -20_300
			screen.open_manage("finance")
			await _frames(20)
			for panel3: Node in screen.layers:
				var bars_list: Array[Node] = panel3.find_children("*", "UiTrendBars", true, false)
				for node: Node in bars_list:
					var chart: UiTrendBars = node as UiTrendBars
					if which == "finance_chart_many":
						var months: PackedStringArray = PackedStringArray(["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"])
						chart.set_data(PackedInt64Array([120000, 90000, -40000, 250000, 310000, -150000, -300000, 80000, 140000, 60000, -90000, -661124]), months)
					var up: Node = chart.get_parent()
					while up != null and not (up is ScrollContainer):
						up = up.get_parent()
					if up != null:
						(up as ScrollContainer).ensure_control_visible(chart)
			await _frames(8)
		"ride_operation", "ride_operation_flat", "ride_music":
			screen = await _sandbox()
			park = screen.park
			var run_ride: int = 0
			if which == "ride_operation":
				var coaster: Ride = TrackFx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
				run_ride = coaster.id if coaster != null else 0
			else:
				var made_flat: CommandResult = park.execute(RideArea.ride_place("carousel", 30, 30, 0))
				run_ride = int(made_flat.data.get("id", 0)) if made_flat.ok else 0
				park.execute(RideArea.ride_set(run_ride, "music", 1))
			if run_ride == 0:
				print("PROBLEM %s %s: no ride" % [device, which])
			else:
				screen.open_panel("ride", run_ride)
				await _frames(4)
				for panel4: UiInfoPanel in screen.panels:
					if panel4 is UiRidePanel:
						panel4.select_tab(2)
				await _frames(6)
				if which == "ride_music":
					for panel5: UiInfoPanel in screen.panels:
						var target: Control = panel5.find_child("MusicRow", true, false) as Control
						var holder2: Node = target.get_parent() if target != null else null
						while holder2 != null and not (holder2 is ScrollContainer):
							holder2 = holder2.get_parent()
						if holder2 != null:
							(holder2 as ScrollContainer).ensure_control_visible(target)
							(holder2 as ScrollContainer).scroll_vertical += int(UiScale.dp(120.0))
					await _frames(4)
		"ride_trains":
			# A closed coaster with no block brake: one train, Plus is grey with its reason.
			screen = await _sandbox()
			park = screen.park
			var loop: Ride = TrackFx.layout(park, 30, 30, 0, ["straight", "straight", "straight"], true)
			if loop == null:
				print("PROBLEM %s ride_trains: the coaster did not build" % device)
			else:
				screen.open_panel("ride", loop.id)
				await _frames(4)
				for panel: UiInfoPanel in screen.panels:
					if panel is UiRidePanel:
						panel.select_tab(2)
				await _frames(6)
				for panel2: UiInfoPanel in screen.panels:
					var note: Control = panel2.find_child("TrainsNote", true, false) as Control
					var up: Node = note.get_parent() if note != null else null
					while up != null and not (up is ScrollContainer):
						up = up.get_parent()
					if up != null:
						(up as ScrollContainer).ensure_control_visible(note)
				await _frames(4)
		"guests":
			screen.open_manage("guests")
		"staffpage":
			screen.open_manage("staff")
		"rides":
			screen.open_manage("rides")
		"goal":
			screen.open_manage("goal")
		"pause":
			screen.open_pause_menu()
		"track":
			screen.tools.start_track("looping_coaster")
		"coaster":
			await _drive_coaster(screen)
			screen = _shell.park_screen
		"nextstep":
			# The line has waited long enough to show (UX 7.7).
			# A message line that is up has the room first, so clear it.
			screen.hud.toast_panel.visible = false
			screen.next_watch = NextStepWatch.new()
			screen.next_watch.update(park, -100000, false)
			await _frames(6)
			if screen.hud.next_line == null or not screen.hud.next_line.visible:
				_problem("%s: the next step line did not show (step %s, busy %s, tool %s, layers %d, tutorial %s, enabled %s, volatile %s, first %s, current %s, line %s)" % [device, str(screen._next_step), str(screen._next_busy()), screen.tools.tool_name(), screen.layers.size(), str(screen.tutorial != null), str(screen.next_watch.enabled), str(screen.volatile), str(NextStep.first(park)), str(screen.next_watch.current()), str(screen.hud.next_line)])
		"land_paint":
			screen.tools.start_land()
			await _frames(2)
			screen.tools.lander.set_mode(LandTool.Mode.PAINT)
			screen.tools.lander.set_surface(2)
			await _frames(4)
		"land_raise", "land_level", "land_smooth", "land_water", "land_buy":
			screen.tools.start_land()
			await _frames(2)
			var land_modes: Dictionary = {"land_raise": LandTool.Mode.RAISE, "land_level": LandTool.Mode.LEVEL, "land_smooth": LandTool.Mode.SMOOTH, "land_water": LandTool.Mode.WATER, "land_buy": LandTool.Mode.BUY}
			screen.tools.lander.set_mode(land_modes[which] as LandTool.Mode)
			await _frames(4)
		"nextlines":
			await _next_lines(device, screen)
		"news":
			screen.add_news("Carousel passed its test.", false)
			screen.add_news("Done: Open 2 rides.", false)
			screen._open_news()
		"news_cash":
			screen.park.finance.enabled = true
			screen.park.finance.max_loan = 1000000
			screen.park.finance.cash = 100
			screen.add_news(UiCashWatch.words(screen.park), true)
		"cash_chip", "cash_card", "cash_last", "finance_cash":
			# Below zero after one month end (the last month in cash_last),
			# with the bank at its limit but $3,000 and wages over half the income.
			var f: Finance = park.finance
			f.enabled = true
			f.max_loan = 1000000
			f.loan = 700000
			f.add(park, "L28", -93000)
			f.add(park, "L25", -52000, _first_ride(park))
			f.add(park, "L11", 60000)
			f.cash = -25000
			f.negative_month_ends = 2 if which == "cash_last" else 1
			screen._refresh()
			if which == "cash_card" or which == "cash_last":
				screen.open_cash_card()
			elif which == "finance_cash":
				screen.open_manage("finance")
			# The cash on the HUD counts down to its new number first.
			await _frames(90)
		"end", "end_loss":
			screen._end_shown = true
			screen.park.scenario.outcome = ScenarioState.Outcome.LOST
			screen.park.scenario.lost_reason = "deadline"
			screen._show_end_card()
		"graphs_empty", "graphs", "graphs_guests", "staffpage_guard", "staff_duties", "staff_zone", "staff_train", "staff_away", "zone_tool", "broken":
			StaffShots.prepare(screen, which)
		"win_moment":
			# The real flow: the park celebrates, a tap or the time ends it, the card comes.
			screen.park.scenario.outcome = ScenarioState.Outcome.WON
			screen.park.scenario.won_value = 2846000
			screen.park.scenario.end_tick = 3 * SimClock.TICKS_PER_MONTH + 2 * SimClock.TICKS_PER_DAY
			# The live run may have shown the card already: clear it so the real flow shows.
			for old: Control in screen.layers.duplicate():
				if is_instance_valid(old):
					old.queue_free()
			await _frames(3)
			screen._end_shown = false
			screen._opened_group = ""
			screen._slow_checks()
			await create_timer(1.3).timeout
			await _snap(device, "win_moment_park")
			var waited: float = 0.0
			while screen.layers.is_empty() and waited < 12.0:
				await create_timer(0.25).timeout
				waited += 0.25
			await _frames(30)
		"reasons":
			var ride_id: int = _first_ride(park)
			# The live run may have won the park: leave the win moment out of this picture.
			for moment: Node in screen.find_children("WinMoment", "Control", true, false):
				moment.queue_free()
			var t0: int = Time.get_ticks_usec()
			var asked: Dictionary = park.guests.why_not(park, ride_id)
			print("WHYNOT guests=%d took %d us" % [int(asked["total"]), Time.get_ticks_usec() - t0])
			screen.open_panel("ride", ride_id)
			await _frames(10)
			for found: Node in screen.find_children("*", "UiRidePanel", true, false):
				(found as UiInfoPanel).select_tab(1)
			await _frames(20)
		"end_win":
			screen._end_shown = true
			screen.park.scenario.outcome = ScenarioState.Outcome.WON
			screen.park.scenario.won_value = 2846000
			screen._opened_group = ""
			screen._show_end_card()
	await _snap(device, which)
	await _clear_park_layers(screen)
	screen.set_speed(1)


## Turns on every system a full scenario has, so those screens can be shown.
func _systems_on(park: Park) -> void:
	var def: ScenarioDef = park.scenario.def
	park.weather.start(park, "temperate")
	park.finance.max_loan = 5000000
	park.finance.loan_rate = 600
	park.rating.live = true
	var locked: PackedStringArray = PackedStringArray()
	for id: Variant in park.defs.rides.keys():
		if not def.available.has(str(id)) and locked.size() < 5:
			locked.append(str(id))
	def.research = locked
	park.research.start(park)


# The audit ----------------------------------------------------------------------

## The part of a button a finger can reach: its rectangle cut by every scroll
## list above it.
## The rectangle a control has when it rests: a chip that pops a little when its
## number changes (a scale tween) is measured at its layout size, not mid-pulse.
func _at_rest(control: Control) -> Rect2:
	var parent: Control = control.get_parent() as Control
	if parent == null or control.scale.is_equal_approx(Vector2.ONE):
		return control.get_global_rect()
	return parent.get_global_transform() * Rect2(control.position, control.size)


func _reach(button: Control) -> Rect2:
	var rect: Rect2 = _at_rest(button)
	var up: Node = button.get_parent()
	while up != null:
		if up is ScrollContainer:
			rect = rect.intersection((up as Control).get_global_rect())
		up = up.get_parent()
	return rect


func _top_layer() -> Node:
	if _shell.screen_id != UiAppShell.Screen.PARK:
		if _shell.modal != null and is_instance_valid(_shell.modal):
			return _shell.modal
		return _shell.current
	var screen: UiParkScreen = _shell.park_screen
	if screen == null or not is_instance_valid(screen):
		return _shell
	if _shell.modal != null and is_instance_valid(_shell.modal):
		return _shell.modal
	for i: int in range(screen.layers.size() - 1, -1, -1):
		if is_instance_valid(screen.layers[i]):
			return screen.layers[i]
	return screen


## A color picker open in a panel: Cancel and Done sit pinned inside the panel,
## and at least two rows of colors show whole without scrolling (one row at
## double text on a phone or the cover screen, where the panel is short).
func _check_picker(device: String, name_text: String, top: Node) -> void:
	for found: Node in top.find_children("*", "UiPaintPicker", true, false):
		var picker: UiPaintPicker = found as UiPaintPicker
		if not picker.is_visible_in_tree():
			continue
		var panel: UiInfoPanel = null
		var up: Node = picker
		while up != null and panel == null:
			panel = up as UiInfoPanel
			up = up.get_parent()
		if panel == null:
			continue
		if not panel.footer_pinned():
			_problem("%s %s: the picker buttons are not pinned under the page" % [device, name_text])
			continue
		var frame: Rect2 = panel.get_global_rect().grow(0.5)
		var foot: Rect2 = picker.footer.get_global_rect()
		if not frame.encloses(foot) or foot.size.y < UiScale.dp(48.0) - 1.0:
			_problem("%s %s: Cancel and Done are not inside the panel and 48 dp tall %s in %s" % [device, name_text, str(foot), str(frame)])
		var scroller: ScrollContainer = panel._page_box.get_parent() as ScrollContainer
		var view: Rect2 = scroller.get_global_rect().grow(1.0)
		var rows: Dictionary[int, bool] = {}
		for swatch: UiColorSwatch in picker.swatches:
			var rect: Rect2 = swatch.get_global_rect()
			if view.encloses(rect):
				rows[roundi(rect.position.y)] = true
		var wanted: int = 2 if (UiScale.text_scale <= 1.0 or device == "fold") else 1
		if rows.size() < wanted:
			_problem("%s %s: %d rows of colors show whole, wanted %d" % [device, name_text, rows.size(), wanted])


func _check(device: String, name_text: String) -> void:
	var top: Node = _top_layer()
	var safe: Rect2 = UiScale.safe_rect(_sub)
	var rects: Array[Rect2] = []
	var names: PackedStringArray = PackedStringArray()
	var dock_rect: Rect2 = Rect2()
	if top is UiParkScreen:
		var screen: UiParkScreen = top
		if screen.dock != null and screen.dock.visible and not screen.panels.is_empty():
			dock_rect = screen.dock.get_global_rect()
	if top is UiModal:
		var card_rect: Rect2 = (top as UiModal).card.get_global_rect()
		if not safe.encloses(card_rect.grow(-0.5)):
			_problem("%s %s: the dialog card runs off the safe area %s" % [device, name_text, str(card_rect)])
	for button: UiButton in _buttons_under(top):
		var rect: Rect2 = _reach(button)
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			continue
		var in_dock: bool = false
		var up: Node = button
		while up != null:
			if up is UiInfoPanel:
				in_dock = true
			up = up.get_parent()
		# A button under a docked panel cannot be touched, so it is not checked.
		if not in_dock and dock_rect.size.x > 0.0 and dock_rect.intersects(rect):
			continue
		var label: String = button.label if not button.label.is_empty() else str(button.icon)
		if not safe.encloses(rect.grow(-0.5)):
			_problem("%s %s: '%s' is outside the safe area %s" % [device, name_text, label, str(rect)])
		for i: int in rects.size():
			var overlap: Rect2 = rect.intersection(rects[i])
			if overlap.size.x > 2.0 and overlap.size.y > 2.0:
				_problem("%s %s: '%s' %s overlaps '%s' %s" % [device, name_text, label, str(rect), names[i], str(rects[i])])
		rects.append(rect)
		names.append(label)
		_check_tap(device, name_text, button, rect, label)
		_check_hinge(device, name_text, button, rect, label)
	_check_text(device, name_text, top)
	_check_cards_over_buttons(device, name_text, top)
	_check_scrolls(device, name_text, top)
	_check_picker(device, name_text, top)
	if top is UiParkScreen:
		_check_hud(device, name_text, top as UiParkScreen, dock_rect)


## A card, strip or chip of the park screen that lies over any part of a button
## (not the card the button stands in) is a problem too: the strip is no button, and
## a tap there would still reach the strip's neighbour. The info panels in the dock
## are left out, as the buttons under them are.
func _check_cards_over_buttons(device: String, name_text: String, top: Node) -> void:
	var screen: UiParkScreen = top as UiParkScreen
	if screen == null:
		return
	var cards: Array[Control] = []
	_gather_cards(screen, screen.dock, cards)
	var dock_rect: Rect2 = screen.dock.get_global_rect() if screen.dock != null and screen.dock.visible and not screen.panels.is_empty() else Rect2()
	for button: UiButton in _buttons_under(top):
		var rect: Rect2 = _reach(button)
		if rect.size.x <= 1.0 or rect.size.y <= 1.0:
			continue
		# A button with no words and no icon has nothing a card could hide (the
		# empty cell the station length readout sits on).
		if button.label.is_empty() and button.icon == &"":
			continue
		if dock_rect.size.x > 0.0 and dock_rect.intersects(rect):
			continue
		for card: Control in cards:
			if card.is_ancestor_of(button) or button.is_ancestor_of(card):
				continue
			var cut: Rect2 = rect.intersection(card.get_global_rect())
			if cut.size.x > 2.0 and cut.size.y > 2.0:
				var label: String = button.label if not button.label.is_empty() else str(button.icon)
				_problem("%s %s: a card over '%s': %s %s" % [device, name_text, label, _hud_name(card), str(cut)])
				break


func _gather_cards(node: Node, skip: Node, out: Array[Control]) -> void:
	var item: CanvasItem = node as CanvasItem
	if node == skip or (item != null and not item.visible):
		return
	# A message line that waits (it is clear, alpha 0) covers nothing.
	if node is PanelContainer and not (node is UiInfoPanel) and (node as Control).modulate.a > 0.05:
		var control: Control = node
		if control.size.x > 1.0 and control.size.y > 1.0 and not (control.get_parent() is ScrollContainer):
			out.append(control)
	for child: Node in node.get_children():
		_gather_cards(child, skip, out)


## No button of any screen lies in the hinge band of the open Fold (the crease).
func _check_hinge(device: String, name_text: String, button: UiButton, rect: Rect2, label: String) -> void:
	# Any button on any screen: the tutorial, a full height sheet, a strip. A row
	# of a scrolling list moves when the list does, so it is not counted.
	var up: Node = button.get_parent()
	while up != null:
		if up is ScrollContainer:
			return
		up = up.get_parent()
	var screen_dp: Vector2 = UiScale.size_dp(_sub)
	if not UiScale.has_hinge_band(screen_dp):
		return
	var band: Vector2 = UiScale.hinge_band(screen_dp.y)
	var inside: Rect2 = Rect2(0.0, UiScale.dp(band.x), 100000.0, UiScale.dp(band.y - band.x))
	var cut: Rect2 = rect.intersection(inside)
	if cut.size.y > 2.0 and cut.size.x > 2.0:
		_problem("%s %s: '%s' lies in the hinge band %s" % [device, name_text, label, str(rect)])


## A button is a touch target: at least 48 dp each way (a button cut by a scroll
## list is judged by the part a finger reaches), and nothing drawn above it that
## takes touches covers the middle of it, so a tap on it lands on it.
func _check_tap(device: String, name_text: String, button: UiButton, rect: Rect2, label: String) -> void:
	var minimum: float = UiScale.dp(UiScale.MIN_TOUCH_DP) - 1.0
	var whole: Vector2 = button.get_global_rect().size
	if (whole.x < minimum or whole.y < minimum) and UiScale.is_touch():
		_problem("%s %s: '%s' is %.0f by %.0f dp, under 48 dp" % [device, name_text, label, whole.x / UiScale.k, whole.y / UiScale.k])
	var centre: Vector2 = rect.get_center()
	var cover: Control = _covering(_shell, button, centre, [false])
	if cover != null:
		_problem("%s %s: '%s' has its middle covered by %s %s" % [device, name_text, label, cover.get_class(), str(cover.get_path()).right(70)])


## The last Control after the button in drawing order (not inside it) that
## is visible, takes the mouse and holds the point. seen[0] turns true once the
## walk has passed the button.
func _covering(node: Node, button: UiButton, point: Vector2, seen: Array) -> Control:
	var found: Control = null
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return null
	if node == button:
		seen[0] = true
		return null
	var control: Control = node as Control
	if seen[0] and control != null and control.mouse_filter == Control.MOUSE_FILTER_STOP and not button.is_ancestor_of(control) and _reach(control).has_point(point):
		found = control
	for child: Node in node.get_children():
		var deeper: Control = _covering(child, button, point, seen)
		if deeper != null:
			found = deeper
	return found


## Every visible Label and button under node whose text does not fit: cut with
## "...", clipped, or running past the room it has. Player typed names are
## the one thing allowed to be long, and the shots use short ones.
func _check_text(device: String, name_text: String, top: Node) -> void:
	var seen: Dictionary[String, bool] = {}
	var nodes: Array[Control] = []
	_gather_text(top, nodes)
	for node: Control in nodes:
		var what: String = ""
		var shown: String = ""
		if node is UiButton:
			var button: UiButton = node
			if not button.cut_text.is_empty():
				what = "button"
				shown = button.cut_text
		elif node is Label:
			var label: Label = node
			shown = label.text
			if _label_cut(label):
				what = "label"
			elif _label_narrow(label):
				what = "label in a column too narrow for two words"
		if what.is_empty():
			continue
		var line: String = "%s %s: %s text does not fit: '%s'" % [device, name_text, what, shown.left(60)]
		if seen.has(line):
			continue
		seen[line] = true
		_problem(line)


## A scroll list with content but almost no height shows an empty card.
func _check_scrolls(device: String, name_text: String, top: Node) -> void:
	var nodes: Array[Node] = top.find_children("*", "ScrollContainer", true, false)
	for node: Node in nodes:
		var scroll: ScrollContainer = node as ScrollContainer
		if not scroll.is_visible_in_tree() or scroll.get_child_count() == 0:
			continue
		var inner: Control = scroll.get_child(0) as Control
		if inner != null and inner.visible and inner.get_combined_minimum_size().y > UiScale.dp(60.0) and scroll.size.y < UiScale.dp(40.0):
			_problem("%s %s: a scroll list has no room (%d px) for its content" % [device, name_text, int(scroll.size.y)])


## A wrapping label of several words that is narrower than its two longest
## words side by side: it stands in a column one word wide.
func _label_narrow(label: Label) -> bool:
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF or label.size.x <= 1.0:
		return false
	var words: PackedStringArray = label.text.split(" ", false)
	if words.size() < 3:
		return false
	var font: Font = label.get_theme_font(&"font")
	var fsize: int = label.get_theme_font_size(&"font_size")
	var widths: Array[float] = []
	for word: String in words:
		widths.append(font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x)
	widths.sort()
	# A name or a title that wraps with about two words to a line, whole and not
	# trimmed ("Tobin A., / Handyman"), reads well. Too narrow is a column that
	# leaves under two words a line on average. Not when the longest word does
	# not fit the column: word wrapping then breaks inside the word.
	if label.get_line_count() <= (words.size() + 1) / 2 and widths[widths.size() - 1] <= label.size.x:
		return false
	var two: float = widths[widths.size() - 1] + widths[widths.size() - 2] + font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
	return label.size.x + 1.0 < two


func _label_cut(label: Label) -> bool:
	if label.text.is_empty() or label.size.x <= 1.0:
		return false
	var font: Font = label.get_theme_font(&"font")
	var fsize: int = label.get_theme_font_size(&"font_size")
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		for line: String in label.text.split("\n"):
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > label.size.x + 1.0:
				return true
		return false
	if label.max_lines_visible > 0 and label.get_line_count() > label.max_lines_visible:
		return true
	return label.get_visible_line_count() < label.get_line_count()


func _gather_text(node: Node, out: Array[Control]) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	if node is UiButton or node is Label:
		var control: Control = node
		if control.size.x > 0.0 and control.size.y > 0.0:
			out.append(control)
	for child: Node in node.get_children():
		_gather_text(child, out)


## Any two visible HUD chips, cards or bars that overlap: buttons, the date
## and weather cards, the speed bar, the news line. A panel that docks over the
## HUD on purpose is not counted.
func _check_hud(device: String, name_text: String, screen: UiParkScreen, dock_rect: Rect2) -> void:
	if screen.hud == null or not screen.hud.is_visible_in_tree():
		return
	var items: Array[Control] = []
	_gather_hud(screen.hud, items)
	var safe: Rect2 = UiScale.safe_rect(_sub)
	for i: int in items.size():
		var rect: Rect2 = _at_rest(items[i])
		if dock_rect.size.x > 0.0 and dock_rect.intersects(rect):
			continue
		if not safe.encloses(rect.grow(-0.5)):
			_problem("%s %s: HUD %s runs off the safe area %s" % [device, name_text, _hud_name(items[i]), str(rect)])
		for j: int in range(i + 1, items.size()):
			if items[i].is_ancestor_of(items[j]) or items[j].is_ancestor_of(items[i]):
				continue
			var other: Rect2 = _at_rest(items[j])
			if dock_rect.size.x > 0.0 and dock_rect.intersects(other):
				continue
			var overlap: Rect2 = rect.intersection(other)
			if overlap.size.x > 2.0 and overlap.size.y > 2.0:
				_problem("%s %s: HUD %s overlaps %s" % [device, name_text, _hud_name(items[i]), _hud_name(items[j])])


func _hud_name(item: Control) -> String:
	if item is UiButton:
		var button: UiButton = item
		return "'%s'" % (button.label if not button.label.is_empty() else str(button.icon))
	var words: PackedStringArray = PackedStringArray()
	_words_in(item, words)
	return "card '%s'" % " ".join(words).left(40)


func _words_in(node: Node, out: PackedStringArray) -> void:
	if node is Label and not (node as Label).text.is_empty():
		out.append((node as Label).text)
	for child: Node in node.get_children():
		_words_in(child, out)


func _gather_hud(node: Node, out: Array[Control]) -> void:
	var item: CanvasItem = node as CanvasItem
	# A message line that waits is clear (alpha 0): it covers nothing.
	if item != null and (not item.visible or item.modulate.a <= 0.05):
		return
	if node is UiButton or node is PanelContainer:
		var control: Control = node
		if control.size.x > 1.0 and control.size.y > 1.0:
			out.append(control)
	for child: Node in node.get_children():
		_gather_hud(child, out)


func _buttons_under(node: Node) -> Array[UiButton]:
	var out: Array[UiButton] = []
	_gather(node, out)
	return out


func _gather(node: Node, out: Array[UiButton]) -> void:
	var item: CanvasItem = node as CanvasItem
	if item != null and not item.visible:
		return
	if node is UiButton:
		var button: UiButton = node
		if button.size.x > 0.0 and button.size.y > 0.0:
			out.append(button)
	for child: Node in node.get_children():
		_gather(child, out)


func _problem(text: String) -> void:
	_problems += 1
	print("PROBLEM %d%% %s" % [_text, text])


# Building a coaster through the track window's own buttons ------------------------

## Presses a track window button the way a finger does, then lets a frame pass.
func _press(panel: UiTrackPanel, id: StringName) -> void:
	var button: UiButton = panel.controls.get(id)
	if button == null or not button.visible or button.disabled:
		print("coaster: button %s is %s" % [id, "missing" if button == null else ("hidden" if not button.visible else "disabled: " + button.reason)])
		return
	button.pressed.emit()
	await process_frame


func _find_button(root: Node, label: String) -> UiButton:
	for button: UiButton in _buttons_under(root):
		if button.label == label or button.label.begins_with(label):
			return button
	return null


## Plays the whole coaster flow with the real buttons: station, track, close the
## circuit, entrance and exit, Test, then Open ride, and runs the park until
## guests ride it, in the bare Wide Meadow with its start path.
func _drive_coaster(old: UiParkScreen) -> void:
	await _clear_park_layers(old)
	_shell._free_park()
	await _frames(3)
	_shell._begin_new("sandbox_meadow")
	await _frames(4)
	var screen: UiParkScreen = _shell.park_screen
	var park: Park = screen.park
	screen.set_speed(0)
	var rig: CameraRig = screen.view.camera()
	var w: World = park.world
	var spot: Vector2i = w.gate_tile - World.DIRS[w.gate_dir] * 14
	var site: Vector3 = Vector3(spot.x * World.TILE + 2.0, 0.0, spot.y * World.TILE + 2.0)
	site.y = w.ground_at(site.x, site.z)
	rig.focus_on(site, true)
	print("coaster: map %dx%d, gate %s dir %d, building near %s" % [w.width, w.height, str(w.gate_tile), w.gate_dir, str(spot)])
	await _frames(3)
	screen.tools.start_track("looping_coaster")
	await _frames(3)
	var panel: UiTrackPanel = screen.track_panel
	for turn: int in 4:
		await _press(panel, &"build")
		await _frames(2)
		if bool(screen.tools.track.readout().get("ok", false)):
			break
		print("coaster: station facing %d leaves no room: %s" % [turn, str(screen.tools.track.readout().get("line1"))])
		screen.tools.undo()
		await _frames(2)
		await _press(panel, &"t1")
	# A lift hill up, a drop, a U-turn at ground level, then the circuit closes.
	var plan: Array = [[&"lift_up", 3], [&"s0", 1], [&"s-1", 3], [&"s0", 2], [&"t1", 2], [&"s0", 2]]
	for step: Array in plan:
		for i: int in int(step[1]):
			if step[0] == &"lift_up":
				await _press(panel, &"lift")
				await _press(panel, &"s1")
			else:
				await _press(panel, step[0])
			if step[0] == &"t1" and i == 0:
				await _snap(_device_now, "coaster_curve")
			await _press(panel, &"build")
		var r: Dictionary = screen.tools.track.readout()
		print("coaster: after %s x%d: pieces %d, ok %s, %s" % [step[0], step[1], int(r.get("pieces", 0)), str(r.get("ok")), str(r.get("line1"))])
	await _frames(2)
	var context: UiButton = panel.controls[&"context"]
	print("coaster: context button: '%s' visible %s" % [context.label, str(context.visible)])
	await _press(panel, &"context")
	# The tool draws "Looking for a way back..." for a frame, then searches.
	var waited: int = 0
	while screen.tools.track.is_searching() and waited < 30:
		await _frames(1)
		waited += 1
	print("coaster: search took %d frames, strip %s" % [waited, str(screen.tools.track.readout().get("line1"))])
	await _press(panel, &"build")
	var ride: Ride = park.rides.ride(screen.tools.track.ride_id)
	print("coaster: after closing: pieces %d, closed %s, build label '%s'" % [ride.track.segments.size(), str(screen.tools.track.readout().get("closed")), panel.controls[&"build"].label])
	for i: int in 3:
		if not panel.controls[&"build"].label.begins_with("Place"):
			break
		await _press(panel, &"build")
		print("coaster: gate step, entrance %s exit %s" % [str(ride.entrance), str(ride.exit)])
	await _frames(2)
	# The game offers to connect the ride once both gates are placed. Say yes.
	var connect_button: UiButton = _find_button(screen, "Connect for me")
	print("coaster: connect offer %s" % ("shown" if connect_button != null else "NOT shown"))
	if connect_button != null:
		connect_button.pressed.emit()
		await _frames(2)
	print("coaster: still missing after connecting: '%s'" % RideLink.problem(park, ride))
	screen.tools.close_tool()
	await _frames(3)
	# Test and Open through the ride panel's own buttons.
	screen.open_panel("ride", ride.id)
	await _frames(3)
	var ride_panel: UiInfoPanel = screen.panels[0]
	var test_button: UiButton = _find_button(ride_panel, "Test")
	print("coaster: panel Test button %s" % ("found" if test_button != null and test_button.visible else "missing"))
	if test_button != null:
		test_button.pressed.emit()
	var guard: int = 0
	while ride.track.test_state != TrackRide.TestState.PASSED and ride.track.test_state != TrackRide.TestState.FAILED and guard < 400:
		for t: int in 200:
			park.tick()
		await process_frame
		guard += 1
	print("coaster: test %s after %d ticks, excitement %d intensity %d nausea %d, %s" % [str(ride.track.test_state), guard * 200, ride.excitement, ride.intensity, ride.nausea, ride.test_fail])
	ride_panel.refresh()
	await _frames(3)
	var open_button: UiButton = _find_button(ride_panel, "Open")
	print("coaster: panel Open %s" % ("found" if open_button != null and open_button.visible else "missing"))
	if open_button != null and open_button.visible and not open_button.disabled:
		open_button.pressed.emit()
		await _frames(2)
	print("coaster: ride state %s" % str(ride.state))
	for t: int in 36000:
		park.tick()
	print("coaster: after 36000 ticks: riders %d total, queue %d, state %s, guests %d" % [ride.riders_total, ride.queue.size(), str(ride.state), park.guests.in_park])
	print("coaster: join node %d, exit node %d, queue nodes %d, price %d, suits %d%%, reliability cond %d, why %s" % [ride.join_node, ride.exit_node, ride.queue_nodes.size(), ride.price, park.rides.suits_percent(ride), ride.condition, str(ride.why)])
	screen.open_panel("ride", ride.id)
	screen.set_speed(0)
	await _frames(3)
	print("coaster: toast at %s size %s free %s goal visible %s goal rect %s" % [str(screen.hud.toast_panel.position), str(screen.hud.toast_panel.size), str(screen.hud.free_rect), str(screen.hud.goal_button.is_visible_in_tree()), str(screen.hud.goal_button.get_global_rect())])
