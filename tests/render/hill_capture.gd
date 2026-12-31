# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Raised coaster track over ground that is raised into a hill and dug into a
## pit afterwards, to see the supports follow the ground. Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/hill_capture.gd
## PNGs go to docs/art/trains/hill_<step>.png.

const OUT: String = "res://docs/art/trains/"
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var view: ParkView


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	park = Fx.park(64, 4)
	var ids: Array = ["slope_0_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_1:lift", "slope_1_0:lift"]
	ids.append_array(Fx.times("straight", 6))
	ids.append_array(["slope_0_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_m1", "slope_m1_0"])
	var r: Ride = Fx.layout(park, 8, 30, 4, ids, true, true, "looping_coaster")
	if r == null:
		print("CAP did not build")
		quit(1)
		return
	view = ParkView.new()
	root.add_child(view)
	view.show_park(park)
	park.clock.tick += DayNight.CYCLE_TICKS - park.clock.tick % DayNight.CYCLE_TICKS + 3000
	view.set_night(0.0, 0)
	var rig: CameraRig = view.camera()
	rig.reduce_motion = true
	rig.set_zoom(72.0)
	var hill: Rect2i = _under_track(3, 3)
	var c: Vector2 = Vector2(hill.get_center()) * World.TILE
	rig.focus_on(Vector3(c.x, park.world.ground_at(c.x, c.y) + 4.0, c.y), true)
	await _shot("hill_0_flat")
	var res: CommandResult = park.execute(LandArea.raise(hill, 3))
	print("CAP raise ", hill, " ", res.ok, " ", res.error)
	await _shot("hill_1_raised")
	var pit: Rect2i = _under_track(3, -2)
	res = park.execute(LandArea.raise(pit, -2))
	print("CAP dig ", pit, " ", res.ok, " ", res.error)
	await _shot("hill_2_dug")
	# A gentle rise of one step next to them, and the same at dusk.
	var gentle: Rect2i = Rect2i(hill.position + Vector2i(-7, 0), Vector2i(4, 4))
	for off: Vector2i in [Vector2i(-7, 0), Vector2i(0, -7), Vector2i(7, 0), Vector2i(0, 7), Vector2i(-7, -7), Vector2i(7, 7)]:
		gentle = Rect2i(hill.position + off, Vector2i(4, 4))
		if park.check(LandArea.raise(gentle, 1)).ok:
			break
	res = park.execute(LandArea.raise(gentle, 1))
	print("CAP gentle ", gentle, " ", res.ok, " ", res.error)
	# A dug hollow two steps deep in the same view.
	var hollow: Rect2i = Rect2i(gentle.position + Vector2i(6, 0), Vector2i(4, 4))
	for off: Vector2i in [Vector2i(6, 0), Vector2i(0, 6), Vector2i(-6, 0), Vector2i(0, -6), Vector2i(6, 6), Vector2i(-6, -6)]:
		hollow = Rect2i(gentle.position + off, Vector2i(4, 4))
		if park.check(LandArea.raise(hollow, -2)).ok:
			break
	res = park.execute(LandArea.raise(hollow, -2))
	print("CAP hollow ", hollow, " ", res.ok, " ", res.error)
	var g: Vector2 = Vector2(gentle.get_center()) * World.TILE
	rig.focus_on(Vector3((g.x + c.x) * 0.5, park.world.ground_at(c.x, c.y) + 2.0, (g.y + c.y) * 0.5), true)
	await _shot("hill_3_gentle")
	view.set_night(0.4, 0)
	await _shot("hill_4_dusk")
	quit(0)


## The square of the given size the land tool accepts that has the most
## track tiles in it. Only check() is used to look.
func _under_track(size: int, steps: int) -> Rect2i:
	var best: Rect2i = Rect2i(30, 50, size, size)
	var most: int = 0
	for y: int in range(20, 48):
		for x: int in range(10, 44):
			var rect: Rect2i = Rect2i(x, y, size, size)
			var count: int = 0
			for ty: int in range(y, y + size):
				for tx: int in range(x, x + size):
					if park.world.has_elements(Vector2i(tx, ty)):
						count += 1
			if count > most and park.check(LandArea.raise(rect, steps)).ok:
				most = count
				best = rect
	return best


func _shot(name: String) -> void:
	for f: int in 4:
		view.update_view(0.5, park.events.drain(), 1.0 / 60.0)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + name + ".png"))
	print("CAP saved ", name)
