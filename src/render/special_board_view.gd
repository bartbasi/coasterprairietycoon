# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The chalkboard of today's special (docs/design/FEATURES.md, F22): one
## standing board by the counter of the stall that is the special, and
## nothing at all when there is none. It reads the park and never changes it,
## so it follows a loaded save, a demolished stall and a new special by itself.
##
## The board is built only for the special's stall, when it is first needed,
## on a worker thread (the stall model with the parameter "special_board",
## src/models/stalls/special_board.gd), and only its mesh is kept: one mesh on
## the shared material, one draw. It is let go when the special moves on.
## Under a cover, or with a track or raised path at balloon height over the
## tile in front, the board has a star instead of the balloon.

const RideViewScript = preload("res://src/render/ride_view.gd")
const ModelCache = preload("res://src/render/model_cache.gd")

## Over the tile in front, a track or ride part reaching higher than
## BALLOON_LO, or a raised path, lower than BALLOON_HI meters over the
## stall's floor would meet the balloon or its string.
const BALLOON_LO: int = 1
const BALLOON_HI: int = 5


## One board built on a worker.
class _Job:
	extends RefCounted
	var key: String = ""
	var model_id: String = ""
	var params: Dictionary = {}
	var style: ModelStyle
	var mesh: ArrayMesh = null

	func run() -> void:
		# Meshes keep their triangle lists, so the board finds its spot
		# without reading the stall back from the graphics card.
		MeshKit.keep_lists(true)
		var res: ModelResult = ModelRegistry.build(model_id, params, style)
		MeshKit.keep_lists(false)
		var e: Variant = res.extras.get("special_board") if res != null else null
		if e is Dictionary:
			mesh = (e as Dictionary).get("mesh") as ArrayMesh
			MeshKit.drop_lists(mesh)


var park: Park
var _style: ModelStyle
var _mi: MeshInstance3D
## What the board shows now (stall, place, model and look), "" for nothing.
var _shown: String = ""
var _level: int = 0
var _job: _Job = null
var _task: int = -1
## The look worked out for the special's stall, and when.
var _look: String = "balloon"
var _look_for: String = ""
var _look_version: int = -1


func setup(shown: Park, used_style: ModelStyle) -> void:
	park = shown
	_style = used_style
	_shown = ""
	_look_for = ""
	if _mi == null:
		_mi = MeshInstance3D.new()
		_mi.name = "SpecialBoard"
		# Small and low: a shadow pass of its own would cost more draws than
		# the board itself.
		_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mi)
	_mi.material_override = _style.material()
	_show(null, Transform3D.IDENTITY)


func _exit_tree() -> void:
	finish_now()


## 0 near, 1 middle zoom, 2 far out. Far out the board is left out, like the
## other extras of a stall.
func set_level(level: int) -> void:
	_level = level
	if _mi != null:
		_mi.visible = _mi.mesh != null and _level < 2


## Once a frame. Cheap when nothing changed: one lookup and a string compare.
func update_view() -> void:
	if park == null or _mi == null:
		return
	var stall: Stall = board_stall(park)
	_take_job()
	var key: String = _key(stall) if stall != null else ""
	if key == _shown:
		return
	# The old board goes at once; the new one shows when it is built.
	_show(null, Transform3D.IDENTITY)
	if stall == null:
		_shown = key
		return
	if _job != null:
		return
	_job = _Job.new()
	_job.key = key
	_job.model_id = stall.def.model
	_job.params = RideViewScript.stall_params(stall).duplicate()
	_job.params["special_board"] = _look_of(stall)
	_job.style = _style
	_task = WorkerThreadPool.add_task(_job.run, false, "Special board")


## Puts a finished board on screen if it is still the one wanted. Never waits.
func _take_job() -> void:
	if _job != null and WorkerThreadPool.is_task_completed(_task):
		finish_now()


## Waits for a board still building, then shows it if it is still the one
## wanted. Called by _take_job() once the worker is done, by tests and when
## the park closes.
func finish_now() -> void:
	if _job == null:
		return
	# Keeps the rendering server's queue running while it waits, as a model
	# build may ask it for something (ModelCache.wait_task()).
	ModelCache.wait_task(_task)
	var job: _Job = _job
	_job = null
	_task = -1
	if park == null or _mi == null or job.mesh == null:
		return
	var stall: Stall = board_stall(park)
	if stall == null or _key(stall) != job.key:
		return
	var c: Vector3 = Vector3(stall.tile.x * World.TILE + 2.0, float(stall.base_z), stall.tile.y * World.TILE + 2.0)
	_show(job.mesh, Transform3D(Basis(Vector3.UP, RideViewScript.facing_yaw(stall.rot)), c))
	_shown = job.key


func _key(stall: Stall) -> String:
	return "%d|%d|%d|%d|%d|%s|%s" % [stall.id, stall.tile.x, stall.tile.y, stall.base_z, stall.rot, stall.def.model, _look_of(stall)]


## The board's look for this stall, worked out again only when the world's
## shape changes or the stall moves.
func _look_of(stall: Stall) -> String:
	var where: String = "%d|%d|%d|%d|%d" % [stall.id, stall.tile.x, stall.tile.y, stall.base_z, stall.rot]
	if where != _look_for or park.world.shape_version != _look_version:
		_look_for = where
		_look_version = park.world.shape_version
		_look = board_look(park.world, stall)
	return _look


## "star" when the stall is under a cover (as the ride view's low model) or
## a track, ride or raised path at balloon height runs over the tile in
## front; else "balloon". Pure.
static func board_look(w: World, stall: Stall) -> String:
	var base: int = stall.base_z
	for e: Dictionary in w.elements_at(stall.tile):
		var kind: int = int(e["kind"])
		if kind == World.EL_STALL or kind == World.EL_SCENERY:
			continue
		var from: int = int(e["from"])
		if from >= base + 4 and from < base + RideViewScript.HERO_REACH:
			return "star"
	var front: Vector2i = stall.tile + World.DIRS[posmod(stall.rot, 4)]
	for e2: Dictionary in w.elements_at(front):
		var kind2: int = int(e2["kind"])
		var from2: int = int(e2["from"])
		if from2 >= base + BALLOON_HI:
			continue
		# A path's height counts the room over it, so a path on the ground
		# counts only when raised; track and ride parts (cars, an entrance
		# arch) count by what they reach.
		if kind2 == World.EL_TRACK or kind2 == World.EL_RIDE:
			if int(e2["to"]) > base + BALLOON_LO:
				return "star"
		elif kind2 == World.EL_PATH or kind2 == World.EL_GATE:
			if from2 > base:
				return "star"
	return "balloon"


## The stall whose board stands now: today's special, while it is built and
## can be the special. null for none. Pure.
static func board_stall(p: Park) -> Stall:
	if p == null or p.stalls == null or p.stalls.special_stall == 0:
		return null
	var s: Stall = p.stalls.by_id.get(p.stalls.special_stall)
	if s == null or s.def == null or not StallStore.can_be_special(s):
		return null
	return s


func _show(mesh: ArrayMesh, xf: Transform3D) -> void:
	_mi.mesh = mesh
	_mi.transform = xf
	_mi.visible = mesh != null and _level < 2


## The board's node, for tests: hidden or with no mesh when there is none.
func board() -> MeshInstance3D:
	return _mi


## The look of the board building or shown, for tests: "" for none.
func shown_look() -> String:
	return _shown.get_slice("|", 6) if _shown != "" else ""
