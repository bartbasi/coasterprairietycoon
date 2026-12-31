# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Checks the tutorial card on every screen shape at 100% and 200% text: the
## card and its buttons sit inside the safe area, the card never covers what it
## points at, every button is at least 48 dp, and no line of text is cut off.
## Saves a picture of each case. Needs a window:
##     bash scripts/gpu.sh 600 --path . --script res://tests/tools/tutorial_audit.gd
## Options after "--": --device=phone,fold,cover,windows --text=100,200
## --out=user://tutorial_audit/ --cases=lift,card_passed (only these) --cost (only measure what the card's place search
## costs a frame, in microseconds, on the cases with many buttons)
## "tutorial audit problems: 0" and exit code 0 mean every case passes.

const DEVICES: Dictionary = {
	"fold": {"size": Vector2i(2176, 1812), "density": 2.4, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"cover": {"size": Vector2i(2316, 904), "density": 2.6, "touch": 1, "inset": Vector4(0, 0, 0, 0)},
	"phone": {"size": Vector2i(2340, 1080), "density": 3.0, "touch": 1, "inset": Vector4(11, 0, 0, 5)},
	"windows": {"size": Vector2i(1280, 720), "density": 1.0, "touch": 0, "inset": Vector4(0, 0, 0, 0)},
}
const CASES: PackedStringArray = ["look", "ride_sheet", "ride_place", "connect", "stalls_sheet", "staff_page", "station", "lift", "drop", "skip", "done", "offer", "campaign", "connect_gone", "test_gone", "ready", "card_passed", "card_failed", "card_engineer"]

var _devices: PackedStringArray = PackedStringArray(["phone", "fold", "cover", "windows"])
var _texts: PackedInt32Array = PackedInt32Array([100, 200])
var _out: String = "user://tutorial_audit/"
var _sub: SubViewport
var _shell: UiAppShell
var _problems: int = 0
var _name: String = ""
var _text_pct: int = 100
var _cost: bool = false
var _only: PackedStringArray = PackedStringArray()
const COST_CASES: PackedStringArray = ["station", "lift", "drop", "connect_gone", "test_gone", "stalls_sheet"]


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--device="):
			_devices = arg.trim_prefix("--device=").split(",")
		elif arg.begins_with("--text="):
			_texts = PackedInt32Array()
			for t: String in arg.trim_prefix("--text=").split(","):
				_texts.append(int(t))
		elif arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg == "--cost":
			_cost = true
		elif arg.begins_with("--cases="):
			_only = arg.trim_prefix("--cases=").split(",")
	_run.call_deferred()


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	SaveStore.use_dev_folder("tutorial_audit")
	SaveStore.make_dirs()
	TutorialRecord.path_override = "user://dev/tutorial_audit/tutorial.json"
	CampaignProgress.path_override = "user://dev/tutorial_audit/campaign.json"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	for device: String in _devices:
		for text: int in _texts:
			for case_name: String in (_only if not _only.is_empty() else (COST_CASES if _cost else CASES)):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(TutorialRecord.path_override))
				await _case(device, text, case_name)
	print("tutorial audit problems: %d" % _problems)
	quit(1 if _problems > 0 else 0)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _problem(text: String) -> void:
	_problems += 1
	print("tutorial audit: %s: %s" % [_name, text])


func _case(device: String, text: int, case_name: String) -> void:
	_name = "%s %d%% %s" % [device, text, case_name]
	_text_pct = text
	var spec: Dictionary = DEVICES[device]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = int(spec["touch"])
	var inset: Vector4 = spec["inset"]
	UiScale.has_inset_override = inset != Vector4.ZERO
	UiScale.inset_override = inset
	UiSettings.text_percent = text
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
	if case_name == "offer" or case_name == "campaign":
		await _entry_case(case_name)
	else:
		_shell._begin_new(Tutorial.SCENARIO_ID)
		await _frames(6)
		var screen: UiParkScreen = _shell.park_screen
		await _set_up(screen, case_name)
		var ui: UiTutorial = screen.tutorial
		ui.refresh()
		await _frames(8)
		ui.refresh()
		await _frames(4)
		if _cost:
			_measure(ui)
		else:
			_check_card(screen, ui, case_name)
	var path: String = "%s%s_%s_t%d.png" % [_out, device, case_name, text]
	_sub.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
	_shell.queue_free()
	_sub.queue_free()
	await _frames(3)


## Puts the park and the screen in the state of one case, with the tools.
func _set_up(screen: UiParkScreen, case_name: String) -> void:
	var ui: UiTutorial = screen.tutorial
	var tut: Tutorial = ui.tutorial
	var tools: ToolHost = screen.tools
	if case_name == "look":
		return
	tut.note("pan")
	tut.note("zoom")
	match case_name:
		"ride_sheet":
			screen._open_build()
		"ride_place":
			tools.start_place("ride", "carousel")
		"connect":
			_carousel(screen)
		"stalls_sheet", "staff_page", "station", "lift", "drop", "done":
			var ride: Ride = _carousel(screen)
			for layer: Control in screen.layers.duplicate():
				if is_instance_valid(layer):
					layer.queue_free()
			await _frames(2)
			tools.connect_ride(ride.id)
			screen.park.execute(RideArea.ride_open(ride.id))
			tut.latched["rider"] = true
			tut.note("guest_panel")
			for layer2: Control in screen.layers.duplicate():
				if is_instance_valid(layer2):
					layer2.queue_free()
			await _frames(2)
			if case_name == "stalls_sheet":
				screen._open_build()
				return
			for id: String in ["stalls", "tidy", "staff", "path"]:
				if case_name == "staff_page" and id == "staff":
					screen.open_manage("staff")
					return
				tut.skipped[id] = true
			if case_name == "station":
				tools.start_track("junior_coaster")
				return
			if case_name == "done":
				for i: int in Tutorial.count():
					tut.skipped[str(Tutorial.STEPS[i]["id"])] = true
				return
			tools.start_track("junior_coaster")
			var track: TrackTool = tools.track
			track._station_center = Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.get_center().y)
			track._station_dir = Tutorial.STATION_DIR
			track.refresh()
			track.build()
			if case_name == "drop":
				track.select("slope", 1)
				track.select("modifier", "lift")
				for i2: int in 4:
					track.build()
				track.select("slope", 0)
				track.build()
		"skip":
			ui.ask_skip()
		"connect_gone":
			# The Connect card was tapped away: the card says how to get back.
			_carousel(screen)
			await _frames(3)
			screen.handle_back()
			await _frames(3)
		"test_gone", "ready", "card_passed", "card_failed", "card_engineer":
			var ride2: Ride = _carousel(screen)
			for layer3: Control in screen.layers.duplicate():
				if is_instance_valid(layer3):
					layer3.queue_free()
			await _frames(2)
			tools.connect_ride(ride2.id)
			screen.park.execute(RideArea.ride_open(ride2.id))
			tut.latched["rider"] = true
			tut.note("guest_panel")
			for layer4: Control in screen.layers.duplicate():
				if is_instance_valid(layer4):
					layer4.queue_free()
			await _frames(2)
			for id2: String in ["stalls", "tidy", "staff", "path"]:
				tut.skipped[id2] = true
			if case_name == "ready":
				ui.refresh()
				ui.choice_button.pressed.emit()
				await _frames(4)
				return
			_whole_coaster(screen, case_name != "card_engineer")
			if case_name == "test_gone":
				tools.close_tool()
				await _frames(3)
				return
			# The builder stays open with a result card of its own on top.
			var coaster: Ride = Tutorial.coaster_ride(screen.park)
			match case_name:
				"card_passed":
					coaster.excitement = 5.0
					coaster.intensity = 4.0
					coaster.nausea = 2.0
					coaster.track.test_state = TrackRide.TestState.PASSED
				"card_failed":
					coaster.track.test_state = TrackRide.TestState.FAILED
					coaster.test_fail = "The train did not finish a lap."
				"card_engineer":
					# No lift on the climb: a real test fails and the engineer can help.
					screen.park.execute(RideArea.ride_test(coaster.id, false))
					screen.set_speed(4)
					var waited: int = 0
					while coaster.track.test_state != TrackRide.TestState.FAILED and coaster.track.test_state != TrackRide.TestState.PASSED and waited < 1500:
						await process_frame
						waited += 1
					screen.set_speed(1)
			screen.track_panel.show_result(coaster)
			await _frames(6)


## The suggested coaster, built with the builder's buttons and closed.
func _whole_coaster(screen: UiParkScreen, with_lift: bool = true) -> void:
	var tools: ToolHost = screen.tools
	tools.start_track("junior_coaster")
	var track: TrackTool = tools.track
	track.search_at_once = true
	track._station_center = Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.get_center().y)
	track._station_dir = Tutorial.STATION_DIR
	track.refresh()
	track.build()
	track.select("slope", 1)
	if str(track.selection["modifier"]) != "lift":
		track.select("modifier", "lift")
	var coaster: Ride = Tutorial.coaster_ride(screen.park)
	var count: int = 0
	while not screen.tutorial.tutorial.check("lift", screen.park) and count < 8:
		track.build()
		count += 1
	if not with_lift:
		for seg: TrackSegment in coaster.track.segments:
			seg.flags &= ~TrackSegment.FLAG_LIFT
	track.select("slope", 0)
	track.build()
	track.select("turn", 1)
	count = 0
	while not Tutorial.turned_back(coaster) and count < 6:
		track.build()
		count += 1
	track.select("turn", 0)
	track.build()
	track.select("slope", -1)
	count = 0
	while count < 10:
		var end: Dictionary = coaster.track.end_state(true)
		if int(end["slope"]) < 0 and int(end["z"]) <= coaster.track.station_z + 5:
			break
		track.build()
		count += 1
	track.select("slope", 0)
	track.build()
	track.run_context()
	track.build()


func _carousel(screen: UiParkScreen) -> Ride:
	var tools: ToolHost = screen.tools
	tools.start_place("ride", "carousel")
	tools.confirm()
	tools.confirm()
	tools.confirm()
	return Tutorial.flat_ride(screen.park)


## What one frame of the card's place search costs, on average of 60 calls.
func _measure(ui: UiTutorial) -> void:
	if not ui.card.visible:
		print("card cost: %s: card hidden" % _name)
		return
	var began: int = Time.get_ticks_usec()
	for i: int in 60:
		ui._place_card()
	print("card cost: %s: %.0f us per frame" % [_name, float(Time.get_ticks_usec() - began) / 60.0])


## A result card of the builder is open in a coaster step: the finger must have
## somewhere right to point, on the card (its way out, or its button), and the
## tutorial's card must sit on none of the card's buttons.
func _check_result_card(screen: UiParkScreen, ui: UiTutorial) -> void:
	var cards: Array[UiModal] = screen.track_panel.open_cards()
	if cards.is_empty():
		_problem("no result card is open")
		return
	var modal: UiModal = cards[cards.size() - 1]
	var control: Control = ui.target.get("control") as Control
	if ui.target.is_empty() or control == null:
		_problem("the finger has nowhere to point with the result card open")
	elif not modal.is_ancestor_of(control):
		_problem("the finger is on %s, not on the result card" % ui.target_word)
	if ui.card.visible:
		var rect: Rect2 = ui.card.get_global_rect()
		for button: UiButton in _buttons(modal):
			if button.is_visible_in_tree() and rect.intersection(button.get_global_rect()).get_area() > 1.0:
				_problem("the tutorial card covers '%s' of the result card" % button.label)
	print("result card: %s: finger on %s, step %s" % [_name, ui.target_word, str(ui.tutorial.step().get("id", ""))])


func _check_card(screen: UiParkScreen, ui: UiTutorial, case_name: String) -> void:
	var safe: Rect2 = UiScale.safe_rect(_sub)
	var min_px: float = UiScale.dp(48.0) - 0.5
	if case_name.begins_with("card_"):
		_check_result_card(screen, ui)
		_check_buttons(ui.card, safe, min_px)
		return
	if case_name == "skip":
		var modal: UiModal = ui.get("_confirm") as UiModal
		if modal == null:
			_problem("the skip question did not open")
			return
		if not safe.encloses(modal.card.get_global_rect().grow(-0.5)):
			_problem("the skip card runs off the safe area")
		_check_buttons(modal, safe, min_px)
		return
	if not ui.card.visible:
		_problem("the card is hidden (target %s)" % ui.target_word)
		return
	var rect: Rect2 = ui.card.get_global_rect()
	if not safe.encloses(rect.grow(-0.5)):
		_problem("the card %s runs off the safe area %s" % [str(rect), str(safe)])
	var aim: Rect2 = ui.target.get("rect", Rect2()) as Rect2
	if aim.size.x > 0.0 and rect.intersects(aim.grow(-1.0)):
		_problem("the card covers its target %s (%s)" % [ui.target_word, str(aim)])
	if case_name != "look" and case_name != "done" and ui.target.is_empty():
		_problem("no target")
	# The card sits on no button of the park screen (UX 14).
	# Not the builder's strip, which only says what Build will do, and not under
	# a card or sheet on top, where no button can be tapped. At 200% text a
	# short screen has no room left, so the rule holds up to 150%.
	var strip: Control = screen.track_panel.controls.get(&"strip") as Control
	for button: UiButton in _buttons(screen.hud) + _buttons(screen.tool_bar) + _buttons(screen.track_panel):
		if _text_pct <= 150 and ui._top_layer() == null and button != strip and button.is_visible_in_tree() and rect.intersection(button.get_global_rect()).get_area() > 1.0:
			_problem("the card covers the button '%s'" % button.label)
	match case_name:
		"connect_gone", "test_gone":
			if not ui.target_word in ["flat_ride", "coaster"]:
				_problem("the finger is on %s, not on the ride" % ui.target_word)
			if Tutorial.gone_text(ui.tutorial.step(), ui.target_word, UiScale.is_touch()) != ui._body.text:
				_problem("the card does not say how to get back: '%s'" % ui._body.text)
		"ready":
			if ui.target_word != "ready:place":
				_problem("the finger is on %s, not on a ready made coaster" % ui.target_word)
			else:
				# The Place button the finger is on shows in the sheet's list.
				var place: Control = ui.target.get("control") as Control
				var list: Node = place.get_parent()
				while list != null and not (list is ScrollContainer):
					list = list.get_parent()
				if list == null or not (list as ScrollContainer).get_global_rect().encloses(place.get_global_rect().grow(-1.0)):
					_problem("the Place button is out of view in its list: %s" % str(place.get_global_rect()))
	_check_buttons(ui.card, safe, min_px)
	_check_labels(ui.card)


func _check_buttons(node: Node, safe: Rect2, min_px: float) -> void:
	for button: UiButton in _buttons(node):
		var r: Rect2 = button.get_global_rect()
		# A button of a list that scrolls, below or above what shows, is reached
		# by scrolling: it is no fault that it lies outside the screen.
		if _scrolled_out(button):
			continue
		if r.size.x < min_px or r.size.y < min_px:
			_problem("'%s' is %s, under 48 dp" % [button.label, str(r.size)])
		if not safe.encloses(r.grow(-0.5)):
			_problem("'%s' is outside the safe area" % button.label)


func _scrolled_out(control: Control) -> bool:
	var up: Node = control.get_parent()
	while up != null:
		if up is ScrollContainer and not (up as ScrollContainer).get_global_rect().encloses(control.get_global_rect()):
			return true
		up = up.get_parent()
	return false


## A label taller than its box, or a single line wider than it, is cut off.
func _check_labels(node: Node) -> void:
	for child: Node in node.get_children():
		var label: Label = child as Label
		if label != null and label.is_visible_in_tree() and not label.text.is_empty():
			var need: float = label.get_minimum_size().y
			if label.size.y + 1.0 < need:
				_problem("the text '%s' is cut off" % label.text.left(30))
		_check_labels(child)


func _entry_case(case_name: String) -> void:
	if case_name == "offer":
		_shell.show_screen(UiAppShell.Screen.START)
		await _frames(6)
		var start: UiStartScreen = _shell.current as UiStartScreen
		if start == null or start.tutorial_button == null:
			_problem("no first run offer on a fresh install")
			return
		_check_buttons(start, UiScale.safe_rect(_sub), UiScale.dp(48.0) - 0.5)
	else:
		_shell.show_screen(UiAppShell.Screen.CAMPAIGN)
		await _frames(6)
		var page: UiCampaignPage = _shell.current as UiCampaignPage
		if page == null or page.tutorial_button == null:
			_problem("no tutorial card on the campaign page")
			return
		if page.tutorial_button.get_index() != 0:
			_problem("the tutorial card is not first")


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
