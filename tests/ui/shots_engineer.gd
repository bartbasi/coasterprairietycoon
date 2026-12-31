# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## Pictures of the park engineer's choices (shots.gd, screen "engineer"): the
## failed card while he looks and with his price, the ride panel, the builder
## after Fix it myself, and the pass card. The real search is a stand in, so a
## fake with the same shape (plan, why, finished, step) is put in the desk.

const TrackFx: GDScript = preload("res://tests/track/track_fixtures.gd")
const IDS: Array = ["straight", "straight", "bank_0_r1", "curve_medium_r_b1", "curve_medium_r_b1", "bank_r1_0",
	"slope_0_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_1", "slope_1_0",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0",
	"straight", "bank_0_r1", "curve_medium_r_b1", "bank_r1_0", "curve_small_r", "curve_large_l", "curve_medium_r",
	"curve_large_r", "straight", "curve_small_l"]

## How many step() units the fake needs. Huge: only run_all finishes it.
static var long_search: bool = true


class Fake:
	extends TrackEngineer
	var left: int = 0
	var wanted: Dictionary = {}

	func _init(park_in: Park, id_in: int, plan_in: Dictionary, units: int) -> void:
		super(park_in, id_in)
		wanted = plan_in
		left = units

	func step(budget: int = TrackEngineer.STEP) -> void:
		if finished:
			return
		left -= budget
		if left <= 0:
			plan = wanted
			finished = true


static func make(park: Park, ride_id: int) -> TrackEngineer:
	var fix: Dictionary = TrackArea.repair(park, ride_id)
	var plan: Dictionary = {"command": fix["command"], "cost": 42000, "fee": 10000, "changes": [
		{"segment": 3, "what": "lift", "words": "Carry the lift over the top.", "done": "Carried the lift over the top."},
		{"segment": 9, "what": "brake", "words": "Add brakes before the station.", "done": "Added brakes before the station."},
		{"segment": 12, "what": "bank", "words": "Lean the curve.", "done": "Leaned the curve."}]}
	return Fake.new(park, ride_id, plan, 2000000000 if long_search else 1)


## A height in meters that clears the ground under the whole layout (x from
## 30, y from 30), so no piece runs underground.
static func clear_z(park: Park, y: int = 30) -> int:
	var top: int = 0
	for x: int in range(28, 70):
		for t: int in range(y - 6, y + 12):
			top = maxi(top, park.world.tile_low(Vector2i(x, t)))
	return top + 1


## Only Fix it myself, on a coaster that runs under the ground (underground
## true) or wholly above it.
static func prepare_myself(screen: UiParkScreen, device: String, host: Object, underground: bool) -> void:
	var park: Park = screen.park
	var z: int = 0 if underground else clear_z(park)
	var ride: Ride = TrackFx.layout(park, 30, 30, z, IDS.duplicate(), false)
	if ride == null:
		print("PROBLEM %s engineer: the coaster did not build" % device)
		return
	screen.tools.connect_ride(ride.id)
	TrackFx.run_test(park, ride.id)
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = make
	long_search = false
	screen._show_result_card(ride)
	await host._frames(6)
	UiEngineerDesk.work(park, ride.id, true)
	await host._frames(4)
	var card: UiTestCard = null
	for layer: Control in screen.layers:
		if layer is UiTestCard:
			card = layer as UiTestCard
	if card != null and card.offer != null:
		card.offer.myself_button.pressed.emit()
	await host._frames(40)
	await host._snap(device, "engineer_myself_under" if underground else "engineer_myself_above")
	UiEngineerDesk.reset()
	long_search = true


static func prepare(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ride: Ride = TrackFx.layout(park, 30, 30, 0, IDS.duplicate(), false)
	if ride == null:
		print("PROBLEM %s engineer: the coaster did not build" % device)
		return
	# Joined to the paths, as a ride the player placed would be.
	screen.tools.connect_ride(ride.id)
	TrackFx.run_test(park, ride.id)
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = make
	long_search = true
	# While he looks.
	screen._show_result_card(ride)
	await host._frames(6)
	await host._snap(device, "engineer_looking")
	# With his price.
	UiEngineerDesk.work(park, ride.id, true)
	await host._frames(6)
	await host._snap(device, "engineer_failed")
	# Fix it myself: the builder, the piece marked, the reason in a line.
	var card: UiTestCard = null
	for layer: Control in screen.layers:
		if layer is UiTestCard:
			card = layer as UiTestCard
	if card != null and card.offer != null:
		card.offer.myself_button.pressed.emit()
	await host._frames(40)
	await host._snap(device, "engineer_myself")
	screen.tools.close_tool()
	await host._frames(3)
	# The ride panel.
	screen.open_panel("ride", ride.id)
	await host._frames(6)
	UiEngineerDesk.work(park, ride.id, true)
	await host._frames(8)
	await host._snap(device, "engineer_panel")
	for open_one: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(open_one)
	await host._frames(3)
	# The pass card after his work: gates made, the test counted as passed.
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = 560
	ride.intensity = 480
	ride.nausea = 210
	ride.why = PackedStringArray()
	UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Carried the lift over the top.", "Added brakes before the station.", "Leaned the curve."]))
	screen._show_result_card(ride)
	await host._frames(8)
	await host._snap(device, "engineer_pass")
	UiEngineerDesk.reset()


const Cases: GDScript = preload("res://tests/ui/engineer_cases.gd")


## The real search through the real cards: five broken coasters, the failed card
## with what the engineer found, and for those with a plan the pass card after
## his work. Every picture goes on one sheet at the end.
static func prepare_real(screen: UiParkScreen, device: String, host: Object) -> void:
	UiEngineerDesk.reset()
	var shots: Array[Image] = []
	var cases: Array = [
		["lift", Cases.design_case("no_chain", "chain lift")],
		["fast", Cases.design_case("no_trims", "too fast")],
		["trims", Cases.design_case("slow_trims")],
		["loop", Cases.loop_case(false)],
		["half", Cases.loop_case(true)]]
	for entry: Array in cases:
		var name_text: String = str(entry[0])
		var case: Array = entry[1]
		if case.is_empty():
			print("PROBLEM %s engineer_real %s: the case did not build" % [device, name_text])
			continue
		var park: Park = case[0]
		var ride: Ride = case[1]
		var card: UiTestCard = UiTestCard.new(park, ride, false)
		screen.add_layer(card)
		await host._frames(6)
		UiEngineerDesk.work(park, ride.id, true)
		await host._frames(8)
		await host._snap(device, "engineer_real_%s_failed" % name_text)
		shots.append(host._sub.get_texture().get_image())
		card.close()
		await host._frames(3)
		var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
		if plan.is_empty():
			continue
		var lines: PackedStringArray = UiEngineerDesk.lines(plan, true)
		if not park.execute(plan["command"]).ok:
			print("PROBLEM %s engineer_real %s: the plan did not run" % [device, name_text])
			continue
		TrackFx.run_test(park, ride.id)
		UiTestCard.note_engineered(park, ride.id, lines)
		var pass_card: UiTestCard = UiTestCard.new(park, ride, false)
		screen.add_layer(pass_card)
		await host._frames(8)
		await host._snap(device, "engineer_real_%s_passed" % name_text)
		shots.append(host._sub.get_texture().get_image())
		pass_card.close()
		await host._frames(3)
	# One sheet, three pictures across, each at half size.
	if shots.is_empty():
		return
	var cell: Vector2i = Vector2i(shots[0].get_width() / 2, shots[0].get_height() / 2)
	var cols: int = 3
	var rows: int = (shots.size() + cols - 1) / cols
	var sheet: Image = Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.WHITE)
	for i: int in shots.size():
		var small: Image = shots[i].duplicate()
		small.convert(Image.FORMAT_RGBA8)
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
	var path: String = "%s%s_engineer_real_sheet.png" % [host._out, device]
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("%s ok" % path)
	UiEngineerDesk.reset()


## Only the changed cards on one sheet: the failed card with the "Then" line
## (a ride that suits guests, and one too wild), and the pass card of a ride no
## guest would board, after the engineer and with no engineer.
static func prepare_after(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ride: Ride = TrackFx.layout(park, 30, 30, clear_z(park), IDS.duplicate(), false)
	if ride == null:
		print("PROBLEM %s engineer_after: the coaster did not build" % device)
		return
	TrackFx.run_test(park, ride.id)
	var shots: Array[Image] = []
	long_search = false
	for after: Dictionary in [{"excitement": 760, "intensity": 600, "nausea": 300, "suits": 32}, {"excitement": 224, "intensity": 820, "nausea": 300, "suits": 4}]:
		UiEngineerDesk.reset()
		UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
			var made: TrackEngineer = make(park_in, id)
			(made as Fake).wanted["after"] = after
			return made
		screen._show_result_card(ride)
		await host._frames(6)
		UiEngineerDesk.work(park, ride.id, true)
		await host._frames(8)
		await host._snap(device, "engineer_after_%d" % int(after["suits"]))
		shots.append(host._sub.get_texture().get_image())
		for layer: Control in screen.layers.duplicate():
			if layer is UiTestCard:
				(layer as UiTestCard).close()
		await host._frames(3)
	UiEngineerDesk.reset()
	long_search = true
	# The pass card of a ride no guest would board, not yet connected.
	ride.track.test_state = TrackRide.TestState.PASSED
	ride.excitement = 224
	ride.intensity = 1000
	ride.nausea = 1000
	ride.why = PackedStringArray(["Vertical forces too high (8.0 g)", "Lateral forces too high (4.9 g)"])
	ride.state = Ride.State.CLOSED
	for by_engineer: bool in [true, false]:
		if by_engineer:
			UiTestCard.note_engineered(park, ride.id, PackedStringArray(["Added brakes before the station, set to 6 m/s."]))
		screen._show_result_card(ride)
		await host._frames(8)
		await host._snap(device, "engineer_toointense_%s" % ("fixed" if by_engineer else "plain"))
		shots.append(host._sub.get_texture().get_image())
		for layer2: Control in screen.layers.duplicate():
			if layer2 is UiTestCard:
				(layer2 as UiTestCard).close()
		await host._frames(3)
	UiTestCard.forget_engineered()
	save_sheet(shots, device, host, "engineer_after_sheet", 2)


static func save_sheet(shots: Array[Image], device: String, host: Object, name_text: String, cols: int) -> void:
	if shots.is_empty():
		return
	var cell: Vector2i = Vector2i(shots[0].get_width() / 2, shots[0].get_height() / 2)
	var rows: int = (shots.size() + cols - 1) / cols
	var sheet: Image = Image.create(cell.x * cols, cell.y * rows, false, Image.FORMAT_RGBA8)
	sheet.fill(Color.WHITE)
	for i: int in shots.size():
		var small: Image = shots[i].duplicate()
		small.convert(Image.FORMAT_RGBA8)
		small.resize(cell.x, cell.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(small, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * cell.x, (i / cols) * cell.y))
	var path: String = "%s%s_%s.png" % [host._out, device, name_text]
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("%s ok" % path)


## The builder with the leaning curve hint (strip and orange button), the same
## after a tap on it, the picker with the Leaning curve tile, and an engineer
## card with the longest plan (six changes, three shown and "And 3 more.").
static func prepare_lean(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ids: Array = ["straight"] + TrackFx.hill(3) + ["straight"]
	var ride: Ride = TrackFx.layout(park, 30, 30, clear_z(park), ids, false)
	if ride == null:
		print("PROBLEM %s lean: the coaster did not build" % device)
		return
	var shots: Array[Image] = []
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	var tool: TrackTool = screen.tools.track
	tool.select("turn", 1)
	tool.select("size", "medium")
	tool.select("bank", 0)
	await host._frames(8)
	await host._snap(device, "lean_hint")
	shots.append(host._sub.get_texture().get_image())
	var panel: UiTrackPanel = screen.track_panel
	var context: UiButton = panel.controls[&"context"]
	if not context.label.begins_with("Use a leaning curve"):
		print("PROBLEM %s lean: the button says '%s'" % [device, context.label])
	context.pressed.emit()
	await host._frames(8)
	await host._snap(device, "lean_taken")
	shots.append(host._sub.get_texture().get_image())
	tool.select("element", "")
	tool.select("turn", 0)
	await host._frames(4)
	panel.toggle_elements()
	await host._frames(6)
	await host._snap(device, "lean_picker")
	shots.append(host._sub.get_texture().get_image())
	panel.close_tray()
	screen.tools.close_tool()
	await host._frames(3)
	# The longest engineer card.
	screen = await host._sandbox()
	park = screen.park
	ride = TrackFx.layout(park, 30, 30, clear_z(park), IDS.duplicate(), false)
	if ride == null:
		print("PROBLEM %s lean: the second coaster did not build" % device)
		return
	TrackFx.run_test(park, ride.id)
	UiEngineerDesk.reset()
	UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
		var made: TrackEngineer = make(park_in, id)
		var wanted: Dictionary = (made as Fake).wanted
		for extra: String in ["Put trims before the curve on piece 14.", "Swap the flat curve on piece 12 for a leaning one.", "Raise the brakes' speed to 22 m/s."]:
			(wanted["changes"] as Array).append({"segment": 14, "what": "x", "words": extra, "done": extra})
		wanted["after"] = {"excitement": 520, "intensity": 700, "nausea": 300, "suits": 41}
		return made
	long_search = false
	screen._show_result_card(ride)
	await host._frames(6)
	UiEngineerDesk.work(park, ride.id, true)
	await host._frames(8)
	await host._snap(device, "lean_long_card")
	shots.append(host._sub.get_texture().get_image())
	for layer: Control in screen.layers.duplicate():
		if layer is UiTestCard:
			(layer as UiTestCard).close()
	await host._frames(3)
	UiEngineerDesk.reset()
	long_search = true
	save_sheet(shots, device, host, "lean_sheet", 2)


class Silent:
	extends TrackEngineer
	var failure: String = ""

	func _init(park_in: Park, id_in: int, why_in: String) -> void:
		super(park_in, id_in)
		failure = why_in

	func step(_budget: int = TrackEngineer.STEP) -> void:
		if failure.is_empty():
			return
		plan = {}
		why = failure
		finished = true


## A coaster that passed its test but suits almost nobody: the pass card while
## the engineer looks, with his plan (real search), and with no plan.
static func prepare_calm(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ids: Array = ["straight"] + TrackFx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var ride: Ride = TrackFx.layout(park, 30, 30, clear_z(park), ids, true, true, "looping_coaster")
	if ride == null:
		print("PROBLEM %s calm: the coaster did not build" % device)
		return
	screen.tools.connect_ride(ride.id)
	TrackFx.run_test(park, ride.id)
	var shots: Array[Image] = []
	UiEngineerDesk.reset()
	long_search = true
	for pass_name: String in ["looking", "plan", "noplan"]:
		UiEngineerDesk.reset()
		if pass_name == "noplan":
			UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
				return Silent.new(park_in, id, "No change would suit 10 points more guests.")
		elif pass_name == "looking":
			# A search that never ends: the card while the engineer looks.
			UiEngineerDesk.factory = func(park_in: Park, id: int) -> TrackEngineer:
				return Silent.new(park_in, id, "")
		screen._show_result_card(ride)
		await host._frames(6)
		if pass_name != "looking":
			UiEngineerDesk.work(park, ride.id, true)
			await host._frames(8)
		await host._snap(device, "engineer_calm_%s" % pass_name)
		shots.append(host._sub.get_texture().get_image())
		for layer: Control in screen.layers.duplicate():
			if layer is UiTestCard:
				(layer as UiTestCard).close()
		await host._frames(3)
	UiEngineerDesk.reset()
	save_sheet(shots, device, host, "calm_sheet", 3)


## The pass card after the engineer's job, with Undo the fix: a repair and a
## calming. The job is done on the case's own park, as the screen would do it.
static func prepare_undo(screen: UiParkScreen, device: String, host: Object) -> void:
	var shots: Array[Image] = []
	var calm_park: Park = TrackFx.park(96)
	calm_park.finance.add(calm_park, "L01", 100000000)
	var ids: Array = ["straight"] + TrackFx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var calm_ride: Ride = TrackFx.layout(calm_park, 30, 40, 0, ids, true, true, "looping_coaster")
	TrackFx.run_test(calm_park, calm_ride.id)
	var cases: Array = [["repair", Cases.curve_case()], ["calm", [calm_park, calm_ride, "calm"]]]
	for entry: Array in cases:
		var case: Array = entry[1]
		if case.is_empty():
			print("PROBLEM %s undo_fix %s: the case did not build" % [device, entry[0]])
			continue
		var park: Park = case[0]
		var ride: Ride = case[1]
		UiEngineerDesk.reset()
		UiEngineerDesk.work(park, ride.id, true)
		var plan: Dictionary = UiEngineerDesk.plan(park, ride.id)
		var done: CommandResult = null if plan.is_empty() else park.execute(plan["command"])
		if done == null or not done.ok:
			print("PROBLEM %s undo_fix %s: no job" % [device, entry[0]])
			continue
		UiEngineerDesk.note_fix(park, ride.id, int(plan["cost"]), int(plan["fee"]), UiEngineerDesk.fee_back_of(done))
		TrackFx.run_test(park, ride.id)
		UiTestCard.note_engineered(park, ride.id, UiEngineerDesk.lines(plan, true))
		var card: UiTestCard = UiTestCard.new(park, ride, false)
		screen.add_layer(card)
		await host._frames(8)
		await host._snap(device, "undo_fix_%s" % entry[0])
		shots.append(host._sub.get_texture().get_image())
		card.close()
		await host._frames(3)
	UiEngineerDesk.reset()
	save_sheet(shots, device, host, "undo_fix_sheet", 2)


## The HUD's Undo button while a test runs (quiet, and a press says what to do)
## and after the test (a normal button again).
static func prepare_undo_state(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	park.finance.add(park, "L01", 100000000)
	var ids: Array = ["straight"] + TrackFx.hill(3) + ["straight", "straight", "curve_medium_r", "straight", "straight", "straight"]
	var ride: Ride = TrackFx.layout(park, 30, 40, 0, ids, true, true, "looping_coaster")
	if ride == null:
		print("PROBLEM %s undo_state: no ride" % device)
		return
	TrackFx.run_test(park, ride.id)
	UiEngineerDesk.reset()
	UiEngineerDesk.work(park, ride.id, true)
	screen.engineer_fix(ride.id)
	screen.set_speed(0)
	screen._refresh()
	var undo: UiButton = screen.hud.buttons[&"undo"] as UiButton
	undo.size = Vector2(96.0, 96.0)
	await host._frames(8)
	undo._down = true
	undo._release(Vector2(10.0, 10.0))
	await host._frames(4)
	print("undo_state %s: test running, disabled %s, reason '%s'" % [device, str(undo.disabled), undo.reason])
	await host._snap(device, "undo_quiet")
	var guard: int = 0
	while ride.state == Ride.State.TESTING and guard < 20 * 900:
		park.tick()
		guard += 1
	screen._refresh()
	await host._frames(12)
	await host._clear_park_layers(screen)
	await host._frames(6)
	print("undo_state %s: test over, disabled %s" % [device, str(undo.disabled)])
	await host._snap(device, "undo_normal")
	UiEngineerDesk.reset()


## The Finish it for me chips: while it looks, the Simple finish, Gentle with
## Another one, and Wild with pieces taken off first.
static func prepare_finish(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ids: Array = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_medium_r"]
	var ride: Ride = TrackFx.layout(park, 30, 30, clear_z(park), ids, false)
	if ride == null:
		print("PROBLEM %s finish: the coaster did not build" % device)
		return
	var shots: Array[Image] = []
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	var tool: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	var context: UiButton = panel.controls[&"context"]
	if context.label != "Finish it for me":
		print("PROBLEM %s finish: the button says '%s'" % [device, context.label])
	context.pressed.emit()
	await host._frames(1)
	await host._snap(device, "finish_looking")
	shots.append(host._sub.get_texture().get_image())
	var waited: int = 0
	while tool.is_searching() and waited < 900:
		await host._frames(1)
		waited += 1
	await host._frames(8)
	await host._snap(device, "finish_simple")
	shots.append(host._sub.get_texture().get_image())
	panel.finish_chips[1].pressed.emit()
	waited = 0
	while tool.is_searching() and waited < 900:
		await host._frames(1)
		waited += 1
	await host._frames(8)
	await host._snap(device, "finish_gentle")
	shots.append(host._sub.get_texture().get_image())
	panel.finish_chips[2].pressed.emit()
	waited = 0
	while tool.is_searching() and waited < 900:
		await host._frames(1)
		waited += 1
	await host._frames(8)
	await host._snap(device, "finish_wild")
	shots.append(host._sub.get_texture().get_image())
	print("finish %s: strip '%s' / '%s'" % [device, panel.strip.label, panel.strip.sub_label])
	# Gentle and Wild known to have no way here: greyed, with a sign and their words.
	tool._search_key = tool._track_key()
	tool._bar(TrackFinisher.Style.GENTLE, "not_found")
	tool._bar(TrackFinisher.Style.WILD, "wild_enough")
	panel.refresh()
	await host._frames(3)
	await host._snap(device, "finish_barred")
	shots.append(host._sub.get_texture().get_image())
	screen.tools.close_tool()
	await host._frames(3)
	# A track that runs out of room: the last piece comes off first.
	screen = await host._sandbox()
	park = screen.park
	var edge: Array = []
	for i: int in 12:
		edge.append("straight")
	ride = TrackFx.layout(park, park.world.width - 18, 30, clear_z(park), edge, false)
	if ride == null:
		print("PROBLEM %s finish: the edge coaster did not build" % device)
	else:
		screen.tools.edit_track(ride.id, false)
		await host._frames(4)
		tool = screen.tools.track
		panel = screen.track_panel
		panel.controls[&"context"].pressed.emit()
		waited = 0
		while tool.is_searching() and waited < 600:
			await host._frames(1)
			waited += 1
		await host._frames(8)
		await host._snap(device, "finish_takeoff")
		shots.append(host._sub.get_texture().get_image())
		print("finish %s: take off, strip '%s' / '%s'" % [device, panel.strip.label, panel.strip.sub_label])
		screen.tools.close_tool()
		await host._frames(3)
	save_sheet(shots, device, host, "finish_sheet", 2)


## The finish with the real finisher (no chips card, one style): the found
## route, one with pieces coming off first, and built and closed.
static func prepare_final(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ids: Array = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_medium_r"]
	# On the ground where the land is level, so the entrance has a place to go.
	var low: int = 99
	var high: int = 0
	for gx: int in range(26, 46):
		for gy: int in range(24, 40):
			low = mini(low, park.world.tile_low(Vector2i(gx, gy)))
			high = maxi(high, park.world.tile_low(Vector2i(gx, gy)))
	print("final %s: land %d to %d in the building area" % [device, low, high])
	var ride: Ride = TrackFx.layout(park, 30, 30, high, ids, false)
	if ride == null:
		print("PROBLEM %s final: the coaster did not build" % device)
		return
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	var tool: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	panel.controls[&"context"].pressed.emit()
	var waited: int = 0
	while tool.is_searching() and waited < 900:
		await host._frames(1)
		waited += 1
	await host._frames(12)
	print("final %s: chips visible %s, strip '%s' / '%s'" % [device, str(panel.finish_back.visible), panel.strip.label, panel.strip.sub_label])
	await host._snap(device, "final_finish")
	var build: UiButton = panel.controls[&"build"] as UiButton
	build.pressed.emit()
	await host._frames(20)
	print("final %s: built, strip '%s' / '%s', context '%s'" % [device, panel.strip.label, panel.strip.sub_label, (panel.controls[&"context"] as UiButton).label])
	var gate_tool: GateTool = tool.gates
	print("final %s: gates %s, pending %s, spots %d, readout ok %s line1 '%s', build disabled %s" % [device, str(gate_tool != null), str(gate_tool != null and gate_tool.pending()), gate_tool.spots.size() if gate_tool != null else -1, str(tool.readout().get("ok")), str(tool.readout().get("line1")), str(build.disabled)])
	await host._snap(device, "final_built")
	screen.tools.close_tool()
	await host._frames(3)
	screen = await host._sandbox()
	park = screen.park
	var edge: Array = []
	for i: int in 12:
		edge.append("straight")
	ride = TrackFx.layout(park, park.world.width - 18, 30, clear_z(park), edge, false)
	if ride == null:
		print("PROBLEM %s final: the edge coaster did not build" % device)
		return
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	tool = screen.tools.track
	panel = screen.track_panel
	panel.controls[&"context"].pressed.emit()
	waited = 0
	while tool.is_searching() and waited < 900:
		await host._frames(1)
		waited += 1
	await host._frames(12)
	print("final %s: take off, strip '%s' / '%s'" % [device, panel.strip.label, panel.strip.sub_label])
	await host._snap(device, "final_takeoff")
	screen.tools.close_tool()
	await host._frames(3)


## Connect for me with a hedge across the way: the card says what opens.
static func prepare_final_connect(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var w: World = park.world
	var v: Vector2i = World.DIRS[w.gate_dir]
	var ride_tile: Vector2i = w.gate_tile - v * 14
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", ride_tile.x, ride_tile.y, 0))
	if not placed.ok:
		print("PROBLEM %s final_connect: the carousel did not place: %s" % [device, placed.error])
		return
	var row_tile: Vector2i = w.gate_tile - v * 9
	var made: int = 0
	var failed: int = 0
	if v.x == 0:
		for x: int in w.width:
			var r: CommandResult = park.execute(WorldArea.scenery_place_edge("hedge", x, row_tile.y, 0))
			made += int(r.ok)
			failed += int(not r.ok)
	else:
		for y: int in w.height:
			var r2: CommandResult = park.execute(WorldArea.scenery_place_edge("hedge", row_tile.x, y, 1))
			made += int(r2.ok)
			failed += int(not r2.ok)
	print("final_connect %s: gate %s dir %d, hedge %d placed, %d refused" % [device, str(w.gate_tile), w.gate_dir, made, failed])
	screen._on_queue_offered(int(placed.data.get("id", 0)))
	await host._frames(10)
	await host._snap(device, "final_connect")


## A finisher that stands for a slow style that is not in the game yet: it takes
## a number of frames, then gives Simple's route as the style asked for, or as
## plain when it is told so.
class StyleStandIn:
	extends TrackFinisher
	static var frames: int = 90
	static var plain_now: bool = false
	var _born: int = 0
	var _real: TrackFinisher

	func _init(park_in: Park, id_in: int, wanted: int, which: int) -> void:
		super._init(park_in, id_in, wanted, which)
		_born = Engine.get_frames_drawn()
		_real = TrackFinisher.new(park_in, id_in, TrackFinisher.Style.SIMPLE, 0)

	func step(_budget: int = TrackFinisher.STEP) -> bool:
		if Engine.get_frames_drawn() - _born < frames:
			return false
		while not _real.step():
			pass
		route = _real.route
		take_off = _real.take_off
		guess = _real.guess
		adds = _real.adds
		plain = plain_now
		done = true
		return true

	func command() -> Dictionary:
		return _real.command()


## The finish styles: Simple found, Gentle (the real one) looked for and found,
## Wild (a stand in) looked for and found, and a Wild that found no room.
static func prepare_styles(screen: UiParkScreen, device: String, host: Object) -> void:
	var park: Park = screen.park
	var ids: Array = ["straight", "straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "slope_0_m1", "slope_m1_m1", "slope_m1_0", "straight", "curve_medium_r"]
	var low: int = 99
	var high: int = 0
	for gx: int in range(26, 46):
		for gy: int in range(24, 40):
			low = mini(low, park.world.tile_low(Vector2i(gx, gy)))
			high = maxi(high, park.world.tile_low(Vector2i(gx, gy)))
	var ride: Ride = TrackFx.layout(park, 30, 30, high, ids, false)
	if ride == null:
		print("PROBLEM %s styles: the coaster did not build" % device)
		return
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	var tool: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	var shots: Array[Image] = []
	# Wild is not in the game's list yet: the chip shows for the picture.
	ToolText.styles_stand_in = [0, 1, 2]
	panel.refresh()
	panel.controls[&"context"].pressed.emit()
	await _search_done(tool, host, 900)
	await host._frames(10)
	await _style_shot(device, "styles_1_simple", panel, host, shots)
	# Gentle, the real one: looked for, then found.
	panel.finish_chips[1].pressed.emit()
	await host._frames(3)
	await _style_shot(device, "styles_2_gentle_looking", panel, host, shots)
	await _search_done(tool, host, 1800)
	await host._frames(10)
	await _style_shot(device, "styles_3_gentle_found", panel, host, shots)
	# Wild, a stand in.
	tool.finisher_factory = func(p: Park, id: int, style: int, variant: int) -> TrackFinisher: return StyleStandIn.new(p, id, style, variant)
	StyleStandIn.plain_now = false
	panel.finish_chips[2].pressed.emit()
	await host._frames(5)
	await _style_shot(device, "styles_4_wild_looking", panel, host, shots)
	await _search_done(tool, host, 900)
	await host._frames(10)
	await _style_shot(device, "styles_5_wild_found", panel, host, shots)
	StyleStandIn.plain_now = true
	panel.finish_chips[2].pressed.emit()
	await _search_done(tool, host, 900)
	await host._frames(10)
	await _style_shot(device, "styles_6_wild_no_room", panel, host, shots)
	print("styles %s: no room, strip '%s' / '%s'" % [device, panel.strip.label, panel.strip.sub_label])
	tool.finisher_factory = Callable()
	ToolText.styles_stand_in = []
	save_sheet(shots, device, host, "styles_sheet", 2)
	screen.tools.close_tool()
	await host._frames(3)


static func _search_done(tool: TrackTool, host: Object, limit: int) -> void:
	var waited: int = 0
	while tool.is_searching() and waited < limit:
		await host._frames(1)
		waited += 1


static func _style_shot(device: String, name_text: String, panel: UiTrackPanel, host: Object, shots: Array[Image]) -> void:
	print("styles %s %s: strip '%s' / '%s', build '%s' %s, context '%s', words '%s'" % [device, name_text, panel.strip.label, panel.strip.sub_label, (panel.controls[&"build"] as UiButton).label, "off" if (panel.controls[&"build"] as UiButton).disabled else "on", (panel.controls[&"context"] as UiButton).label, panel.finish_words.text])
	await host._snap(device, name_text)
	shots.append(host._sub.get_texture().get_image())


const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")


## The coaster types the beginner rides are made of, as tests/track/beginner_eval.gd
## lists them.
static func beginner_types(lib: DefLibrary) -> Array:
	var types: Array = []
	for id: Variant in lib.rides.keys():
		var def: RideDef = lib.rides[id]
		if def == null or def.kind != "tracked" or def.category != "coaster" or def.track.has("modes") or not (def.track.get("families", []) as Array).has("station"):
			continue
		var fam: Array = def.track.get("families", [])
		if not fam.has("chain_lift") and not fam.has("launch"):
			continue
		types.append(str(id))
	types.sort()
	return types


## A beginner coaster of the track tests in the real builder, finished Simple,
## Gentle and Wild with the real finisher. Prints the seconds each wait took.
static func prepare_beginner(device: String, host: Object, n: int, shots: Array[Image]) -> void:
	var lib: DefLibrary = TrackFx.library()
	var types: Array = beginner_types(lib)
	var type: String = str(types[n % types.size()])
	var made: Dictionary = Beginner.make(n, type)
	if not made.has("ride"):
		print("PROBLEM %s beginner %d: %s" % [device, n, str(made)])
		return
	var shell: Node = host._shell
	if shell.park_screen != null and is_instance_valid(shell.park_screen):
		await host._clear_park_layers(shell.park_screen)
	shell._free_park()
	await host._frames(3)
	var screen: UiParkScreen = UiParkScreen.new()
	shell._enter_park(screen)
	var problem: String = screen.start_loaded_park(lib, made["park"], shell.audio)
	if not problem.is_empty():
		print("PROBLEM %s beginner %d: %s" % [device, n, problem])
		return
	screen.set_speed(0)
	var ride: Ride = made["ride"]
	var spot: Vector3 = Vector3(80.0 * World.TILE + 2.0, 0.0, 80.0 * World.TILE + 2.0)
	spot.y = screen.park.world.ground_at(spot.x, spot.z)
	screen.view.camera().focus_on(spot, true)
	await host._frames(6)
	screen.tools.edit_track(ride.id, false)
	await host._frames(4)
	var tool: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	var tag: String = "%d_%s" % [n, type.get_slice("_", 0)]
	print("beginner %s %s: %d pieces, %s" % [device, tag, ride.track.segments.size(), str(made.get("shape", ""))])
	panel.controls[&"context"].pressed.emit()
	var t0: int = Time.get_ticks_msec()
	await _search_done(tool, host, 3000)
	var simple_ms: int = Time.get_ticks_msec() - t0
	await host._frames(10)
	await _style_shot(device, "wild_%s_1_simple" % tag, panel, host, shots)
	print("beginner %s %s: simple took %.1f s" % [device, tag, float(simple_ms) / 1000.0])
	for style: int in [1, 2]:
		panel.finish_chips[style].pressed.emit()
		await host._frames(2)
		if style == 2:
			await _style_shot(device, "wild_%s_looking" % tag, panel, host, shots)
		t0 = Time.get_ticks_msec()
		await _search_done(tool, host, 20000)
		var ms: int = Time.get_ticks_msec() - t0
		await host._frames(10)
		print("beginner %s %s: %s took %.1f s (found %s, plain %s)" % [device, tag, ["simple", "gentle", "wild"][style], float(ms) / 1000.0, str(tool.finish_state()["found"]), str(tool.finish_state()["plain"])])
		await _style_shot(device, "wild_%s_%d_%s" % [tag, style + 1, ["simple", "gentle", "wild"][style]], panel, host, shots)
		print("beginner %s %s: %s framed at zoom %.2f" % [device, tag, ["simple", "gentle", "wild"][style], screen.view.camera().zoom_dp])
		if style == 2:
			await _frame_cost(device, tag, screen, host)
	screen.tools.close_tool()
	await host._frames(3)


## The average frame time over 40 frames at the zoom the finish is framed at, and
## at the pinch's own lowest zoom (6), same view.
static func _frame_cost(device: String, tag: String, screen: UiParkScreen, host: Object) -> void:
	var cam: CameraRig = screen.view.camera()
	var low: float = cam.zoom_dp
	var at_low: float = await _avg_frame_ms(host)
	cam.set_zoom(CameraRig.ZOOM_MIN)
	await host._frames(4)
	var at_min: float = await _avg_frame_ms(host)
	cam.set_zoom(low, CameraRig.ZOOM_FLOOR)
	await host._frames(4)
	print("beginner %s %s: frame %.1f ms at zoom %.2f, %.1f ms at zoom 6" % [device, tag, at_low, low, at_min])


static func _avg_frame_ms(host: Object) -> float:
	var t0: int = Time.get_ticks_usec()
	await host._frames(40)
	return float(Time.get_ticks_usec() - t0) / 40000.0
