# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## One sheet of every guest outfit and staff uniform, each seen from 3 m
## through a camera set up like the ride camera, by day and by night. Each
## figure stands alone, and one cell shows two guests sent down the same
## path at the same moment. Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/guest_sheet.gd -- out=<png>

const CrowdView = preload("res://src/render/crowd_view.gd")
const RideCamera = preload("res://src/render/ride_camera.gd")
const LIGHT_AT: Dictionary = {"day": 2500, "night": 9000}
const CELL: Vector2i = Vector2i(170, 300)
const COLS: int = 11
const GAP: float = 6.0

var park: Park
var view: ParkView
var cam: Camera3D
var base: Vector3
## Each cell: [label, kind ("guest" or "staff"), id]. Two ids for the pair.
var cells: Array = []


func _initialize() -> void:
	var defs: DefLibrary = DefLoader.new().load_all()
	park = Park.new(defs, 11)
	park.scenario.start(park, defs.scenarios.get("clover_meadow_slice"))
	park.weather.kind = Weather.Kind.SUNNY
	var w: World = park.world
	base = Vector3(w.width * World.TILE * 0.5 - 40.0, 0.0, w.height * World.TILE * 0.5 + 30.0)
	_cast()
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	_run.call_deferred()


## Finds a guest id whose drawn look has the hair style and outfit wanted,
## grown up, with no backpack, so each cell shows one thing clearly.
func _guest(label: String, style: int, outfit: int, setup: Callable = Callable(), kid: bool = false) -> void:
	var at: int = cells.size()
	for id: int in range(1, 200000):
		if park.guests.by_id.has(10000 + id):
			continue
		var g: Guest = Guest.new()
		g.id = 10000 + id
		g.look = at % 8
		g.age_band = 2
		if setup.is_valid():
			setup.call(g)
		var bits: int = CrowdView.guest_bits(g)
		if (bits >> 9) & 3 != style or (bits >> 11) & 3 != outfit:
			continue
		if ((bits & CrowdView.BIT_KID) != 0) != kid or (bits & CrowdView.BIT_BACKPACK) != 0:
			continue
		if not kid and label != "balloon" and (bits & CrowdView.BIT_BALLOON) != 0:
			continue
		g.state = Guest.State.WALKING
		g.inside = true
		park.guests.by_id[g.id] = g
		park.guests.ids.append(g.id)
		park.guests.next_id = maxi(park.guests.next_id, g.id + 1)
		cells.append([label, "guest", g.id])
		return
	push_error("no id for " + label)


func _staff(label: String, kind: String, costume: String = "") -> void:
	var s: StaffMember = StaffMember.new()
	s.id = 95000 + cells.size()
	s.kind = kind
	if costume != "":
		s.costume = costume
	park.staff.by_id[s.id] = s
	park.staff.ids.append(s.id)
	cells.append([label, "staff", s.id])


func _cast() -> void:
	var styles: PackedStringArray = ["short", "long", "bun", "cap"]
	var outfits: PackedStringArray = ["trousers", "shorts", "dress"]
	for o: int in 3:
		for s: int in 4:
			_guest("%s %s" % [styles[s], outfits[o]], s, o)
	_guest("hat cap", 3, 2, func(g: Guest) -> void: g.items.append("hat_shop"))
	_guest("hat bun", 2, 0, func(g: Guest) -> void: g.items.append("hat_shop"))
	_guest("hat long", 1, 1, func(g: Guest) -> void: g.items.append("hat_shop"))
	_guest("vip cap", 3, 0, func(g: Guest) -> void: g.vip = 1)
	_guest("vip dress", 1, 2, func(g: Guest) -> void: g.vip = 1)
	_guest("vip bun", 2, 1, func(g: Guest) -> void: g.vip = 1)
	_guest("sick", 0, 1, func(g: Guest) -> void: g.nausea = CrowdView.SICK_NAUSEA)
	_guest("unhappy", 1, 0, func(g: Guest) -> void: g.happiness = 200000)
	_guest("so so", 2, 1, func(g: Guest) -> void: g.happiness = 500000)
	_guest("food", 0, 0, func(g: Guest) -> void: g.holding = "burger_stall")
	_guest("balloon", 2, 2, func(g: Guest) -> void: g.items.append("balloon_shop"))
	_guest("kid", 1, 2, func(g: Guest) -> void: g.age_band = 0, true)
	_guest("kid cap", 3, 1, func(g: Guest) -> void: g.age_band = 0, true)
	# Two guests sent down the same segment at the same ticks.
	_guest("pair", 0, 2)
	_guest("pair", 1, 0)
	var pair: Array = cells.pop_back()
	cells[cells.size() - 1].append(pair[2])
	for kind: String in ["handyman", "mechanic", "security"]:
		_staff(kind, kind)
	for c: String in CrowdView.COSTUME_IDS:
		_staff(c.trim_prefix("costume_"), "entertainer", c)


## Puts every figure back on its spot, facing the camera, standing still.
## Puts every figure on its spot facing toward +z, or toward face if set.
func _pin(face: Vector3 = Vector3.BACK) -> void:
	var tick: int = park.clock.tick
	for k: int in cells.size():
		var c: Array = cells[k]
		var at: Vector3 = _spot(k)
		for j: int in range(2, c.size()):
			var a: Vector3 = at
			var b: Vector3 = at + face * 0.01
			if c.size() > 3:
				# The pair walks the same segment toward the camera.
				a = at + Vector3(0.0, 0.0, -0.5)
				b = at + Vector3(0.0, 0.0, 0.5)
			if c[1] == "guest":
				var g: Guest = park.guests.by_id[c[j]]
				g.seg_a = a
				g.seg_b = b
				g.seg_t0 = tick - 1
				g.seg_t1 = tick + 9000
			else:
				var s: StaffMember = park.staff.by_id[c[j]]
				s.seg_a = a
				s.seg_b = b
				s.seg_t0 = tick - 1
				s.seg_t1 = tick + 9000


func _spot(k: int) -> Vector3:
	@warning_ignore("integer_division")
	var p: Vector3 = base + Vector3(float(k % 12) * GAP, 0.0, -float(k / 12) * 12.0)
	p.y = park.world.ground_at(p.x, p.z)
	return p


## The happy, so so and unhappy faces through the park camera by day, at
## the starting zoom, twice it, and the closest zoom: one row per zoom,
## cropped at the screen's own pixels.
func _zoom_faces(path: String) -> void:
	var rig: CameraRig = view.camera()
	rig.camera().make_current()
	ModelStyle.set_view_haze(0.0, 0.0)
	_set_time("day")
	# Turn everyone to face the park camera.
	var back: Vector3 = rig.camera().global_transform.basis.z
	_pin(Vector3(back.x, 0.0, back.z).normalized())
	var picks: Array[int] = []
	for want: String in ["unhappy", "so so"]:
		for k: int in cells.size():
			if str(cells[k][0]) == want:
				picks.append(k)
	picks.append(0)
	var crop_size: Vector2i = Vector2i(140, 160)
	var zooms: Array[float] = [CameraRig.ZOOM_START, CameraRig.ZOOM_START * 2.0, CameraRig.ZOOM_MAX]
	var img_out: Image = Image.create(crop_size.x * picks.size(), crop_size.y * zooms.size(), false, Image.FORMAT_RGB8)
	for zi: int in zooms.size():
		rig.set_zoom(zooms[zi])
		for pi: int in picks.size():
			var at: Vector3 = _spot(picks[pi]) + Vector3(0.0, 1.1, 0.0)
			rig.focus_on(at, true)
			await _frames(4)
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			# unproject works in the viewport's own size, which can differ from
			# the picture's.
			var scale: Vector2 = Vector2(img.get_size()) / root.get_viewport().get_visible_rect().size
			var sp: Vector2 = rig.camera().unproject_position(at) * scale
			var src: Vector2i = Vector2i(sp) - crop_size / 2
			src = src.clamp(Vector2i.ZERO, img.get_size() - crop_size)
			img_out.blit_rect(img, Rect2i(src, crop_size), Vector2i(pi * crop_size.x, zi * crop_size.y))
	img_out.save_png(path)
	print("SHEET zoom faces saved %s (columns unhappy, so so, happy; rows zoom %s)" % [path, str(zooms)])


func _set_time(light: String) -> void:
	var want: int = int(LIGHT_AT[light])
	var pos: int = DayNight.position_at(park.clock.tick)
	park.clock.tick += posmod(want - pos, DayNight.CYCLE_TICKS)


func _frames(n: int) -> void:
	for f: int in n:
		view.update_view(0.0, park.events.drain(), 1.0 / 60.0)
		await process_frame


func _run() -> void:
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(ParkView.RIDE_CROWD_ZOOM)
	rig.focus_on(_spot(0), true)
	cam = Camera3D.new()
	cam.near = RideCamera.NEAR
	cam.far = RideCamera.FAR
	root.add_child(cam)
	var vp: Vector2 = Vector2(root.get_viewport().get_texture().get_size())
	cam.fov = RideCamera.vertical_fov(RideCamera.HFOV_DEG, vp.x / vp.y)
	ModelStyle.set_view_haze(RideCamera.HAZE_START, RideCamera.HAZE_END)
	var rows: int = ceili(float(cells.size()) / COLS)
	var sheet: Image = Image.create(CELL.x * COLS, CELL.y * rows * 2, false, Image.FORMAT_RGB8)
	var li: int = 0
	for light: String in ["day", "night"]:
		_set_time(light)
		_pin()
		await _frames(6)
		for k: int in cells.size():
			var at: Vector3 = _spot(k)
			# A seat in a passing car: 3 m off, a little above the head's
			# height, a quarter turn to one side.
			var eye: Vector3 = at + Vector3(1.0, 1.75, 2.8)
			cam.global_transform = Transform3D(Basis.looking_at(at + Vector3(0.0, 1.05, 0.0) - eye), eye)
			cam.fov = RideCamera.vertical_fov(RideCamera.HFOV_DEG, vp.x / vp.y)
			cam.make_current()
			rig.focus_on(at, true)
			await _frames(3)
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			vp = Vector2(img.get_size())
			var src: Vector2i = Vector2i(int(vp.x * 0.5) - CELL.x, int(vp.y * 0.5) - int(CELL.y * 1.2))
			var crop: Image = img.get_region(Rect2i(src, CELL * 2))
			crop.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
			@warning_ignore("integer_division")
			sheet.blit_rect(crop, Rect2i(Vector2i.ZERO, CELL), Vector2i((k % COLS) * CELL.x, (li * rows + k / COLS) * CELL.y))
		li += 1
	var out: String = "user://guest_sheet.png"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	sheet.save_png(out)
	print("SHEET saved %s with %d figures" % [out, cells.size()])
	await _zoom_faces(out.get_basename() + "_zoom.png")
	for k: int in cells.size():
		print("SHEET %d %s" % [k, cells[k][0]])
	quit(0)
