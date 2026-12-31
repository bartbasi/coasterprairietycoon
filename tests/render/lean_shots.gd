# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Pictures of the support heads under steeply rolled track: for each of six
## track styles a ride climbs, rolls into a 45 degree banked curve, then a
## steep leaning curve (60 degrees) and a gentle one (30 degrees). Each row:
## the steep lean close, the gentle lean close, the banked curve close and
## the ride at the start zoom. One sheet. Needs a window:
##     bash scripts/gpu.sh 400 --path . --resolution 1280x800 -s res://tests/render/lean_shots.gd -- out=<folder>

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const STYLES: PackedStringArray = ["looping_coaster", "wooden_coaster", "mine_train", "spinning_coaster", "inverted_coaster"]
const PIECES: Array = ["straight", "slope_0_1", "slope_1_1", "slope_1_1", "slope_1_0", "straight", "bank_0_r1", "bank_r1_r2", "curve_medium_r_b2",
	"bank_r2_r1", "bank_r1_0", "straight", "straight", "lean_curve_medium_r_b2", "straight", "straight", "lean_curve_large_r_b1", "straight", "straight"]
const START: float = 24.0

var park: Park
var view: ParkView
var out: String = "user://lean_shots/"
var tiles: Array[Image] = []
var _cam: Camera3D


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
			if not out.ends_with("/"):
				out += "/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	_run.call_deferred()


func _run() -> void:
	park = Fx.park(128, 2)
	var rides: Array[Ride] = []
	for i: int in STYLES.size():
		rides.append(_ride(STYLES[i], 10 + i * 24))
	# A lift whose drive carries the train over the leaning curves.
	var lifted: Ride = _ride("looping_coaster", 10, true, 76)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	view.camera().reduce_motion = true
	view.camera().px_per_dp = 1.0
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
	view.set_night(0.0, 0)
	for r: Ride in rides:
		if r == null:
			for k: int in 4:
				tiles.append(Image.create(640, 400, false, Image.FORMAT_RGBA8))
			continue
		var ids: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in r.track.segments:
			ids.append(seg.piece)
		for want: String in ["lean_curve_medium_r_b2", "lean_curve_large_r_b1", "curve_medium_r_b2"]:
			var k: int = ids.find(want)
			if k < 0:
				print("LEAN %s has no %s" % [r.def.id, want])
				tiles.append(Image.create(640, 400, false, Image.FORMAT_RGBA8))
				continue
			await _close(r.track.segments[k])
		await _start(r)
	if lifted != null:
		var lids: PackedStringArray = PackedStringArray()
		for seg: TrackSegment in lifted.track.segments:
			lids.append(seg.piece)
		print("LEAN lift driven: ", lifted.track.lift_driven())
		var steep: int = lids.find("lean_curve_medium_r_b2")
		await _close(lifted.track.segments[steep])
		view.show_piece(lifted.id, steep)
		view.set_piece_trouble(lifted.id, steep)
		await _close(lifted.track.segments[steep])
		await _start(lifted)
		view.set_piece_trouble(0, -1)
		await _start(lifted)
	_sheet()
	quit(0)


## A ride of one style, built piece by piece; a piece the style refuses is
## left out.
func _ride(def_id: String, y: int, lift: bool = false, x: int = 20) -> Ride:
	var st: CommandResult = park.execute(TrackArea.track_start(def_id, x, y, 2, 1, 4))
	if not st.ok:
		print("LEAN no station for %s: %s" % [def_id, st.error])
		return null
	var id: int = int(st.data["id"])
	var left: PackedStringArray = PackedStringArray()
	for piece: Variant in PIECES:
		var modifier: String = "lift" if lift and str(piece).begins_with("slope_") else ""
		var res: CommandResult = park.execute(TrackArea.track_build(id, true, str(piece), modifier))
		if not res.ok:
			left.append(str(piece))
	print("LEAN %s left out: %s" % [def_id, " ".join(left)])
	return park.rides.ride(id)


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _camera() -> Camera3D:
	if _cam == null:
		_cam = Camera3D.new()
		_cam.far = 900.0
		root.add_child(_cam)
	return _cam


## Outside the turn at the piece's middle, a little below the track,
## looking up at the supports' heads.
func _close(seg: TrackSegment) -> void:
	var mid: Transform3D = seg.frame_at(seg.length * 0.5)
	var hand: int = TrackCatalog.piece(seg.piece).hand
	var away: Vector3 = -mid.basis.z
	away.y = 0.0
	away = away.normalized()
	var side: Vector3 = Vector3.UP.cross(away).normalized() * float(hand if hand != 0 else 1)
	var cam: Camera3D = _camera()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 50.0
	cam.global_transform = Transform3D(Basis(), mid.origin + side * 6.0 + away * 1.5 + Vector3.UP * 0.4)
	cam.look_at(mid.origin + Vector3.UP * -1.2, Vector3.UP)
	cam.make_current()
	await _frames(20)
	await _grab(seg.piece)


func _start(r: Ride) -> void:
	var rig: CameraRig = view.camera()
	rig.camera().make_current()
	rig.set_zoom(START)
	var seg: TrackSegment = r.track.segments[mini(13, r.track.segments.size() - 1)]
	rig.focus_on(seg.position_at(seg.length * 0.5), true)
	await _frames(30)
	await _grab("start")


func _grab(label: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out + "%02d_%s.png" % [tiles.size(), label]))
	img.resize(640, 400)
	img.convert(Image.FORMAT_RGBA8)
	tiles.append(img)


func _sheet() -> void:
	var cols: int = 4
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * 644, rows * 404, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.1))
	for i: int in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(0, 0, 640, 400), Vector2i((i % cols) * 644, (i / cols) * 404))
	sheet.save_png(ProjectSettings.globalize_path(out + "lean_sheet.png"))
	print("LEAN sheet ", out + "lean_sheet.png")
