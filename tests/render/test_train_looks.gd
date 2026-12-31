# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Track and train looks: every look builds, cars stay inside their triangle
## budget, hanging types hang, and supports step around what is built below.

const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func test_every_train_look_builds_inside_its_budget() -> void:
	for train: String in Looks.TRAIN_LOOKS:
		var look: Dictionary = Looks.resolve_params({"train_look": train})
		assert_eq(str(look["train"]), train, "%s resolves to itself" % train)
		for part: int in [TrainCars.FRONT, TrainCars.MIDDLE, TrainCars.REAR]:
			var r: Dictionary = TrainCars.build(look, part, 4)
			var tris: int = int(r["triangles"])
			assert_true(tris > 20, "%s part %d has a body: %d" % [train, part, tris])
			assert_true(tris < 2600, "%s part %d under budget: %d" % [train, part, tris])
		assert_false(TrainCars.seat_list(train, 4).is_empty(), "%s has seats" % train)


func test_unknown_looks_fall_back() -> void:
	var look: Dictionary = Looks.resolve_params({"track_look": "nope", "train_look": "nope", "colors": ["nope"]})
	assert_eq(str(look["track"]), Looks.TRACK_LOOKS[0])
	assert_eq(str(look["train"]), "sleek")


func test_hanging_types_hang_and_others_do_not() -> void:
	var lib: DefLibrary = Fx.library()
	var inv: Dictionary = Looks.resolve(lib.ride("inverted_coaster"))
	assert_true(bool(inv["hang"]))
	assert_eq(float(inv["raise"]), 4.0)
	var loop: Dictionary = Looks.resolve(lib.ride("looping_coaster"))
	assert_false(bool(loop["hang"]))
	# A def that does not hang never gets a hanging train, whatever it names.
	var d: RideDef = lib.ride("looping_coaster")
	var copy: Dictionary = d.model_params.duplicate()
	copy["train_look"] = "suspended"
	assert_false(bool(Looks.resolve_params(copy, 0)["hang"]))
	# The monorail swaps for its hanging twin on a type that hangs.
	assert_eq(str(Looks.resolve_params({"train_look": "monorail"}, 1)["train"]), "monorail_hung")
	assert_eq(str(Looks.resolve_params({"train_look": "monorail_hung"}, 0)["train"]), "monorail")


func test_hanging_cars_hang_below_the_rail() -> void:
	var rail: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 4.0, 0.0))
	var hung: Transform3D = TrackView.car_frame(rail, "inverted")
	var sitting: Transform3D = TrackView.car_frame(rail, "sleek")
	assert_true(hung.origin.y < 1.5, "inverted car hangs near the platform: %.2f" % hung.origin.y)
	assert_true(sitting.origin.y > 4.0, "a sitting car rides over the rail")
	# Seats, and so riders' feet, stay over the platform 4 m under the rail.
	for s: Transform3D in TrainCars.seat_list("inverted", 4):
		assert_true((hung * s).origin.y > 0.9, "seat over the platform")


func test_every_track_look_builds_a_segment_and_station() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_0", "curve_medium_r"], false)
	assert_not_null(r)
	if r == null:
		return
	for track: String in Looks.TRACK_LOOKS:
		var look: Dictionary = Looks.resolve_params({"track_look": track})
		var tris: int = 0
		var station: int = 0
		for seg: TrackSegment in r.track.segments:
			var kits: Array = TrackLooks.build_segment(seg, look, p.world)
			var n: int = (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
			if seg.flags & TrackSegment.FLAG_STATION:
				station += n
			else:
				tris += n
		assert_true(tris > 100, "%s draws track: %d" % [track, tris])
		assert_true(station > 200, "%s draws a station: %d" % [track, station])
		var far: MeshKit = MeshKit.new()
		Station.build_far(far, r.track.segments[0], look, p.world)
		assert_true(far.tri_count() > 0 and far.tri_count() < 120, "%s far station is cheap: %d" % [track, far.tri_count()])


func test_supports_step_around_track_below() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "straight"], false)
	assert_not_null(r)
	if r == null:
		return
	var seg: TrackSegment = r.track.segments[r.track.segments.size() - 1]
	var f: Transform3D = seg.frame_at(seg.length * 0.5)
	var tile: Vector2i = Vector2i(floori(f.origin.x / World.TILE), floori(f.origin.z / World.TILE))
	assert_true(TrackLooks._under_clear(p.world, f.origin, 0.0, f.origin.y), "nothing under the high track yet")
	p.world.add_element(tile, World.EL_PATH, 999, 0, 3)
	assert_false(TrackLooks._under_clear(p.world, f.origin, 0.0, f.origin.y), "a path under it blocks a column there")


const Station = preload("res://src/models/trains/station_house.gd")
const TrackView = preload("res://src/render/track_view.gd")


func test_water_rides_splash_at_the_foot_of_a_drop() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "straight", "straight"], false)
	assert_not_null(r)
	if r == null:
		return
	var log_look: Dictionary = Looks.resolve_params({"track_look": "log_channel", "train_look": "log"})
	var points: PackedFloat32Array = TrackView._splash_points(r.track, log_look)
	assert_eq(points.size(), 1, "one splash at the foot of the drop")
	var dry: Dictionary = Looks.resolve_params({"track_look": "steel_tube", "train_look": "sleek"})
	assert_true(TrackView._splash_points(r.track, dry).is_empty(), "coasters do not splash")


func test_far_zoom_swaps_stations_for_a_simple_house() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_0"])
	assert_not_null(r)
	if r == null:
		return
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	view.camera().zoom_dp = 24.0
	view.update_view(0.5, [], 1.0 / 60.0)
	var v: Variant = view.tracks._rides.get(r.id)
	assert_not_null(v)
	if v != null:
		assert_true(v.station.visible and not v.station_far.visible, "near: the full station")
		assert_not_null(v.station_far.mesh, "a far station is built")
		view.camera().zoom_dp = 7.0
		view.update_view(0.5, [], 1.0 / 60.0)
		assert_true(v.station_far.visible and not v.station.visible, "far: the simple house")
	view.queue_free()
	view.free()


func test_bold_track_is_cheaper_and_shows_by_zoom() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m1", "slope_m1_0"])
	assert_not_null(r)
	if r == null:
		return
	var look: Dictionary = Looks.resolve(r.def)
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			continue
		var kits: Array = TrackLooks.build_segment(seg, look, p.world)
		var full: int = (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
		var mid: int = TrackFar.build(seg, look, p.world, TrackFar.MID).tri_count()
		var far: int = TrackFar.build(seg, look, p.world, TrackFar.FAR).tri_count()
		assert_true(mid > 0 and mid * 2 < full, "%s: middle %d against full %d" % [seg.piece, mid, full])
		assert_true(far > 0 and far <= mid, "%s: far %d against middle %d" % [seg.piece, far, mid])
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	var v: Variant = null
	for z: float in [48.0, 20.0, 7.0]:
		view.camera().zoom_dp = z
		view.update_view(0.5, [], 1.0 / 60.0)
		v = view.tracks._rides.get(r.id)
		if v == null:
			break
		var level: int = 0 if z >= TrackView.MID_ZOOM else (TrackFar.MID if z >= TrackView.FAR_ZOOM else TrackFar.FAR)
		assert_eq(v.solid.visible, level == 0, "full track at zoom %d" % int(z))
		assert_eq(v.mid.visible, level == TrackFar.MID, "middle track at zoom %d" % int(z))
		assert_eq(v.far.visible, level == TrackFar.FAR, "far track at zoom %d" % int(z))
	assert_not_null(v)
	view.queue_free()
	view.free()


func test_supports_rebuild_when_the_ground_under_them_moves() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift", "straight", "straight", "slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"])
	assert_not_null(r)
	if r == null:
		return
	var view: ParkView = ParkView.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(view)
	view.show_park(p)
	view.update_view(0.5, [], 1.0 / 60.0)
	var v: Variant = view.tracks._rides.get(r.id)
	assert_not_null(v)
	if v != null:
		var before: PackedStringArray = v.seg_keys.duplicate()
		# Raise a corner under the high straight.
		var seg: TrackSegment = r.track.segments[r.track.segments.size() - 6]
		var o: Vector3 = seg.frame_at(seg.length * 0.5).origin
		var cx: int = roundi(o.x / World.TILE)
		var cy: int = roundi(o.z / World.TILE)
		p.world.set_corner(cx, cy, p.world.corner(cx, cy) + 2)
		view.update_view(0.5, [], 1.0 / 60.0)
		# Built over the next frames; finish_now() does it at once.
		view.tracks.finish_now()
		assert_ne(v.seg_keys, before, "segments over the new ground are rebuilt")
	view.queue_free()
	view.free()


const TrackFar = preload("res://src/models/trains/track_far.gd")


## A pack look that draws its own bold track (pack_l.gd build_far) gets it
## at middle and far zoom, under a third of its full track; the shared bold
## track is what it would get without it.
func test_a_pack_look_draws_its_own_bold_track() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 20, 0, ["slope_0_1:lift", "slope_1_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_m1", "slope_m1_0"])
	assert_not_null(r)
	if r == null:
		return
	var look: Dictionary = Looks.resolve_params({"track_look": "pipeline_rings"})
	assert_eq(str(look["track"]), "pipeline_rings", "the pack look resolves")
	var seg: TrackSegment = r.track.segments[2]
	var shared: Dictionary = look.duplicate()
	shared["track"] = "steel_tube"
	var kits: Array = TrackLooks.build_segment(seg, look, p.world)
	var full: int = (kits[0] as MeshKit).tri_count() + (kits[1] as MeshKit).tri_count()
	for level: int in [TrackFar.MID, TrackFar.FAR]:
		var own: MeshKit = TrackFar.build(seg, look, p.world, level)
		var plain: MeshKit = TrackFar.build(seg, shared, p.world, level)
		assert_true(own.tri_count() > 0, "level %d draws" % level)
		assert_ne(own.verts, plain.verts, "level %d is the pack's own" % level)
		assert_true(own.tri_count() * 3 < full, "level %d: %d against full %d" % [level, own.tri_count(), full])


const Styles = preload("res://src/models/trains/station_styles.gd")
const HALL_LAYOUT: Array = ["slope_0_1:lift", "slope_1_0:lift", "slope_0_m1", "slope_m1_0", "curve_medium_r"]


## The first pieces of a ready design's front, as a layout.
func _design_front(design_id: String, count: int) -> Array:
	if design_id == "oval":
		# The studio's oval for track types with no design (track:<type id>).
		return ["straight", "straight", "curve_small_r", "curve_small_r", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "straight", "curve_small_r", "curve_small_r"]
	var text: String = FileAccess.get_file_as_string("res://data/designs/%s.json" % design_id)
	var data: Variant = JSON.parse_string(text)
	assert_true(data is Dictionary, design_id)
	var out: Array = []
	if data is Dictionary:
		var front: Array = (data as Dictionary).get("front", [])
		for i: int in mini(count, front.size()):
			out.append(str(front[i]))
	return out


## One tile of a ride's station: the triangles of its solid and plain kits.
func _station_tile(def_id: String, design_id: String = "") -> Dictionary:
	var p: Park = Fx.park(64)
	var layout: Array = HALL_LAYOUT.duplicate()
	if design_id != "":
		layout = _design_front(design_id, 8)
	if def_id == "soapbox_derby":
		layout[4] = "curve_small_r"
	var r: Ride = Fx.layout(p, 24 if design_id != "" else 10, 30 if design_id != "" else 20, 0, layout, false, true, def_id)
	assert_not_null(r, def_id)
	if r == null:
		return {}
	var look: Dictionary = Looks.resolve(Fx.library().ride(def_id))
	var run: Array[TrackSegment] = []
	var tile: int = 0
	var far: int = 0
	for seg: TrackSegment in r.track.segments:
		if seg.flags & TrackSegment.FLAG_STATION:
			run.append(seg)
			var a: MeshKit = MeshKit.new()
			var b: MeshKit = MeshKit.new()
			Station.build(a, b, seg, look, p.world)
			tile += a.tri_count() + b.tri_count()
			var f: MeshKit = MeshKit.new()
			Station.build_far(f, seg, look, p.world)
			far += f.tri_count()
	var n: int = maxi(1, run.size())
	var once_a: MeshKit = MeshKit.new()
	var once_b: MeshKit = MeshKit.new()
	var idles: Array = []
	Station.build_once(once_a, once_b, run, look, p.world, idles)
	var sign_far: MeshKit = MeshKit.new()
	Station.build_far_sign(sign_far, run, look, p.world)
	return {"look": look, "tile": tile / n, "far": far / n, "once": once_a.tri_count() + once_b.tri_count(), "idles": idles, "sign_far": sign_far.tri_count()}


## The station styles draw what the hall draws or less, keep the platform
## the same, and give each station one idle that stands still with reduced
## motion. A look with no style keeps the striped hall.
func test_station_styles_stay_in_budget_and_idle() -> void:
	var hall: Dictionary = _station_tile("junior_coaster")
	assert_eq(Styles.of(hall["look"] as Dictionary), "", "the striped hall stays for a look with no style")
	var hall_total: int = int(hall["tile"]) + int(hall["once"])
	for row: Array in [["toboggan_run", "cabin"], ["mine_train", "cabin"], ["wooden_coaster", "cabin"], ["sidecar_coaster", "garage"], ["soapbox_derby", "garage"], ["somersault_coaster", "terminal", "somersault_coaster_cartwheel_hop"], ["trapdoor_coaster", "terminal", "trapdoor_coaster_trapdoor_tumble"], ["hyper_coaster", "terminal", "hyper_coaster_cloud_nine_express"], ["water_coaster", "boathouse", "water_coaster_rain_barrel_run"], ["swing_boats", "boathouse", "swing_boats_cradle_row"], ["launched_coaster", "hangar", "launched_coaster_comet_catapult"], ["flying_coaster", "hangar", "flying_coaster_skylark"], ["backwards_coaster", "hangar", "backwards_coaster_moonwalk_loop"], ["outrider_coaster", "hangar", "outrider_coaster_wingtip"], ["treetop_cycles", "treehouse", "treetop_cycles_nest_tour"], ["inverted_coaster", "treehouse", "inverted_coaster_night_owl"], ["suspended_coaster", "treehouse", "suspended_coaster_weathervane"], ["bobsled_coaster", "skilodge", "bobsled_coaster_frost_flume"], ["storm_launch", "terminal", "oval"], ["super_hybrid", "ironworks", "oval"], ["cloud_coaster", "terminal", "cloud_coaster_anvil_top"], ["giga_coaster", "terminal", "giga_coaster_highline_run"], ["mini_railway", "country", "oval"], ["monorail", "country", "oval"]]:
		var d: Dictionary = _station_tile(str(row[0]), str(row[2]) if row.size() > 2 else "")
		if d.is_empty():
			continue
		assert_eq(Styles.of(d["look"] as Dictionary), str(row[1]), str(row[0]))
		# The same ride drawn as the striped hall is the yardstick.
		Styles.hall_only = true
		var own: Dictionary = _station_tile(str(row[0]), str(row[2]) if row.size() > 2 else "")
		Styles.hall_only = false
		if not own.is_empty():
			hall = own
			hall_total = int(own["tile"]) + int(own["once"])
		assert_true(int(d["tile"]) <= int(int(hall["tile"]) * 1.2), "%s tile %d against the hall %d" % [row[0], d["tile"], hall["tile"]])
		assert_true(int(d["tile"]) + int(d["once"]) <= int(hall_total * 1.3), "%s tile and once %d against the hall %d" % [row[0], int(d["tile"]) + int(d["once"]), hall_total])
		assert_true(int(d["far"]) > 0 and int(d["far"]) < 120, "%s far tile %d" % [row[0], d["far"]])
		assert_true(int(d["sign_far"]) > 0, "%s has a far sign" % row[0])
		var idles: Array = d["idles"]
		assert_eq(idles.size(), 1, "%s has one idle" % row[0])
		for idle: Dictionary in idles:
			assert_true(["swing", "turn", "clock", "smoke"].has(str(idle["kind"])), "a known idle kind")
			assert_true((idle["kit"] as MeshKit).tri_count() > 8, "the idle has a body")
			var still: Transform3D = Styles.motion(str(idle["kind"]), 3.7, 0.0)
			assert_true(still.is_equal_approx(Transform3D.IDENTITY), "reduced motion stands still")
			var moving: Transform3D = Styles.motion(str(idle["kind"]), 3.7, 1.0)
			assert_false(moving.is_equal_approx(Transform3D.IDENTITY), "it moves otherwise")


## Every idle kind moves between two moments a second apart, and stands still
## with reduced motion.
func test_idle_motion_differs_a_second_apart() -> void:
	for kind: String in ["swing", "turn", "clock", "smoke"]:
		var a: Transform3D = Styles.motion(kind, 10.0, 1.0)
		var b: Transform3D = Styles.motion(kind, 11.0, 1.0)
		assert_false(a.is_equal_approx(b), "%s moves in a second" % kind)
		assert_true(Styles.motion(kind, 10.0, 0.0).is_equal_approx(Styles.motion(kind, 11.0, 0.0)), "%s is still when reduced" % kind)


const Facade = preload("res://src/models/trains/station_facade.gd")


## Every theme's station front draws something and stays under its limit.
func test_station_facades_stay_under_the_limit() -> void:
	var look: Dictionary = Looks.resolve(Fx.library().ride("junior_coaster"))
	for theme: String in Facade.THEMES:
		var a: MeshKit = MeshKit.new()
		var b: MeshKit = MeshKit.new()
		Facade.build(a, b, theme, Transform3D.IDENTITY, look, {"eave": 4.2, "ridge": 5.0})
		var n: int = a.tri_count() + b.tri_count()
		assert_true(n > 400, "%s facade draws something: %d" % [theme, n])
		assert_true(n <= Facade.LIMIT, "%s facade is %d triangles, the limit is %d" % [theme, n, Facade.LIMIT])


## The front slides along the station to three free tiles, accepts a gate under
## a wing tip, and goes tight when nothing else is left.
func test_station_front_slides_off_gates() -> void:
	var none: Array[int] = []
	assert_eq(Facade.slide(6, none)["c"], 3, "no gate: the middle")
	var mid: Array[int] = [3]
	var a: Dictionary = Facade.slide(6, mid)
	assert_true(bool(a["free"]) and int(a["c"]) != 3 and absi(int(a["c"]) - 3) >= 2, "a gate in the middle: slides clear of it, %s" % str(a))
	var tip: Array[int] = [2, 4, 1]
	var b: Dictionary = Facade.slide(6, tip)
	assert_true(bool(b["free"]), "a gate under a wing tip is accepted")
	var full: Array[int] = [0, 1, 2, 3, 4, 5]
	assert_false(bool(Facade.slide(6, full)["free"]), "no place: tight")
	var short: Array[int] = [1]
	assert_false(bool(Facade.slide(3, short)["free"]) and int(Facade.slide(3, short)["c"]) == 1, "a short station with a gate in the middle is tight")
