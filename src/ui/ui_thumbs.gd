# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiThumbs
extends Node
## Pictures of models for the build menu. It draws a model from
## ModelRegistry in a small SubViewport the first time a picture is asked for,
## one model per frame, and keeps the picture in a memory cache with a size
## limit (the oldest goes first). While a picture is not ready the screen shows
## the icon. Models that nobody has built yet are marked failed and keep the
## icon. A headless run draws nothing.
##
## It also draws whole coasters from track designs (design_texture()): track,
## supports and station in the design's colors with one train on the first
## hill, from the game's angle, turned to the side that fills the card best.
## Everything is built on a worker; the main thread only puts the meshes up,
## draws them once and reads the picture back. Then the meshes are freed.

signal rendered(key: String)

const Looks = preload("res://src/models/trains/registry.gd")
const TrackLooks = preload("res://src/models/trains/track_looks.gd")
const TrackFar = preload("res://src/models/trains/track_far.gd")
const TrackPaint = preload("res://src/models/trains/track_paint.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const Palette = preload("res://src/models/trains/train_palette.gd")
const TrackView = preload("res://src/render/track_view.gd")
const STAGE_SHADER: Shader = preload("res://shaders/stage.gdshader")

const W: int = 320
const H: int = 240
## A design picture, sized for a card of about 160 by 110 dp.
const DESIGN_W: int = 480
const DESIGN_H: int = 330
## A design asked for no later than this many frames ago is still in view;
## an older one is dropped from the queue when its turn comes.
const STALE_FRAMES: int = 10
## The stage under a coaster: a patch of park grass with soft edges, so pale
## and dark tracks both stand out from the card. Meters round the ride, and
## of the soft edge (plus STAGE_FADE_K of the ride's longer side).
const STAGE_GRASS: String = "#58A346"
const STAGE_MARGIN: float = 2.0
const STAGE_FADE: float = 3.0
const STAGE_FADE_K: float = 0.06
## The design card's color (UiDesignPicture draws on it). The stage fades
## into it, and a floor of it fills the rest of the picture: the picture is
## opaque, because the Mobile renderer keeps only two bits of alpha.
const DESIGN_CARD: Color = Color("d3f6e8")
## How far the floor reaches past the stage, meters.
const STAGE_FLOOR: float = 1000.0
## How dark the ride's shadow on the stage is.
const STAGE_SHADOW: float = 0.4
const MAX_CACHE: int = 48
const PITCH_DEG: float = 33.0
const YAW_DEG: float = 45.0

static var _instance: UiThumbs = null
## Finished pictures by key. The first key is the oldest.
static var cache: Dictionary[String, Texture2D] = {}
## Keys that have no model to draw.
static var failed: Dictionary[String, bool] = {}
## Keys drawn in night dress (lit neon, lamps and lanterns). The card shows
## them on a dark stage.
static var lit: Dictionary[String, bool] = {}
## The night look, made once from the day picture material.
static var _night_look: ShaderMaterial = null
static var _stage_look: ShaderMaterial = null
## Design picture key -> the frame it was last asked for (cards ask every
## frame while they are in view and the picture is not ready).
static var last_asked: Dictionary[String, int] = {}
## Measures of the design pictures made so far: the longest main thread step
## and the longest time from start to finish, microseconds.
static var design_main_us_most: int = 0
static var design_total_us_most: int = 0
static var designs_drawn: int = 0
## The longest of each main thread part, microseconds, by name.
static var design_step_us: Dictionary[String, int] = {}

var _queue: Array[Dictionary] = []
var _queued: Dictionary[String, bool] = {}
var _busy: bool = false
var _batch_frame: int = -1
var _batch_at: int = 0
## The model of the job in hand is built on a worker thread (the builders are
## pure: they read the style and make meshes, as ParkView's workers do). The
## main thread only polls it, for a few ms a frame, and draws the picture after.
var _task: int = -1
var _job: Dictionary = {}
var _built: ModelResult = null
## The design picture built on the worker, waiting to be drawn.
var _built_design: Dictionary = {}
var _design_due: bool = false
var _design_started_us: int = 0
## The longest main thread step of the design picture being drawn.
var _design_main_us: int = 0
## Fingers on the screen, by touch index, and the left mouse button. No new
## model starts while one is down, so a scroll or a drag is never held up.
var _touches: Dictionary[int, bool] = {}
var _mouse_down: bool = false
var _down_since_ms: int = 0
var _vp: SubViewport
var _sun: DirectionalLight3D
var _cam: Camera3D
var _holder: Node3D
var _style: ModelStyle


static func available() -> bool:
	return DisplayServer.get_name() != "headless"


static func key_of(model_id: String, params: Dictionary) -> String:
	return "%s|%s" % [model_id, JSON.stringify(params, "", true)]


## The picture when it is ready. Otherwise null, and the picture is queued; the
## service's `rendered` signal says when it arrives.
## night_ok: the thing may show lit when its model has lights (scenery and
## path items, not rides, which carry bulbs of their own).
static func texture(from: Node, model_id: String, params: Dictionary, size: Vector3, night_ok: bool = false) -> Texture2D:
	if model_id.is_empty() or not available():
		return null
	var key: String = key_of(model_id, params)
	if cache.has(key):
		var tex: Texture2D = cache[key]
		cache.erase(key)
		cache[key] = tex
		return tex
	if failed.has(key):
		return null
	service(from).enqueue(key, model_id, params, size, night_ok)
	return null


## Keeps a picture. The oldest goes when the cache is over its limit.
static func remember(key: String, tex: Texture2D) -> void:
	cache.erase(key)
	cache[key] = tex
	while cache.size() > MAX_CACHE:
		cache.erase(cache.keys()[0])


## True when a picture is not coming for this model.
static func is_failed(model_id: String, params: Dictionary) -> bool:
	return failed.has(key_of(model_id, params))


## The one service. It lives on the root of the tree.
static func service(from: Node) -> UiThumbs:
	if _instance == null or not is_instance_valid(_instance):
		_instance = UiThumbs.new()
		_instance.name = "UiThumbs"
		from.get_tree().root.add_child.call_deferred(_instance)
	return _instance


## The newest screen is the one the player looks at, so what it asks for goes to
## the front, in the order it asked. A picture already waiting moves up too.
func enqueue(key: String, model_id: String, params: Dictionary, size: Vector3, night_ok: bool = false) -> void:
	var frame: int = Engine.get_process_frames()
	if frame != _batch_frame:
		_batch_frame = frame
		_batch_at = 0
	if _task != -1 and str(_job.get("key", "")) == key:
		# Being built right now: the picture comes, no second build.
		return
	if _queued.has(key):
		for i: int in _queue.size():
			if str(_queue[i]["key"]) == key:
				var job: Dictionary = _queue[i]
				_queue.remove_at(i)
				_queue.insert(mini(_batch_at, _queue.size()), job)
				_batch_at += 1
				return
		return
	_queued[key] = true
	_queue.insert(mini(_batch_at, _queue.size()), {"key": key, "model": model_id, "params": params, "size": size, "night_ok": night_ok})
	_batch_at += 1


func _ready() -> void:
	_style = ModelStyle.new()
	_vp = SubViewport.new()
	_vp.size = Vector2i(W, H)
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 1.0
	_cam.far = 1000.0
	_vp.add_child(_cam)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	_sun = sun
	sun.shadow_opacity = 1.0
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_color = Color.html(ModelStyle.SUN)
	sun.light_energy = ModelStyle.SUN_ENERGY
	var elev: float = deg_to_rad(ModelStyle.SUN_ELEVATION)
	var az: float = deg_to_rad(ModelStyle.SUN_AZIMUTH)
	var dir: Vector3 = Vector3(cos(elev) * sin(az), sin(elev), cos(elev) * cos(az))
	_vp.add_child(sun)
	sun.global_transform = Transform3D(Basis.IDENTITY, Vector3.ZERO).looking_at(-dir, Vector3.UP)
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.BLACK
	env.ambient_light_energy = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = env
	_vp.add_child(world)


## A finger counted as down for longer than this is a lost release.
const STUCK_MS: int = 4000


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = true
			_down_since_ms = Time.get_ticks_msec()
		else:
			_touches.erase(touch.index)
	elif event is InputEventMouseButton:
		var click: InputEventMouseButton = event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT:
			_mouse_down = click.pressed
			_down_since_ms = Time.get_ticks_msec()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_touches.clear()
		_mouse_down = false


func _finger_down() -> bool:
	if _touches.is_empty() and not _mouse_down:
		return false
	return Time.get_ticks_msec() - _down_since_ms < STUCK_MS


func _exit_tree() -> void:
	if _task != -1:
		# Same wait as ModelCache.wait_task: the worker may be waiting for the server queue.
		while not WorkerThreadPool.is_task_completed(_task):
			RenderingServer.force_sync()
			OS.delay_usec(100)
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _process(_delta: float) -> void:
	if _task != -1:
		_poll_build()
		return
	if _design_due:
		# Drawn only when no finger is down, so a scroll keeps its frame.
		if not _finger_down():
			_design_due = false
			_render_design()
		return
	if _busy or _queue.is_empty() or _finger_down():
		return
	_busy = true
	_start_next()


## Takes the next job and starts building its model on a worker.
func _start_next() -> void:
	var job: Dictionary = _queue.pop_front()
	var key: String = str(job["key"])
	_queued.erase(key)
	if cache.has(key) or failed.has(key):
		_busy = false
		return
	if job.has("design"):
		if Engine.get_process_frames() - int(last_asked.get(key, -1000)) > STALE_FRAMES:
			# Its card left the screen: drop it, it is asked again if it comes back.
			_busy = false
			return
		_job = job
		_built_design = {}
		_design_started_us = Time.get_ticks_usec()
		var design: TrackDesign = job["design"]
		var look: Dictionary = Looks.resolve_ride(design.ride_def, design.train_look)
		# Lazy tables the worker reads, filled here on the main thread.
		TrackFar.casts_far(look)
		Palette.known("red")
		_task = WorkerThreadPool.add_task(_build_design_job.bind(design, look))
		return
	_job = job
	_built = null
	_task = WorkerThreadPool.add_task(_build_job.bind(str(job["model"]), job["params"] as Dictionary))


## On the worker.
func _build_job(model_id: String, params: Dictionary) -> void:
	# The meshes keep their triangle lists, so the paint and the extras read
	# those and nothing is read back from the server on the worker.
	MeshKit.keep_lists(true)
	_built = ModelRegistry.build(model_id, params, _style)
	MeshKit.keep_lists(false)


## Waits on the worker for a little of this frame, and goes on to the picture when it is done.
## The worker's calls to the rendering server need the main thread to run the queue.
func _poll_build() -> void:
	# One look a frame, no pumping: force_sync() would wait for the graphics
	# chip (about two frames). The worker's calls to the rendering server go
	# through at the end of each frame.
	if not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _job.has("design"):
		_design_due = true
		return
	_render_built()


## The main thread's half: puts the built model in the viewport and keeps the picture.
func _render_built() -> void:
	var job: Dictionary = _job
	var key: String = str(job["key"])
	var result: ModelResult = _built
	_built = null
	if result == null or result.mesh == null or result.mesh.get_surface_count() == 0:
		failed[key] = true
		rendered.emit(key)
		_busy = false
		return
	# A scenery or path item with lights (neon, lamp, lantern) is drawn lit.
	var night: bool = bool(job.get("night_ok", false)) and not result.lights.is_empty()
	if night:
		lit[key] = true
	var box: AABB = _fill_scene(result, night)
	_vp.size = Vector2i(W, H)
	_frame(box)
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	for child: Node in _holder.get_children():
		_holder.remove_child(child)
		child.queue_free()
	_read_back(func(image: Image) -> void: _model_done(key, image))


## A model's picture is back: kept, and the next one may start.
func _model_done(key: String, image: Image) -> void:
	if image == null or image.is_empty():
		failed[key] = true
	else:
		remember(key, ImageTexture.create_from_image(image))
	rendered.emit(key)
	_busy = false


## Reads the viewport's last picture back and hands it to done (null when it
## fails). Without waiting for the graphics chip where the texture's format
## allows: get_image() would hold the main thread until every frame in
## flight is drawn (about 33 ms).
func _read_back(done: Callable) -> void:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	var tex: RID = RenderingServer.texture_get_rd_texture(_vp.get_texture().get_rid()) if rd != null else RID()
	var format: int = rd.texture_get_format(tex).format if tex.is_valid() else -1
	if format != RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM and format != RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB:
		done.call(_vp.get_texture().get_image())
		return
	var size: Vector2i = _vp.size
	rd.texture_get_data_async(tex, 0, func(data: PackedByteArray) -> void:
		var img: Image = null
		if data.size() == size.x * size.y * 4:
			img = Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, data)
		done.call(img))


## Builds the model's nodes in the holder, still. Returns the box around them.
func _fill_scene(result: ModelResult, night: bool = false) -> AABB:
	# Day cards use the picture material, which no clock touches: a card first
	# drawn at night looks the same as one drawn at noon.
	var look: Material = _night_material() if night else day_material()
	var base: MeshInstance3D = MeshInstance3D.new()
	base.mesh = result.mesh
	base.material_override = look
	_holder.add_child(base)
	var box: AABB = result.mesh.get_aabb()
	var holders: Array[Node3D] = []
	var world: Array[Transform3D] = []
	for i: int in result.parts.size():
		var part: Dictionary = result.parts[i]
		var holder: Node3D = Node3D.new()
		var pivot: Transform3D = part.get("pivot", Transform3D.IDENTITY)
		holder.transform = pivot
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = part.get("mesh") as ArrayMesh
		mi.material_override = look
		holder.add_child(mi)
		holders.append(holder)
		var parent: int = int(part.get("parent", -1))
		var xf: Transform3D = pivot
		if parent >= 0 and parent < i:
			xf = world[parent] * pivot
			holders[parent].add_child(holder)
		else:
			_holder.add_child(holder)
		world.append(xf)
		if mi.mesh != null:
			box = box.merge(xf * mi.mesh.get_aabb())
	return box


## The material of a day card: always broad day, whatever the park's clock says.
static func day_material() -> ShaderMaterial:
	return ModelStyle.picture()


## The solid material at full night, whatever the park's clock says: the
## glow and neon finishes shine, the rest takes the moonlit grade. It is a
## copy of the picture material, so the park's own materials never change.
static func _night_material() -> ShaderMaterial:
	if _night_look == null:
		_night_look = ModelStyle.picture().duplicate() as ShaderMaterial
		_night_look.set_shader_parameter("night", 1.0)
		_night_look.set_shader_parameter("night_grade", ModelStyle.night_grade(1.0, false))
	return _night_look


## Aims the camera at the box at the game's angle and sizes the view to fit.
func _frame(box: AABB) -> void:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var yaw: float = deg_to_rad(YAW_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var center: Vector3 = box.get_center()
	_cam.global_transform = Transform3D(Basis.IDENTITY, center + back * 400.0).looking_at(center, Vector3.UP)
	var right: Vector3 = _cam.global_transform.basis.x
	var up: Vector3 = _cam.global_transform.basis.y
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in 8:
		var p: Vector3 = box.get_endpoint(i) - center
		var q: Vector2 = Vector2(p.dot(right), p.dot(up))
		lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
		hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
	var mid: Vector2 = (lo + hi) * 0.5
	_cam.global_position += right * mid.x + up * mid.y
	var aspect: float = float(W) / float(H)
	_cam.size = maxf((hi.y - lo.y), (hi.x - lo.x) / aspect) * 1.04 + 0.1


# Design pictures -------------------------------------------------------------

## The key of a design's picture: its pieces, colors and cars. Work it out
## once per card and pass it to design_texture().
static func design_key(design: TrackDesign) -> String:
	if design == null:
		return ""
	return "design|%s|%d" % [design.id, hash(JSON.stringify(design.to_dict(), "", true))]


## The 3D picture of a whole design when it is ready. Otherwise null, and the
## picture is queued; the service's `rendered` signal says when it arrives.
## Ask every frame while the card is in view: a picture whose card left the
## screen is dropped from the queue.
static func design_texture(from: Node, design: TrackDesign, key: String = "") -> Texture2D:
	if design == null or design.ride_def == null or not design.problem.is_empty():
		return null
	if key.is_empty():
		key = design_key(design)
	if cache.has(key):
		var tex: Texture2D = cache[key]
		cache.erase(key)
		cache[key] = tex
		return tex
	if failed.has(key):
		return null
	if last_asked.size() > 512:
		last_asked.clear()
	last_asked[key] = Engine.get_process_frames()
	if not available():
		return null
	service(from).enqueue_design(key, design)
	return null


## Queues a design picture, at the front like a model picture.
func enqueue_design(key: String, design: TrackDesign) -> void:
	var frame: int = Engine.get_process_frames()
	if frame != _batch_frame:
		_batch_frame = frame
		_batch_at = 0
	if (_task != -1 or _design_due) and str(_job.get("key", "")) == key:
		return
	if _queued.has(key):
		return
	_queued[key] = true
	_queue.insert(mini(_batch_at, _queue.size()), {"key": key, "design": design})
	_batch_at += 1


## On the worker.
func _build_design_job(design: TrackDesign, look: Dictionary) -> void:
	_built_design = build_design_picture(design, look)


## Everything a design picture needs, made off the main thread: the track,
## supports and station as one mesh (the bold middle zoom track where the
## look has one, which reads better at card size and costs far fewer
## triangles), the cars of one train on the first hill, and the camera.
## Returns {} when there is nothing to draw. look: Looks.resolve_ride() of the
## design. Reads the design only.
static func build_design_picture(design: TrackDesign, look: Dictionary) -> Dictionary:
	var def: RideDef = design.ride_def if design != null else null
	if def == null:
		return {}
	# Flat ground at the platform, the track laid out on it.
	const EDGE: int = 3
	var box: Rect2i = design.box
	var world: World = World.new()
	var ground: int = 8 + maxi(0, -design.low)
	world.setup(mini(box.size.x + EDGE * 2, World.MAX_SIZE), mini(box.size.y + EDGE * 2, World.MAX_SIZE), ground)
	var station: Vector2i = Vector2i(EDGE, EDGE) - box.position
	var t: TrackRide = TrackRide.new()
	t.setup(def, station, ground, 0, design.station_length)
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
	if t.segments.is_empty():
		return {}
	var kit: MeshKit = MeshKit.new()
	var bold: bool = TrackFar.handles(look)
	for seg: TrackSegment in t.segments:
		var parts: Array = []
		if bold and seg.flags & TrackSegment.FLAG_STATION == 0:
			parts = [TrackFar.build(seg, look, world, TrackFar.MID)]
		else:
			parts = TrackLooks.build_segment(seg, look, world)
		for part: Variant in parts:
			var from: int = kit.verts.size()
			kit.append_kit(part as MeshKit)
			TrackPaint.mark_track(kit, look, from)
	var out: Dictionary = {"mesh": kit.build(false), "tris": kit.tri_count(), "cars": [], "paint": ModelStyle.paint_code(design.paint), "lums": TrackPaint.lum_of(look)}
	# One train with its front just over the first hill.
	var train: String = str(look.get("train", "sleek"))
	t.cars = clampi(design.cars, 1, 12)
	@warning_ignore("integer_division")
	var per_car: int = t.seats_per_train() / maxi(1, t.cars)
	# The cars keep their triangle lists, so marking their paint reads no
	# mesh back from the server (that would hold the main thread up).
	MeshKit.keep_lists(true)
	var front_mesh: ArrayMesh = TrackPaint.mark_car(TrainCars.build(look, TrainCars.FRONT, per_car)["mesh"] as ArrayMesh, look)
	var middle: ArrayMesh = TrackPaint.mark_car(TrainCars.build(look, TrainCars.MIDDLE, per_car)["mesh"] as ArrayMesh, look)
	var rear: ArrayMesh = middle
	if TrainCars.has_rear(train):
		rear = TrackPaint.mark_car(TrainCars.build(look, TrainCars.REAR, per_car)["mesh"] as ArrayMesh, look)
	MeshKit.keep_lists(false)
	for m: ArrayMesh in [front_mesh, middle, rear]:
		MeshKit.drop_lists(m)
	var head: float = _first_hill(t)
	var points: PackedVector3Array = PackedVector3Array()
	for c: int in t.cars:
		var xf: Transform3D = TrackView.car_frame(t.frame_at_distance(head - (float(c) + 0.5) * TrackRide.CAR_LENGTH), train)
		# A little bigger than life, as vehicles are when the camera is out.
		xf.basis = xf.basis * Basis.from_scale(Vector3(1.7, 1.7, 1.25))
		var mesh: ArrayMesh = middle
		if c == 0 or TrainCars.all_front(train):
			mesh = front_mesh
		elif c == t.cars - 1:
			mesh = rear
		(out["cars"] as Array).append([mesh, xf])
		points.append(xf.origin)
	# The side that fills the card best, the train toward the camera on a tie.
	var step: int = maxi(1, kit.verts.size() / 4000)
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	for i: int in range(0, kit.verts.size(), step):
		var v: Vector3 = kit.verts[i]
		points.append(v)
		lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.z))
		hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.z))
	var stage: Array = _stage(Rect2(lo, hi - lo), float(ground) + 0.03)
	out["stage"] = stage[0]
	points.append_array(stage[1] as PackedVector3Array)
	var train_at: Vector3 = points[0]
	var best: Array = []
	for k: int in 4:
		var yaw: float = deg_to_rad(YAW_DEG + 90.0 * float(k))
		var view: Array = _design_view(points, yaw)
		var near: float = train_at.dot(view[0].basis.z)
		if best.is_empty() or float(view[1]) < float(best[1]) * 0.94 or (float(view[1]) < float(best[1]) * 1.06 and near > float(best[2])):
			best = [view[0], view[1], near]
	out["cam"] = best[0]
	out["size"] = best[1]
	# The sun's shadow reaches from the camera past the far side of the ride.
	var depth: float = 0.0
	var cam: Transform3D = best[0]
	for p: Vector3 in points:
		depth = maxf(depth, (p - cam.origin).dot(-cam.basis.z))
	out["shade_reach"] = depth + 10.0
	return out


## The grass patch under a ride: a rounded rectangle round area (meters, on
## the ground) at height y, solid inside and fading into the card's color,
## with a floor of that color round it.
## Returns [ArrayMesh, the outer edge of the fade's points].
static func _stage(area: Rect2, y: float) -> Array:
	var grass: Color = Color(STAGE_GRASS).srgb_to_linear()
	var inner: Rect2 = area.grow(STAGE_MARGIN - 1.0)
	var corners: Array[Vector2] = [inner.position + inner.size, Vector2(inner.position.x, inner.end.y), inner.position, Vector2(inner.end.x, inner.position.y)]
	var rim: Array[Vector2] = []
	var dirs: Array[Vector2] = []
	for c: int in 4:
		for k: int in 5:
			var a: float = PI * 0.5 * (float(c) + float(k) / 4.0)
			dirs.append(Vector2(cos(a), sin(a)))
			rim.append(corners[c])
	var verts: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var outer: PackedVector3Array = PackedVector3Array()
	var mid: Vector3 = Vector3(inner.get_center().x, y, inner.get_center().y)
	var clear: Color = DESIGN_CARD.srgb_to_linear()
	var fade: float = STAGE_FADE + STAGE_FADE_K * maxf(area.size.x, area.size.y)
	for i: int in rim.size():
		var j: int = (i + 1) % rim.size()
		var a0: Vector3 = Vector3(rim[i].x + dirs[i].x, y, rim[i].y + dirs[i].y)
		var a1: Vector3 = Vector3(rim[j].x + dirs[j].x, y, rim[j].y + dirs[j].y)
		var b0: Vector3 = a0 + Vector3(dirs[i].x, 0.0, dirs[i].y) * fade
		var b1: Vector3 = a1 + Vector3(dirs[j].x, 0.0, dirs[j].y) * fade
		var f0: Vector3 = b0 + Vector3(dirs[i].x, 0.0, dirs[i].y) * STAGE_FLOOR
		var f1: Vector3 = b1 + Vector3(dirs[j].x, 0.0, dirs[j].y) * STAGE_FLOOR
		outer.append(b0)
		# The middle as a fan, the soft edge as a strip, then the floor
		# (drawn from both sides, so the winding does not matter).
		for v: Vector3 in [mid, a1, a0, a0, a1, b1, a0, b1, b0, b0, b1, f1, b0, f1, f0]:
			verts.append(v)
		for c: Color in [grass, grass, grass, grass, grass, clear, grass, clear, clear, clear, clear, clear, clear, clear, clear]:
			cols.append(c)
	var norms: PackedVector3Array = PackedVector3Array()
	norms.resize(verts.size())
	norms.fill(Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh: ArrayMesh = MeshKit.serial_mesh([[Mesh.PRIMITIVE_TRIANGLES, arrays]])
	return [mesh, outer]


## The stage's material (shaders/stage.gdshader): the mesh's colors, its
## edge see-through, the ride's shadow on it.
static func _stage_material() -> ShaderMaterial:
	if _stage_look == null:
		_stage_look = ShaderMaterial.new()
		_stage_look.shader = STAGE_SHADER
		_stage_look.set_shader_parameter("shadow_strength", STAGE_SHADOW)
	return _stage_look


## Meters along the track to the top of the first hill: the end of the first
## lift run, else the highest point.
static func _first_hill(t: TrackRide) -> float:
	var at: float = 0.0
	var lifting: bool = false
	var top: float = -INF
	var top_at: float = 0.0
	for seg: TrackSegment in t.segments:
		if seg.flags & TrackSegment.FLAG_LIFT:
			lifting = true
		elif lifting:
			return at + 1.0
		for k: int in 5:
			var d: float = seg.length * float(k) / 4.0
			var h: float = seg.position_at(d).y
			if h > top:
				top = h
				top_at = at + d
		at += seg.length
	if lifting:
		return at
	return top_at + 1.0


## The camera at the game's angle turned by yaw, and the view size that fits
## the points: [Transform3D, size].
static func _design_view(points: PackedVector3Array, yaw: float) -> Array:
	var pitch: float = deg_to_rad(PITCH_DEG)
	var back: Vector3 = Vector3(cos(pitch) * sin(yaw), sin(pitch), cos(pitch) * cos(yaw))
	var basis: Basis = Basis.looking_at(-back, Vector3.UP)
	var lo: Vector3 = Vector3(INF, INF, INF)
	var hi: Vector3 = Vector3(-INF, -INF, -INF)
	for p: Vector3 in points:
		var q: Vector3 = Vector3(p.dot(basis.x), p.dot(basis.y), p.dot(back))
		lo = Vector3(minf(lo.x, q.x), minf(lo.y, q.y), minf(lo.z, q.z))
		hi = Vector3(maxf(hi.x, q.x), maxf(hi.y, q.y), maxf(hi.z, q.z))
	var aspect: float = float(DESIGN_W) / float(DESIGN_H)
	var size: float = maxf(hi.y - lo.y, (hi.x - lo.x) / aspect) * 1.08 + 1.0
	var origin: Vector3 = basis.x * (lo.x + hi.x) * 0.5 + basis.y * (lo.y + hi.y) * 0.5 + back * (hi.z + 60.0)
	return [Transform3D(basis, origin), size]


## The main thread's part: the built meshes go up, are drawn once, read back
## and freed.
func _render_design() -> void:
	var job: Dictionary = _job
	var key: String = str(job["key"])
	var made: Dictionary = _built_design
	_built_design = {}
	if made.is_empty():
		failed[key] = true
		rendered.emit(key)
		_busy = false
		return
	var t0: int = Time.get_ticks_usec()
	var look: Material = day_material()
	var meshes: Array = [[made["mesh"], Transform3D.IDENTITY]]
	meshes.append_array(made["cars"] as Array)
	for entry: Array in meshes:
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = entry[0] as ArrayMesh
		mi.transform = entry[1] as Transform3D
		mi.material_override = look
		_holder.add_child(mi)
		mi.set_instance_shader_parameter("paint_code", float(made["paint"]))
		mi.set_instance_shader_parameter("paint_lum", made["lums"] as Vector4)
	_step("nodes", t0)
	var ts: int = Time.get_ticks_usec()
	if made.has("stage"):
		var st: MeshInstance3D = MeshInstance3D.new()
		st.mesh = made["stage"] as ArrayMesh
		st.material_override = _stage_material()
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_holder.add_child(st)
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = float(made.get("shade_reach", 200.0))
	_vp.size = Vector2i(DESIGN_W, DESIGN_H)
	_cam.global_transform = made["cam"] as Transform3D
	_cam.size = float(made["size"])
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_step("size", ts)
	var main_us: int = Time.get_ticks_usec() - t0
	made.clear()
	await RenderingServer.frame_post_draw
	var t1: int = Time.get_ticks_usec()
	_sun.shadow_enabled = false
	for child: Node in _holder.get_children():
		_holder.remove_child(child)
		child.free()
	var ts2: int = _step("free", t1)
	_design_main_us = maxi(main_us, Time.get_ticks_usec() - t1)
	_read_back(func(image: Image) -> void: _design_done(key, image, _design_main_us))
	_step("read back", ts2)


## The picture is back: kept, and the next one may start.
func _design_done(key: String, image: Image, main_us: int) -> void:
	var t: int = Time.get_ticks_usec()
	if image == null or image.is_empty():
		failed[key] = true
	else:
		remember(key, ImageTexture.create_from_image(image))
	var now: int = _step("texture", t)
	design_main_us_most = maxi(design_main_us_most, maxi(main_us, now - t))
	design_total_us_most = maxi(design_total_us_most, now - _design_started_us)
	designs_drawn += 1
	_job = {}
	rendered.emit(key)
	_busy = false


static func _step(name: String, since: int) -> int:
	var now: int = Time.get_ticks_usec()
	design_step_us[name] = maxi(int(design_step_us.get(name, 0)), now - since)
	return now
