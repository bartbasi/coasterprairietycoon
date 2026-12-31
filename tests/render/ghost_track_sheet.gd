# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## A sheet of track ghosts in the real ParkView: the found finish of a built
## in design (its last pieces, as the Close circuit tool shows them before
## the player pays), for a white, a red and a dark track, at zoom 12, 20 and
## 34, by day, in rain and at night. One row a track and light, one column a
## zoom. Needs a window:
##     bash scripts/gpu.sh 240 --path . --resolution 960x600 -s res://tests/render/ghost_track_sheet.gd -- out=<folder> [name=before]

const Looks = preload("res://src/models/trains/registry.gd")
const TILE_SIZE: Vector2i = Vector2i(480, 300)
const ZOOMS: Array[float] = [12.0, 20.0, 34.0]
## Where the station goes, tiles.
const AT: Vector2i = Vector2i(10, 10)

var out_dir: String = "user://ghost/"
var sheet_name: String = "ghost"
var park: Park
var view: ParkView


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4).trim_suffix("/") + "/"
		if a.begins_with("name="):
			sheet_name = a.substr(5)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 7)
	park.scenario.start(park, lib.scenarios.get("clover_meadow_slice"))
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	# Each picture shows its ghost at once, not a frame or more later.
	view.ghosts.wait_for_tracks = true
	_run.call_deferred(lib)


func _run(lib: DefLibrary) -> void:
	var picks: Array = _picks(lib)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var tiles: Array[Image] = []
	for pick: Array in picks:
		var design: TrackDesign = pick[1]
		var segs: Array[TrackSegment] = _finish(design)
		if segs.is_empty():
			print("GHOST no track: ", design.id)
			continue
		var mid: Vector3 = Vector3.ZERO
		for s: TrackSegment in segs:
			mid += s.frame_at(s.length * 0.5).origin
		mid /= float(segs.size())
		for light: String in ["day", "rain", "night"]:
			for z: float in ZOOMS:
				rig.set_zoom(z)
				rig.focus_on(mid, true)
				view.set_night(1.0 if light == "night" else 0.0, 0)
				park.weather.climate = ""
				park.weather.kind = Weather.Kind.HEAVY_RAIN if light == "rain" else Weather.Kind.SUNNY
				view.clear_ghost()
				for f: int in 40 if light == "rain" else 10:
					park.tick()
					view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
					view.set_night(1.0 if light == "night" else 0.0, 0)
					# The ghost after the view has seen the zoom.
					view.show_ghost_track(segs, true, design.ride_def)
					await process_frame
				await RenderingServer.frame_post_draw
				var img: Image = root.get_viewport().get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				var c: Vector2i = img.get_size() / 2 - TILE_SIZE / 2
				tiles.append(img.get_region(Rect2i(c, TILE_SIZE)))
		print("GHOST ", pick[0], ": ", design.id)
	var cols: int = ZOOMS.size()
	@warning_ignore("integer_division")
	var rows: int = (tiles.size() + cols - 1) / cols
	var sheet: Image = Image.create(cols * (TILE_SIZE.x + 4), maxi(1, rows) * (TILE_SIZE.y + 4), false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.1, 0.1, 0.12))
	for i: int in tiles.size():
		@warning_ignore("integer_division")
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, TILE_SIZE), Vector2i((i % cols) * (TILE_SIZE.x + 4), (i / cols) * (TILE_SIZE.y + 4)))
	var path: String = out_dir + sheet_name + ".png"
	sheet.save_png(ProjectSettings.globalize_path(path))
	print("GHOST sheet ", path)
	quit(0)


## The whitest, the reddest and the darkest track among the designs in their
## look's own colors: [name, design].
func _picks(lib: DefLibrary) -> Array:
	var ids: Array = lib.designs.keys()
	ids.sort()
	var best: Dictionary = {}
	for id: Variant in ids:
		var d: TrackDesign = lib.designs[id]
		# Full circuits only, so the finish has hills and curves to show.
		if d.ride_def == null or not PaintPalette.is_default(d.paint) or d.front.size() + d.back.size() < 20:
			continue
		var rail: Color = Looks.resolve(d.ride_def).get("rail", Color.WHITE) as Color
		var scores: Dictionary = {"white": rail.get_luminance(), "red": rail.r - maxf(rail.g, rail.b), "dark": -rail.get_luminance()}
		for k: String in scores:
			if not best.has(k) or float(scores[k]) > float((best[k] as Array)[0]):
				best[k] = [float(scores[k]), d]
	var out: Array = []
	for k: String in ["white", "red", "dark"]:
		if best.has(k):
			out.append([k, (best[k] as Array)[1]])
	return out


## The design laid out at AT on the park's ground, and its last pieces after
## the first half: the finish a Close circuit search would show.
func _finish(design: TrackDesign) -> Array[TrackSegment]:
	var ground: int = park.world.corner(AT.x, AT.y)
	var t: TrackRide = TrackRide.new()
	t.setup(design.ride_def, AT - design.box.position + Vector2i(2, 2), ground, 0, design.station_length)
	var all: Array[Array] = []
	for p: Array in design.front:
		all.append([p, true])
	for p: Array in design.back:
		all.append([p, false])
	for entry: Array in all:
		var item: Array = entry[0]
		var piece: TrackPiece = TrackCatalog.piece(str(item[0]))
		if piece == null or t.is_circuit_complete() or not t.fits(piece, bool(entry[1])):
			break
		var seg: TrackSegment = t.make_segment(piece, bool(entry[1]))
		seg.flags = (seg.flags & TrackSegment.FLAG_STATION) | TrackArea.modifier_flag(str(item[1]))
		t.add_segment(seg, bool(entry[1]))
	var out: Array[TrackSegment] = []
	@warning_ignore("integer_division")
	for i: int in range(t.segments.size() / 2, t.segments.size()):
		if t.segments[i].flags & TrackSegment.FLAG_STATION == 0:
			out.append(t.segments[i])
	return out
