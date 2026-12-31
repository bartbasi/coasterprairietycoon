# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the finish (TrackFinisher) from one unfinished coaster: the
## coaster as the player left it, then each style and variant finished,
## tested, and its trains out with riders, from the game's camera angle.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/track/finish_capture.gd -- out=<folder>
## Optional after "--": styles=simple,gentle,wild (the styles to shoot,
## simple alone by default; close is the way home Close circuit finds, as
## the track tool ran it before the finish, to compare), variants=3 (how
## many of Gentle and Wild), types=junior_coaster,looping_coaster (the
## coaster types, each with the same unfinished layout; the looping coaster
## alone by default), out=<folder> (a full path; the app's own
## user://finish/ by default), layout=open (four straights out of the
## station on open land, as the finish tests have it, in place of the
## unfinished coaster below), beginner=3,17 (the beginner coasters of
## tests/track/beginner_eval.gd by their numbers, each of its own type, in
## place of the unfinished coaster and of types).
## PNGs: <type>_before.png, <type>_simple.png, <type>_gentle_<v>.png,
## <type>_wild_<v>.png, <type>_close.png, and sheet.png with a row a type.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Beginner: GDScript = preload("res://tests/track/beginner_rides.gd")
const OUT: String = "user://finish/"
const MAP: int = 96
const BASE: int = 2
## The station's first tile, heading east.
const AT: Vector2i = Vector2i(36, 48)
const CELL: Vector2i = Vector2i(640, 400)
## The unfinished coaster: a climb with the chain on its first two pieces
## only (a common slip), a drop, a turn, a small hill and another turn, so
## it stops heading away from home.
const HALF: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1", "slope_1_1", "slope_1_0", "straight",
	"slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0", "curve_medium_r", "straight",
	"slope_0_1", "slope_1_0", "slope_0_m1", "slope_m1_0", "curve_medium_r"]

var out_dir: String = OUT
var view: ParkView
var park: Park
var args: Dictionary = {}
var label: Label
var shots: PackedStringArray = PackedStringArray()
## The coaster type being shot, and the shots of each type.
var _type: String = "looping_coaster"
var _per_type: int = 0
## The beginner coaster being shot (beginner=...), -1 for none.
var _seed: int = -1
var _cam: Camera3D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.split("=")
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("out"):
		out_dir = str(args["out"]).trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	RenderingServer.directional_shadow_atlas_set_size(4096, true)
	_run.call_deferred()


func _run() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	root.add_child(layer)
	label = Label.new()
	label.position = Vector2(16, 12)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.05, 0.05, 0.08))
	label.add_theme_color_override("font_outline_color", Color(1, 1, 1))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	if args.has("beginner"):
		var all: Array = _beginner_types()
		for n: String in str(args["beginner"]).split(",", false):
			_seed = int(n)
			_type = str(all[_seed % all.size()])
			var was: int = shots.size()
			await _shoot_type()
			_per_type = maxi(_per_type, shots.size() - was)
		label.text = ""
		_sheet()
		quit(0)
		return
	var types: PackedStringArray = str(args.get("types", "looping_coaster")).split(",", false)
	for type: String in types:
		_type = type
		var before: int = shots.size()
		await _shoot_type()
		_per_type = maxi(_per_type, shots.size() - before)
	label.text = ""
	_sheet()
	quit(0)


## Every shot of one coaster type (_type), named after it.
func _shoot_type() -> void:
	var r: Ride = _half()
	if r == null:
		return
	var short: String = _type.trim_suffix("_coaster")
	if _seed >= 0:
		short = "%d_%s" % [_seed, short]
	label.text = "%s, as the player left it: %d pieces" % [short.capitalize(), r.track.front_count]
	await _show(r)
	await _overview(r)
	await _shoot(short + "_before")
	var styles: PackedStringArray = str(args.get("styles", "simple")).split(",", false)
	var variants: int = clampi(int(str(args.get("variants", "3"))), 1, 6)
	var names: Dictionary = {"simple": TrackFinisher.Style.SIMPLE, "gentle": TrackFinisher.Style.GENTLE, "wild": TrackFinisher.Style.WILD}
	for name: String in styles:
		if name == "close":
			var said: String = _closed()
			if said != "":
				label.text = "Close circuit, as before the finish\n" + said
				var closed: Ride = park.rides.ride(r.id)
				await _show(closed)
				await _overview(closed)
				await _shoot(short + "_close")
			continue
		if not names.has(name):
			continue
		for v: int in (1 if name == "simple" else variants):
			var shot: String = name if name == "simple" else "%s_%d" % [name, v + 1]
			var words: String = _finished(int(names[name]), v)
			if words == "":
				continue
			label.text = "%s, %s\n%s" % [short.capitalize(), shot.capitalize(), words]
			var ride: Ride = park.rides.ride(r.id)
			await _show(ride)
			await _overview(ride)
			await _shoot(short + "_" + shot)


## The coaster types of the beginner set, as beginner_eval.gd lists them.
static func _beginner_types() -> Array:
	var lib: Variant = Fx.library()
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


## A fresh field with the unfinished coaster on it. Null when a piece is
## refused.
func _half() -> Ride:
	if _seed >= 0:
		var made: Dictionary = Beginner.make(_seed, _type)
		if not made.has("ride"):
			print("CAP beginner %d: %s" % [_seed, made])
			return null
		park = made["park"]
		return made["ride"]
	park = Fx.park(MAP, BASE)
	var id: int = Fx.start(park, AT.x, AT.y, BASE, 1, 6, _type)
	if id == 0:
		print("CAP the station is refused")
		return null
	var pieces: Array = Fx.times("straight", 4) if str(args.get("layout", "")) == "open" else HALF
	return Fx.layout_more(park, park.rides.ride(id), pieces)


## The unfinished coaster on a fresh field closed by Close circuit's search
## (TrackCloser) with nothing else put in. Returns words for the label, ""
## when it finds no way.
func _closed() -> String:
	var r: Ride = _half()
	if r == null:
		return ""
	var c: TrackCloser = TrackCloser.new(park, r.id)
	var way: PackedStringArray = c.run_all()
	if way.is_empty() or not park.execute(TrackBuilder.route_command(park, r.id, way)).ok:
		print("CAP close: no way, %s" % c.why)
		return ""
	var turns: Vector4i = TrackFinisher.shape_of(way)
	print("CAP close: %s" % " ".join(way))
	return "%d built: %d curves, %d turns the other way, %d climbing pieces" % [way.size(), turns.x, turns.y, turns.w]


## Finishes the unfinished coaster on a fresh field in a style and variant,
## tests it and seats riders. Returns words for the label, "" when the
## finish fails.
func _finished(style: int, which: int) -> String:
	var r: Ride = _half()
	if r == null:
		return ""
	var f: TrackFinisher = TrackFinisher.new(park, r.id, style, which)
	f.run_all()
	var cmd: Dictionary = f.command()
	if cmd.is_empty():
		print("CAP style %d variant %d: no finish, %s" % [style, which, f.why])
		return ""
	var paid: CommandResult = park.execute(cmd)
	if not paid.ok:
		print("CAP style %d variant %d: refused, %s %s" % [style, which, paid.error, paid.data])
		return ""
	park.execute(RideArea.ride_test(r.id, false))
	var n: int = 0
	while n < 40000 and r.state == Ride.State.TESTING:
		park.tick()
		n += 1
	var turns: Vector4i = TrackFinisher.shape_of(f.route)
	print("CAP style %d variant %d way: %s" % [style, which, " ".join(f.route)])
	print("CAP style %d variant %d trace: %s" % [style, which, " | ".join(f.trace)])
	var words: String = "%d pieces off, %d built (%d curves, %d turns the other way, %d climbing), chain on %d, cost $%d\nE %.2f  I %.2f  N %.2f, suits %d%%%s" % [f.take_off, f.route.size(), turns.x, turns.y, turns.w, f.lifted.size(), paid.cost,
		r.excitement / 100.0, r.intensity / 100.0, r.nausea / 100.0, maxi(RideMath.suits_percent(r.intensity, r.nausea), 0),
		"" if r.test_fail == "" else ", FAILS: " + r.test_fail]
	if f.plain:
		words = "PLAIN, Simple's finish: " + words
	print("CAP style %d variant %d: %s" % [style, which, words.replace("\n", " | ")])
	# Again with riders, so the trains are out on the track.
	park.execute(RideArea.ride_test(r.id, false))
	_riders(r)
	for k: int in 500:
		park.tick()
	park.events.drain()
	return words


func _show(r: Ride) -> void:
	if view != null:
		view.queue_free()
		await process_frame
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	# Midday, so the light is the same in every shot.
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
	view.set_night(0.0, 0)
	await _frames(2)


## From the game's camera angle, framed on the whole ride with room round it
## for the longest finish.
func _overview(r: Ride) -> void:
	var b: Basis = view.camera().camera().global_transform.basis
	var pts: PackedVector3Array = PackedVector3Array()
	for seg: TrackSegment in r.track.segments:
		for k: int in 3:
			pts.append(seg.frame_at(seg.length * float(k) * 0.5).origin)
	var lo: Vector2 = Vector2.INF
	var hi: Vector2 = -Vector2.INF
	var depth: float = -INF
	for p: Vector3 in pts:
		var s: Vector2 = Vector2(p.dot(b.x), p.dot(b.y))
		lo = lo.min(s)
		hi = hi.max(s)
		depth = maxf(depth, p.dot(b.z))
	var size: Vector2 = root.get_viewport().get_visible_rect().size
	var aspect: float = size.x / maxf(1.0, size.y)
	var mid: Vector2 = (lo + hi) * 0.5
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(hi.y - lo.y, (hi.x - lo.x) / aspect) * 1.15 + 6.0
	cam.global_transform = Transform3D(b, b.x * mid.x + b.y * mid.y + b.z * (depth + 300.0))
	cam.make_current()
	await _frames(3, false)


func _camera() -> Camera3D:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 900.0
		root.add_child(_cam)
	return _cam


## Guests in every seat. They are riding, so the crowd does not draw them.
func _riders(r: Ride) -> void:
	var seats: int = r.track.seats_per_train() * r.track.train_count
	if r.riders.size() < seats:
		r.riders.resize(seats)
	for i: int in seats:
		var g: Guest = Guest.new()
		g.id = park.guests.next_id
		park.guests.next_id += 1
		g.state = Guest.State.RIDING
		g.look = (i * 7 + 3) % 16
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		r.riders[i] = g.id


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + name + ".png"))
	shots.append(name)
	print("CAP saved ", name)


func _frames(n: int, tick: bool = true) -> void:
	for f: int in n:
		if tick:
			park.tick()
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame


## Every shot of this run on one sheet, a row a coaster type (across=<n>
## sets how many across).
func _sheet() -> void:
	if shots.is_empty():
		return
	var across: int = clampi(int(str(args.get("across", str(maxi(2, _per_type))))), 1, 8)
	var rows: int = ceili(float(shots.size()) / float(across))
	var sheet: Image = Image.create_empty(CELL.x * across, CELL.y * rows, false, Image.FORMAT_RGB8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in shots.size():
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(out_dir + shots[i] + ".png"))
		img.convert(Image.FORMAT_RGB8)
		img.resize(CELL.x - 4, CELL.y - 4, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i((i % across) * CELL.x + 2, (i / across) * CELL.y + 2))
	sheet.save_png(ProjectSettings.globalize_path(out_dir + "sheet.png"))
	print("CAP saved sheet")
