# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Transport rides with more than one station: the gate step goes through the
## stations one by one, Connect for me joins each, and the ride panel lists
## them and says which one lacks a gate or a path (DESIGN 9.5).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
## A railway with a second station: out from the first, a U turn, a platform.
const RAILWAY: Array = ["straight", "straight", "curve_large_r", "curve_large_r", "platform", "platform", "platform", "platform", "platform"]

var park: Park
var rig: Variant
var ride: Ride


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _railway() -> bool:
	park = Fx.park(96)
	ride = Fx.layout(park, 20, 40, 0, RAILWAY, true, true, "mini_railway")
	if ride == null:
		fail("the railway was not built")
		return false
	rig = Rig.new(park)
	return true


func test_the_gate_step_goes_station_by_station() -> void:
	if not _railway():
		return
	var host: ToolHost = rig.host
	host.start_gates(ride.id)
	var tool: GateTool = host.gates
	var seen: PackedStringArray = PackedStringArray()
	for step: int in 4:
		assert_true(tool.pending(), "step %d" % step)
		seen.append("%d %s" % [tool.station, tool.which])
		assert_true(tool.station_words().begins_with("Station %d of 2." % (tool.station + 1)), tool.station_words())
		assert_true(str(tool.info()["text"]).begins_with("Station %d of 2." % (tool.station + 1)), str(tool.info()["text"]))
		tool.confirm()
	assert_eq(seen, PackedStringArray(["0 entrance", "0 exit", "1 entrance", "1 exit"]))
	assert_false(tool.pending(), "every gate is placed")
	assert_true(ride.platforms.size() == 1 and ride.platforms[0].entrance.x >= 0 and ride.platforms[0].exit.x >= 0, "station 1 has its own gates")
	assert_true(ride.entrance.x >= 0 and ride.exit.x >= 0)


func test_a_single_station_ride_says_nothing_about_stations() -> void:
	park = Fx.park(64)
	var id: int = Fx.start(park, 10, 30, 0, 1, 6, "looping_coaster")
	ride = park.rides.ride(id)
	rig = Rig.new(park)
	var host: ToolHost = rig.host
	host.start_gates(id)
	assert_eq(host.gates.station_words(), "")
	assert_false(str(host.gates.info()["text"]).begins_with("Station"))
	assert_eq(RideLink.station_count(ride), 1)


func test_each_station_is_joined_on_its_own() -> void:
	if not _railway():
		return
	var host: ToolHost = rig.host
	host.start_gates(ride.id)
	for step: int in 4:
		host.gates.confirm()
	host.close_tool()
	var first: Dictionary = RideLink.first_problem(park, ride)
	assert_eq(int(first["station"]), 0, "the first station comes first")
	assert_eq(RideLink.problem(park, ride, 1), "entrance_not_connected")
	# A path across the way out of each station, for the plans to reach.
	for s: int in 2:
		var g: Dictionary = RideLink.gates_of(ride, s)
		var out: Vector2i = World.DIRS[int(g["entrance_dir"])]
		var side: Vector2i = Vector2i(out.y, out.x)
		var laid: int = 0
		for k: int in range(-6, 7):
			var t: Vector2i = (g["entrance"] as Vector2i) + out * 4 + side * k
			if park.execute(WorldArea.path_place([[t.x, t.y, 0, -1]], PathNode.KIND_PATH, "paved")).ok:
				laid += 1
		assert_true(laid >= 6, "a path for station %d (%d tiles)" % [s, laid])
	var made: Dictionary = RideLink.plan(park, ride.id)
	assert_eq(int(made["station"]), 0)
	var why: String = host.connect_ride(ride.id)
	assert_eq(why, "", "both stations joined: %s" % why)
	assert_eq(RideLink.problem(park, ride), "", "no station is left")
	assert_eq(RideLink.problem(park, ride, 1), "")


func test_the_ride_panel_lists_the_stations_and_what_each_lacks() -> void:
	if not _railway():
		return
	var host: ToolHost = rig.host
	# Station 0 has both gates, station 1 has none.
	var tiles: Array[Vector2i] = ride.track.station_tiles(0)
	var candidates: Array = GateTool.candidates(park, ride, 0)
	var placed: int = 0
	for which: String in ["entrance", "exit"]:
		for cand: Array in candidates:
			var t: Vector2i = cand[0]
			if park.execute(RideArea.ride_gate(ride.id, which, t.x, t.y, int(cand[1]))).ok:
				placed += 1
				break
	assert_eq(placed, 2, "station 0 has its gates")
	assert_false(tiles.is_empty())
	var panel: UiRidePanel = UiRidePanel.new(ride.id, park, host)
	panel.refresh()
	var lines: PackedStringArray = PackedStringArray()
	for label: Label in _labels(panel._stations_box):
		lines.append(label.text)
	assert_eq(lines.size(), 2, str(lines))
	assert_true(lines[0].begins_with("Station 1:"), lines[0])
	assert_true(lines[1].begins_with("Station 2: needs an entrance and an exit"), lines[1])
	assert_true(panel._place_gates.visible, "a button to place them")
	panel.free()
	# A ride with one station shows no list.
	var one: int = Fx.start(park, 10, 80, 0, 1, 6, "mini_railway")
	var single: UiRidePanel = UiRidePanel.new(one, park, host)
	single.refresh()
	assert_false(single._stations_box.visible)
	single.free()


func test_transport_names_its_waits_and_karts_race_laps() -> void:
	park = Fx.park(96)
	rig = Rig.new(park)
	var rail: int = Fx.start(park, 10, 30, 0, 1, 6, "mini_railway")
	var kart: int = Fx.start(park, 10, 60, 0, 1, 6, "go_karts")
	var coaster: int = Fx.start(park, 10, 80, 0, 1, 6, "looping_coaster")
	var rail_panel: UiRidePanel = UiRidePanel.new(rail, park, rig.host)
	var kart_panel: UiRidePanel = UiRidePanel.new(kart, park, rig.host)
	var coaster_panel: UiRidePanel = UiRidePanel.new(coaster, park, rig.host)
	assert_eq(rail_panel._min_label.text, "Wait at stations")
	assert_eq(coaster_panel._min_label.text, "Shortest wait")
	assert_null(rail_panel._op_laps, "a railway has no laps control")
	assert_null(coaster_panel._op_laps)
	assert_not_null(kart_panel._op_laps)
	assert_eq(kart_panel._op_laps.maximum, 8)
	assert_eq(kart_panel._op_laps.minimum, 1)
	kart_panel._op_laps._plus.pressed.emit()
	assert_eq(park.rides.ride(kart).laps, kart_panel._op_laps.value)
	for panel: UiRidePanel in [rail_panel, kart_panel, coaster_panel]:
		panel.free()


func test_the_ride_panel_shows_the_theme_and_the_photo_booth_link() -> void:
	park = Fx.park(64)
	rig = Rig.new(park)
	var id: int = Fx.start(park, 10, 30, 0, 1, 6, "looping_coaster")
	ride = park.rides.ride(id)
	ride.excitement = 500
	ride.intensity = 400
	ride.nausea = 200
	ride.bonus = 45
	ride.bonus_parts = PackedInt32Array([30, 0, 0, 15])
	ride.bonus_theme = "pirate"
	var panel: UiRidePanel = UiRidePanel.new(id, park, rig.host)
	panel.refresh()
	assert_true(panel._bonus_note.text.contains("add 0.45"), panel._bonus_note.text)
	assert_true(panel._theme_note.text.begins_with("Themed: Pirate cove"), panel._theme_note.text)
	ride.bonus_theme = ""
	panel.refresh()
	assert_true(panel._theme_note.text.begins_with("Not themed"), panel._theme_note.text)
	assert_false(panel._photo_note.visible, "no photo piece, no photo line")
	# A photo piece with no booth says what to build.
	ride.track.segments[0].flags |= TrackSegment.FLAG_PHOTO
	ride.exit = Vector2i(12, 29)
	panel.refresh()
	assert_true(panel._photo_note.visible)
	assert_true(panel._photo_note.text.contains("no photo booth"), panel._photo_note.text)
	assert_false(panel._photo_button.visible)
	panel.free()


func _labels(root: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child: Node in root.get_children():
		if child is Label:
			out.append(child)
		out.append_array(_labels(child))
	return out
