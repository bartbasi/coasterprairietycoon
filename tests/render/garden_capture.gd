# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Screenshots of the gardens on a real gardens park: lawn in bands of grass
## length 0 to 3, the three bed looks side by side (drawn here from
## GardenView.vary, as the scenery view will draw them), and two handymen,
## one mowing and one watering. The capture sets that state up itself; the
## view only reads it. Needs a window. From the repo root:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/garden_capture.gd

const GardenView = preload("res://src/render/garden_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")
const OUT: String = "res://docs/art/beta/gardens/"

var park: Park
var view: ParkView


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_run.call_deferred()


func _run() -> void:
	var lib: DefLibrary = DefLoader.new().load_all()
	park = Park.new(lib, 5)
	park.scenario.start(park, lib.scenarios.get("s14_sunken_garden_works"))
	# Find an 8 by 8 square of growing lawn.
	var w: World = park.world
	var rows: Array[PackedByteArray] = []
	for y: int in w.height:
		var buf: PackedByteArray = PackedByteArray()
		w.grass_row(y, buf)
		rows.append(buf)
	var at: Vector2i = Vector2i(-1, -1)
	for y: int in range(0, w.height - 8):
		for x: int in range(0, w.width - 8):
			var ok: bool = true
			for dy: int in 8:
				for dx: int in 8:
					if rows[y + dy][x + dx] == 0:
						ok = false
						break
				if not ok:
					break
			if ok:
				at = Vector2i(x, y)
				break
		if at.x >= 0:
			break
	print("CAP lawn at ", at)
	if at.x < 0:
		quit(1)
		return
	# Bands two rows deep: length 0, 1, 2, 3.
	for k: int in 4:
		for d: int in k * Grounds.GROW_DAYS:
			park.grounds.grow_row(park, at.y + k * 2)
			park.grounds.grow_row(park, at.y + k * 2 + 1)
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.clock.tick += SimClock.TICKS_PER_DAY - park.clock.tick % SimClock.TICKS_PER_DAY + 3000
	view.set_night(0.0, 0)
	# The bed looks, on the long grass band's right.
	var cache: ModelCache = ModelCache.new(view.style)
	var defs: Array[String] = ["flower_bed", "rose_bed", "planter"]
	for row: int in 3:
		var def: SceneryDef = lib.scenery_item(defs[row])
		var mesh: ArrayMesh = cache.get_model(def.model, def.model_params, Vector3(3, 1, 3)).mesh
		var made: Dictionary[String, ArrayMesh] = {}
		for look: int in 3:
			var t: Vector2i = at + Vector2i(9 + look, row * 2)
			var p: Vector3 = Vector3((t.x + 0.5) * World.TILE, 0.0, (t.y + 0.5) * World.TILE)
			p.y = w.ground_at(p.x, p.z)
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = GardenView.vary(mesh, look, made)
			mi.material_override = ModelStyle.shared("foliage")
			mi.position = p
			view.add_child(mi)
	# Two handymen at work: one mowing the long band, one watering a bed.
	var jobs: Array[Array] = [["mow", at + Vector2i(3, 6), Vector3(-1.2, 0, 0)], ["water", at + Vector2i(10, 0), Vector3(0, 0, -2.6)]]
	for j: Array in jobs:
		var m: StaffMember = park.staff.hire(park, "handyman")
		var t: Vector2i = j[1]
		var pos: Vector3 = Vector3((t.x + 0.5) * World.TILE, 0.0, (t.y + 0.5) * World.TILE) + (j[2] as Vector3)
		pos.y = w.ground_at(pos.x, pos.z)
		m.job = str(j[0])
		m.job_target = t.y * w.width + t.x
		m.state = StaffMember.State.WORKING
		m.seg_a = pos
		m.seg_b = pos
		m.seg_t0 = park.clock.tick
		m.seg_t1 = park.clock.tick
		print("CAP staff ", m.id, " ", m.job, " ids=", park.staff.ids.size())
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	var mid: Vector3 = Vector3((at.x + 6.0) * World.TILE, 0.0, (at.y + 4.0) * World.TILE)
	mid.y = w.ground_at(mid.x, mid.z)
	for shot: Array in [["garden_close", 60.0], ["garden_start", 28.0], ["garden_tools", 110.0]]:
		rig.set_zoom(float(shot[1]))
		var f: Vector3 = mid
		if str(shot[0]) == "garden_tools":
			f = Vector3((at.x + 6.5) * World.TILE, mid.y, (at.y + 3.0) * World.TILE)
		rig.focus_on(f, true)
		for i: int in 30:
			view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + str(shot[0]) + ".png"))
		print("CAP saved ", shot[0])
	quit(0)
