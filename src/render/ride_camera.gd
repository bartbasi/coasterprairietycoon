# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends Node3D
## The ride camera (DESIGN 22.6, UX 12): a perspective camera in a rider's
## seat. On a tracked ride it sits in the front seat of a car and follows the
## train the simulation runs; on a flat ride it sits in one of the model's
## seats. It reads the simulation and never changes it. ParkView owns it,
## calls update() each frame after the ride views have moved, and switches the
## world to a level view while it rides (sky by direction, haze by distance,
## shadows split near the eye), putting everything back on leave.
##
## Feel: the view follows the track's bank and turns upright to the track
## through loops; the field of view widens a little with speed; wooden track
## shakes a little. Reduce motion (DESIGN 21.5): no shake, no widening, roll
## held within 30 degrees, slower smoothing, the horizon held level on flat
## rides and the look around return is a cut.
##
## Smoothing on tracked rides runs on game time, so the view lags the track by
## the same distance at every game speed and holds still while paused. The
## flat ride turn limit runs on real time, because it is there for comfort.
##
## On a tracked ride the head sways a few centimeters with the forces: out of
## a turn, down in a dip, up over a crest. It only moves, never turns, so the
## view never rolls faster than the car. Not with reduce motion.
##
## Getting on and off: the camera swoops from the park view down into the
## seat (SWOOP_IN_S) and back up to the park view (SWOOP_OUT_S), starting
## and ending exactly where the park camera shows the park. With reduce
## motion there is no swoop: the view comes up from dark (FADE_S).

const TrackView = preload("res://src/render/track_view.gd")
const TrackExtras = preload("res://src/render/track_extras.gd")
const RideView = preload("res://src/render/ride_view.gd")
const Looks = preload("res://src/models/trains/registry.gd")
const TrainCars = preload("res://src/models/trains/train_cars.gd")
const RideFx = preload("res://src/render/ride_fx.gd")
const CrowdView = preload("res://src/render/crowd_view.gd")
const SeatPicks = preload("res://src/render/seat_picks.gd")
const RideCockpit = preload("res://src/render/ride_cockpit.gd")

const NEAR: float = 0.05
## On a flat ride the near plane sits this far out: a lap bar, a bench back,
## a rim or a pole right at the rider's nose is not drawn, so it never
## fills the picture. Coasters keep NEAR (the track and the car ahead are
## close and wanted).
const FLAT_NEAR: float = 1.2
const FAR: float = 1100.0
## Haze by distance from the eye: starts and is full at these meters.
const HAZE_START: float = 160.0
const HAZE_END: float = 950.0
## Sun shadows reach this far from the eye, in two splits.
const SHADOW_DISTANCE: float = 140.0
const SHADOW_SPLIT: float = 0.18
## The eye above the rider's hips, and forward of them, in seat space.
const EYE_UP: float = 0.84
const EYE_FWD: float = 0.1
## In any car but the first the eye sits this much higher, so it looks over
## the heads of the riders in the car ahead to the track.
const EYE_BEHIND: float = 0.25
## A monorail's eye: at window height, just ahead of the front car's
## windscreen (src/models/trains/ride_cars.gd _monorail()).
## A flat ride's seat is passed over when its own part stands within this
## many meters of the eye, straight ahead; at most this many are tried.
const FACE_REACH: float = 0.9
const SEAT_TRIES: int = 24
## A seat with nothing of the ride this far ahead is taken first.
const FAR_VIEW_M: float = 2.5
## A flat ride seat with a rider's head straight ahead within HEADS_AHEAD_M
## (a row in front), or the ride's own model there (a tub's rim): the eye
## sits EYE_OVER_HEADS higher and looks over them.
const HEADS_AHEAD_M: float = 1.6
const EYE_OVER_HEADS: float = 0.25
const EYE_SHIFTS: PackedVector3Array = [Vector3(0.22, 0.0, 0.0), Vector3(-0.22, 0.0, 0.0), Vector3(0.0, 0.18, 0.0), Vector3(0.22, 0.18, 0.0), Vector3(-0.22, 0.18, 0.0)]
const CABIN_EYE_Y: float = 1.4
const CABIN_EYE_Z: float = -2.2
## Tracked rides look a little down, so the car front and the track ahead show.
const EYE_PITCH_DEG: float = -6.0
## Horizontal field of view at rest, and how much it widens at speed.
const HFOV_DEG: float = 86.0
const HFOV_WIDEN_DEG: float = 12.0
const WIDEN_FROM: float = 6.0
const WIDEN_FULL: float = 28.0
## The vertical field of view stays inside this range on any screen shape.
const VFOV_MIN_DEG: float = 46.0
const VFOV_MAX_DEG: float = 72.0
## Look around (UX 12).
const LOOK_YAW_MAX_DEG: float = 60.0
const LOOK_PITCH_MAX_DEG: float = 30.0
const LOOK_DEG_PER_DP: float = 0.25
const LOOK_RETURN_S: float = 0.3
## Reduce motion keeps the roll inside this.
const ROLL_LIMIT_REDUCED_DEG: float = 30.0
## Orientation smoothing on tracked rides, in game seconds.
const SMOOTH_S: float = 0.035
const SMOOTH_REDUCED_S: float = 0.22
const FOV_SMOOTH_S: float = 0.6
## Flat rides: the fastest the view may turn (radians per real second), how
## fast it settles back to facing the seat's way, and how much of the seat's
## tilt it shows. Up to the limit the view stays locked to the seat's way
## (and its picked look). A seat turning faster than that turns the view at
## the limit toward the ride's middle instead, so the ride stays in the
## picture: a car or the middle that stands still in the frame keeps a spin
## comfortable, where free drift would carry the ride out of view.
const FLAT_TURN_CAP: float = 2.4
const FLAT_TURN_CAP_REDUCED: float = 0.6
## How the seat's own turn rate is smoothed (seconds), and the share of the
## limit from which the view starts to look toward the middle (full at the
## limit).
const FLAT_RATE_S: float = 0.3
const FLAT_MID_FROM: float = 0.8
## Nearer the middle than this (meters, flat), the view keeps the seat's way.
const FLAT_MID_NEAR_M: float = 1.5
const FLAT_PULL_S: float = 0.8
const FLAT_TILT: float = 0.6
const FLAT_TILT_MAX_DEG: float = 35.0
const FLAT_SMOOTH_S: float = 0.3
## Flat rides offer at most this many seats to switch between.
const FLAT_SEAT_CHOICES: int = 8
## Wooden track shake at full strength (from 22 m/s).
const SHAKE_M: float = 0.012
const SHAKE_DEG: float = 0.45
const SHAKE_FULL: float = 22.0
## The head's sway: meters per m/s2 sideways and up, the most it moves, and
## how fast the forces and the head follow, in game seconds.
const SWAY_SIDE: float = 0.004
const SWAY_UP: float = 0.0025
const SWAY_MAX: float = 0.07
const SWAY_MAX_UP: float = 0.05
const SWAY_VEL_S: float = 0.12
const SWAY_S: float = 0.18
## Above the ground, the eye keeps at least this high (a car low in a bank).
const EYE_GROUND_MIN: float = 0.25
## The swoop: real seconds in and out, and how far back along the park
## camera's view it starts, in meters (far enough that the narrow view there
## looks like the flat park view).
const SWOOP_IN_S: float = 0.75
const SWOOP_OUT_S: float = 0.5
const SWOOP_BACK_M: float = 240.0
## How much further back the haze starts and ends, per meter the camera is
## from the seat in a swoop.
const SWOOP_HAZE_K: float = 3.0
## Reduce motion: the view comes up from this dark color in FADE_S.
const FADE_S: float = 0.3
const FADE_COLOR: Color = Color(0.04, 0.05, 0.09)
## Spread over the first frames of a ride: lights given to the trails and
## near grass tiles worked out, per frame.
const WARM_GLOWS: int = 512
const WARM_GRASS: int = 16
## Riders this close to the eye's seat are not drawn (the camera is their head).
## A spinning car hides the riders right beside too. HIDE_RADIUS_FLAT and
## NEAR_SIGHT_M size the seat check at the start of a flat ride (a head
## close ahead takes another seat).
const HIDE_RADIUS: float = 0.25
const HIDE_RADIUS_SPIN: float = 0.65
const HIDE_RADIUS_FLAT: float = 1.1
const NEAR_SIGHT_M: float = 0.5
## A person is drawn whole or not at all. On a flat ride the near plane
## (FLAT_NEAR) cuts away whatever in view is less deep than it, so a rider
## with any part (BODY_POINTS, each BODY_R round) in that cut (cuts_rider(),
## at the widest view) is left out whole. They come back only once every
## part is farther than the cut reaches in any direction, plus UNHIDE_M
## (clear_reach()): a neighbor that stays near stays hidden for the ride,
## and one near the limit never flickers.
const BODY_POINTS: PackedVector3Array = [
	Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.84, 0.0), Vector3(0.0, 1.02, 0.0),
	Vector3(0.22, 0.5, 0.0), Vector3(-0.22, 0.5, 0.0), Vector3(0.0, 0.05, -0.42), Vector3(0.0, -0.42, -0.48),
]
const BODY_R: float = 0.15
const UNHIDE_M: float = 0.35
## A hidden rider is known again by where they sit in the eye's seat; one
## that moves (another car) is followed from frame to frame.
const SAME_SPOT_M: float = 0.2
## The front of a car close ahead of the eye (a tall dash, an engine's cab)
## must sit at least this far below level (tangent of about 17 degrees),
## within this far ahead and this far to either side; the eye rises up to
## EYE_LIFT_MAX to see over it.
const CLEAR_TAN: float = 0.3
const CLEAR_AHEAD: float = 1.2
const CLEAR_SIDE: float = 0.45
## Farther along the car, out to CLEAR_FAR (an engine's smokestack), parts
## must sit at least a little below level (about 5 degrees), so they stay
## under the horizon.
const CLEAR_TAN_FAR: float = 0.08
const CLEAR_FAR: float = 3.2
const EYE_LIFT_MAX: float = 0.45
## The eye sits between the two middle seats of the front row when they are
## this close to the middle (meters out); farther out it takes one seat.
const PAIR_MAX_X: float = 0.7

## Eye lifts already worked out, by look, car part and seats per car.
static var _lifts: Dictionary[String, float] = {}
## Triangle bounds of car meshes (see _car_boxes()), and the triangles.
static var _boxes: Dictionary[String, PackedVector3Array] = {}
static var _tris: Dictionary[String, PackedVector3Array] = {}
## A part of the car this close ahead of the eye (meters) and this close to
## its line, at eye height, is in the rider's face (face_blocked()).
const FACE_AHEAD: float = 0.6
const FACE_SIDE: float = 0.15
## face_blocked() looks along lines this far apart across that window.
const FACE_STEP: float = 0.05

## Set from the reduce motion setting before start().
var reduce_motion: bool = false
var active: bool = false
var ride_id: int = 0
## Index into the ride's seat choices (see seat_count()).
var seat: int = 0
var camera: Camera3D
## Riders whose seat is inside this sphere are hidden while riding.
var hide_point: Vector3 = Vector3.ZERO
var hide_radius: float = 0.0
## Flat rides: the eye's seat this frame, and where the neighbors hidden so
## far sit in it (see NEAR_SIGHT_M).
var _hide_seat: Transform3D = Transform3D.IDENTITY
var _hidden_spots: PackedVector3Array = PackedVector3Array()
## Meters per second the eye moves along, for a speed readout.
var speed_mps: float = 0.0

var _tracked: bool = false
## The rider's own car from the front seat (RideCockpit.build()), {} for
## none, and how far its cockpit is sunk now so the track ahead shows.
## ParkView hands both to TrackView.set_eye_car().
var cockpit: Dictionary = {}
var cockpit_sink: float = 0.0
## The eye in the car's space, for the cockpit.
var _eye_local: Vector3 = Vector3.ZERO
## Cockpits made, by look key, part, seat count and eye.
static var _cockpits: Dictionary[String, Dictionary] = {}
var _train: int = 0
var _car: int = 0
var _seat_local: Transform3D = Transform3D.IDENTITY
## How far the eye rises over the usual head height to see over the car's
## front (see eye_lift()).
var _eye_lift: float = 0.0
var _train_look: String = ""
var _wood: bool = false
var _flat_seat: int = 0
## The flat seat's own lean (pitch, roll), taken off its tilt.
var _flat_lean: Vector2 = Vector2.ZERO
## A small move of the eye in the seat's space, when every seat tried looks
## straight at something (EYE_SHIFTS): the first that sees past it.
var _flat_shift: Vector3 = Vector3.ZERO
## The picked look of a flat ride seat (SeatPicks.look()), radians: turned
## to the left from the seat's way, and tipped down, so a seat facing out
## from the ride still has some of the ride in the picture.
var _flat_turn: float = 0.0
var _flat_down: float = 0.0
## A seat shut in while the ride stands (SeatPicks.shut_in()): the eye
## goes out over the ride between runs, _out from 0 (in the seat) to 1.
var _shut_in: bool = false
var _out: float = 0.0
var _still_s: float = 0.0
var _seat_last: Vector3 = Vector3.ZERO
## A seat slower than STILL_MPS for STILL_S seconds counts as standing.
const STILL_MPS: float = 0.1
const STILL_S: float = 0.8
## How long the eye takes to go out or come back, seconds; how high over
## the ride's top and how far out from its middle it goes.
const OUT_EASE_S: float = 1.2
const OUT_OVER_M: float = 2.5
const OUT_SIDE_M: float = 3.0
var _fresh: bool = true
var _q: Quaternion = Quaternion.IDENTITY
var _hfov: float = HFOV_DEG
var _look: Vector2 = Vector2.ZERO
var _look_held: bool = false
var _look_from: Vector2 = Vector2.ZERO
var _look_t: float = 1.0
var _last_time: float = -1.0
var _last_eye: Vector3 = Vector3.ZERO
var _flat_yaw: float = 0.0
var _seat_yaw_prev: float = 0.0
## The ride's middle (its box) and the seat's smoothed turn rate, radians a
## second: past the limit the view looks toward the middle.
var _flat_mid: Vector3 = Vector3.ZERO
var _flat_has_mid: bool = false
var _seat_rate: float = 0.0
var _target_prev: float = 0.0
var _flat_tilt: Vector2 = Vector2.ZERO
var _saved: Dictionary = {}
var _lighting: Node3D
## Wind, light trails and the rider's hands (src/render/ride_fx.gd).
var fx: RideFx
var _lights: PackedVector3Array = PackedVector3Array()
var _light_colors: PackedColorArray = PackedColorArray()
## The index in ride.riders of the seat the eye sits on (tracked rides).
var _rider_index: int = -1
## Boat hire: the boat seat choice 0 sits in, picked on start() as one out on
## the water, so the ride along does not begin tied up at the dock.
var _boat_base: int = 0
## 1 while the eye moves the way it faces, -1 while it moves back (a
## shuttle's way home, or seats that face back).
var _facing_way: float = 1.0
## The start's work spread over frames (_warm_step()): the park whose
## coasters' bulbs are still to add, their ride ids, the next one, and how
## many lights the trails have.
var _warm_park: Park
var _warm_ids: PackedInt32Array = PackedInt32Array()
var _warm_k: int = 0
var _warm_glow: int = 0
## The rider's eye as last placed (eye()); the camera shows it once any
## swoop is over.
var _placed: Transform3D = Transform3D.IDENTITY
var _world: World
## Sway state (see _sway_offset()).
var _sway_last: Vector3 = Vector3.ZERO
var _sway_vel: Vector3 = Vector3.ZERO
var _sway: Vector2 = Vector2.ZERO
## The swoop in: 0 to 1, from where, and the tangent of half the vertical
## field of view there.
var _swoop: float = 1.0
var _swoop_from: Transform3D = Transform3D.IDENTITY
var _swoop_tan: float = 0.1
## True while the camera swoops back up after stop(); not riding any more.
var leaving: bool = false
var _out_t: float = 0.0
var _out_from: Transform3D = Transform3D.IDENTITY
var _out_tan: float = 0.5
var _fade_layer: CanvasLayer
var _fade: ColorRect
var _fade_t: float = 1.0


func _init() -> void:
	camera = Camera3D.new()
	camera.name = "RideCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = NEAR
	camera.far = FAR
	camera.current = false
	add_child(camera)
	fx = RideFx.new()
	add_child(fx)
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 100
	_fade_layer.visible = false
	add_child(_fade_layer)
	_fade = ColorRect.new()
	_fade.color = FADE_COLOR
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_layer.add_child(_fade)
	set_process(false)


## The park view is going away while riding (leaving the park screen): put
## the shared materials back, so the next park draws its haze right.
func _exit_tree() -> void:
	stop()
	finish_leave()


## The fade up from dark (reduce motion), on real frames.
func _process(delta: float) -> void:
	_fade_t = minf(1.0, _fade_t + delta / FADE_S)
	_fade.color.a = 1.0 - _fade_t * _fade_t
	if _fade_t >= 1.0:
		_fade_layer.visible = false
		set_process(false)


func _fade_up() -> void:
	_fade_t = 0.0
	_fade.color.a = 1.0
	_fade_layer.visible = true
	set_process(true)


## True when the ride can be ridden now: open (or testing) with a train on a
## closed circuit, or a flat ride whose model has seats.
static func can_ride(park: Park, rides: RideView, id: int) -> bool:
	if park == null:
		return false
	var ride: Ride = park.rides.ride(id)
	if ride == null or ride.def == null:
		return false
	if ride.state != Ride.State.OPEN and ride.state != Ride.State.TESTING:
		return false
	if ride.track != null:
		return not ride.track.segments.is_empty() and not ride.track.trains.is_empty() and ride.track.is_circuit_complete()
	return rides != null and not rides.seat_transforms(id).is_empty()


## How many seats the player can switch between: one per car of every train,
## front car of the first train first; or up to FLAT_SEAT_CHOICES model seats.
static func seat_count(park: Park, rides: RideView, id: int) -> int:
	var ride: Ride = park.rides.ride(id) if park != null else null
	if ride == null:
		return 0
	if ride.track != null:
		return ride.track.trains.size() * maxi(1, ride.track.cars)
	if ride.boats != null:
		# One seat a boat, for the boats of the fleet (hulls past it are hidden).
		return mini(park.rides.boat_count(ride), FLAT_SEAT_CHOICES)
	var n: int = rides.seat_transforms(id).size() if rides != null else 0
	return mini(n, FLAT_SEAT_CHOICES)


## Starts riding. lighting is the park's LightingView, switched to the level
## view here and back in stop(). Returns false when the ride cannot be ridden.
## from is the park camera and focus its focus point: the view swoops from
## there into the seat (or comes up from dark with reduce motion).
func start(park: Park, rides: RideView, lighting: Node3D, id: int, choice: int, from: Camera3D = null, focus: Vector3 = Vector3.INF) -> bool:
	if not can_ride(park, rides, id):
		return false
	finish_leave()
	var count: int = seat_count(park, rides, id)
	if count <= 0:
		return false
	ride_id = id
	seat = posmod(choice, count)
	_boat_base = _boat_out(park, park.rides.ride(id))
	_configure(park, rides)
	camera.near = NEAR if _tracked else FLAT_NEAR
	_swoop = 1.0
	if not active:
		_enter_world(lighting)
		if from != null and from.projection == Camera3D.PROJECTION_ORTHOGONAL:
			if reduce_motion:
				_fade_up()
			else:
				var pose: Array = _ortho_pose(from, focus)
				_swoop_from = pose[0]
				_swoop_tan = pose[1]
				_swoop = 0.0
				fx.visible = false
	active = true
	_fresh = true
	_look = Vector2.ZERO
	_look_held = false
	_look_t = 1.0
	_last_time = -1.0
	speed_mps = 0.0
	camera.current = true
	_start_fx()
	return true


## How much the cockpit is squeezed toward the eye's height: 1 in the
## tallest view, less in a short wide one (a phone, the Fold's cover screen),
## so its top edge stays about a fifth of the way up from the bottom.
func cockpit_squash() -> float:
	return squash_for(camera.fov)


## cockpit_squash() for a vertical field of view in degrees.
static func squash_for(fov_deg: float) -> float:
	var pitch: float = deg_to_rad(-EYE_PITCH_DEG)
	var want: float = tan(pitch + atan(0.6 * tan(deg_to_rad(fov_deg) * 0.5)))
	var full: float = tan(pitch + atan(0.6 * tan(deg_to_rad(VFOV_MAX_DEG) * 0.5)))
	return clampf(want / full, 0.5, 1.0)


## The share of the picture's height the cockpit's top always keeps above
## the bottom edge, however far it sinks.
const COCKPIT_KEEP: float = 0.08


## The eye in its car's space.
func eye_local() -> Vector3:
	return _eye_local


## True once the eye has come down into the seat (the swoop is over).
func seated() -> bool:
	return active and _swoop >= 1.0


## The train and car the eye rides in, on a tracked ride.
func eye_train() -> int:
	return _train


func eye_car() -> int:
	return _car


## Moves to the next seat choice, wrapping round.
func next_seat(park: Park, rides: RideView) -> void:
	if not active:
		return
	var count: int = seat_count(park, rides, ride_id)
	if count <= 0:
		return
	seat = (seat + 1) % count
	_configure(park, rides)
	_fresh = true
	_start_fx()


## Stops riding. The caller makes its own camera current again. With to,
## the park camera, the view swoops back up to it first: leaving stays true
## and the caller calls update_leave() each frame until it returns true. With
## reduce motion, or without swoop, it comes up from dark instead. Without to
## it is a cut.
func stop(to: Camera3D = null, swoop: bool = true) -> void:
	if not active:
		return
	active = false
	ModelStyle.set_underground_eye(Vector3.ZERO, 0.0)
	fx.stop()
	fx.visible = true
	hide_radius = 0.0
	if to != null:
		if reduce_motion or not swoop:
			_fade_up()
		else:
			leaving = true
			_out_t = 0.0
			_out_from = _camera_xf()
			_out_tan = tan(deg_to_rad(camera.fov) * 0.5)
			return
	camera.current = false
	_leave_world()


## Per frame while leaving: moves the view up toward the park camera to,
## whose focus point is focus. Returns true when it has arrived, the world is
## back to the park view and the caller should make to current.
func update_leave(delta: float, to: Camera3D, focus: Vector3) -> bool:
	if not leaving:
		return true
	_out_t = minf(1.0, _out_t + delta / SWOOP_OUT_S)
	var pose: Array = _ortho_pose(to, focus)
	var to_xf: Transform3D = pose[0]
	var e: float = smoothstep(0.0, 1.0, _out_t)
	var q: Quaternion = _out_from.basis.get_rotation_quaternion().slerp(to_xf.basis.get_rotation_quaternion(), e)
	var at: Vector3 = _out_from.origin.lerp(to_xf.origin, e)
	var t: float = lerpf(_out_tan, float(pose[1]), 1.0 - pow(1.0 - _out_t, 3.0))
	_place_camera(Transform3D(Basis(q), at))
	camera.fov = clampf(rad_to_deg(2.0 * atan(t)), 1.0, 170.0)
	_reach(at.distance_to(_out_from.origin))
	if _out_t >= 1.0:
		finish_leave()
		return true
	return false


func _camera_xf() -> Transform3D:
	return camera.global_transform if camera.is_inside_tree() else camera.transform


func _place_camera(xf: Transform3D) -> void:
	if camera.is_inside_tree():
		camera.global_transform = xf
	else:
		camera.transform = xf


## Ends a swoop back up at once (a new park, or riding again).
func finish_leave() -> void:
	if not leaving:
		return
	leaving = false
	camera.current = false
	_leave_world()


## A perspective view that looks like an orthographic camera's: on its view
## line SWOOP_BACK_M back from the focus, with a field of view that shows
## the same height there. [Transform3D, tangent of half the vertical view].
static func _ortho_pose(cam: Camera3D, focus: Vector3) -> Array:
	var xf: Transform3D = cam.global_transform if cam.is_inside_tree() else cam.transform
	var back: Vector3 = xf.basis.z.normalized()
	var on_line: Vector3 = xf.origin
	if focus.is_finite():
		on_line = xf.origin - back * (focus - xf.origin).dot(-back)
	var half_h: float = maxf(cam.size, 1.0) * 0.5
	return [Transform3D(xf.basis.orthonormalized(), on_line + back * SWOOP_BACK_M), half_h / SWOOP_BACK_M]


## Pushes the haze and the sun's shadow reach out by extra meters, while the
## camera is that far from the seat in a swoop, so neither jumps.
func _reach(extra: float) -> void:
	# While flying in from far off the haze stays well back (SWOOP_HAZE_K
	# times the distance), so the first moment is not a pale wash.
	ModelStyle.set_view_haze(HAZE_START + extra * SWOOP_HAZE_K, HAZE_END + extra * SWOOP_HAZE_K)
	var sun: DirectionalLight3D = _saved.get("sun") as DirectionalLight3D
	if sun != null and is_instance_valid(sun):
		sun.directional_shadow_max_distance = SHADOW_DISTANCE + extra


## Turns the view by a drag, in dp. Held until look_release().
func look_drag(dp: Vector2) -> void:
	if not active:
		return
	_look_held = true
	_look_t = 1.0
	var yaw_max: float = deg_to_rad(LOOK_YAW_MAX_DEG)
	var pitch_max: float = deg_to_rad(LOOK_PITCH_MAX_DEG)
	_look.x = clampf(_look.x - deg_to_rad(dp.x * LOOK_DEG_PER_DP), -yaw_max, yaw_max)
	_look.y = clampf(_look.y - deg_to_rad(dp.y * LOOK_DEG_PER_DP), -pitch_max, pitch_max)


## The finger lifted: the view turns back to forward over 300 ms, or cuts back
## with reduce motion.
func look_release() -> void:
	_look_held = false
	if reduce_motion:
		_look = Vector2.ZERO
		_look_t = 1.0
		return
	_look_from = _look
	_look_t = 0.0 if _look != Vector2.ZERO else 1.0


## The look around offset, yaw and pitch in radians.
func look_offset() -> Vector2:
	return _look


## Per frame, after the ride views moved. Returns "" while riding goes on, or
## why it must end: "gone" (demolished or no model), "closed", "broken",
## "train" (the train went away).
func update(park: Park, rides: RideView, fraction: float, delta: float) -> String:
	if not active or park == null:
		return "gone"
	var ride: Ride = park.rides.ride(ride_id)
	if ride == null or ride.def == null:
		return "gone"
	if ride.state == Ride.State.BROKEN or ride.state == Ride.State.CRASHED:
		return "broken"
	if ride.state != Ride.State.OPEN and ride.state != Ride.State.TESTING:
		return "closed"
	if (ride.track != null) != _tracked:
		return "gone"
	var now: float = (float(park.clock.tick) + clampf(fraction, 0.0, 1.0)) / float(SimClock.TICKS_PER_SECOND)
	var game_dt: float = 0.0 if _last_time < 0.0 else clampf(now - _last_time, 0.0, 1.0)
	_last_time = now
	var paused: bool = game_dt <= 0.0
	var pose: Transform3D
	var speed: float = 0.0
	if _tracked:
		var track: TrackRide = ride.track
		if track.segments.is_empty():
			return "gone"
		if _train >= track.trains.size() or _car >= maxi(1, track.cars):
			return "train"
		var xf: Transform3D = track.car_transform(_train, _car, fraction)
		if xf.origin == Vector3.ZERO:
			return "train"
		speed = absf(track.speed(_train))
		# A shuttle runs back with the speed below 0; riders who face back
		# turn it round again. The wind and the hands go by the way the
		# eye moves.
		_facing_way = -1.0 if (track.speed(_train) < 0.0) != track.backwards() else 1.0
		pose = _tracked_pose(track, xf, fraction, game_dt, speed)
		_sink_cockpit(track, xf, fraction, game_dt)
	else:
		var seats: Array[Transform3D] = rides.seat_transforms(ride_id)
		if _flat_seat >= seats.size():
			return "gone"
		pose = _flat_pose(seats[_flat_seat].orthonormalized(), delta, paused)
		if _shut_in:
			# Standing: between runs, or the seat still for a while in a run
			# (a drop that has come down and waits at the bottom).
			var seat_at: Vector3 = seats[_flat_seat].origin
			if _fresh:
				_still_s = 0.0
			elif game_dt <= 0.0:
				pass
			elif seat_at.distance_to(_seat_last) / game_dt < STILL_MPS:
				_still_s += game_dt
			else:
				_still_s = 0.0
			_seat_last = seat_at
			var standing: bool = ride.phase != Ride.Phase.RUNNING or _still_s > STILL_S
			_out = (1.0 if standing else 0.0) if _fresh else move_toward(_out, 1.0 if standing else 0.0, maxf(delta, 0.0) / OUT_EASE_S)
			if _out > 0.0:
				pose = pose.interpolate_with(_out_pose(rides, pose), smoothstep(0.0, 1.0, _out))
		if game_dt > 0.0 and not _fresh:
			speed = pose.origin.distance_to(_last_eye) / game_dt
		else:
			speed = speed_mps
	_last_eye = pose.origin
	speed_mps = speed if _tracked else lerpf(speed_mps, speed, 0.2)
	# Field of view: wider with speed, never with reduce motion.
	var want_fov: float = HFOV_DEG
	if not reduce_motion:
		want_fov += HFOV_WIDEN_DEG * smoothstep(WIDEN_FROM, WIDEN_FULL, speed_mps)
	if _fresh or reduce_motion:
		_hfov = want_fov
	else:
		_hfov = lerpf(_hfov, want_fov, 1.0 - exp(-game_dt / FOV_SMOOTH_S))
	camera.fov = vertical_fov(_hfov, _aspect())
	# Look around: held while dragging and while paused, else eases back.
	if not _look_held and _look_t < 1.0 and not paused:
		_look_t = minf(1.0, _look_t + delta / LOOK_RETURN_S)
		var e: float = _look_t * _look_t * (3.0 - 2.0 * _look_t)
		_look = _look_from * (1.0 - e)
	var b: Basis = pose.basis * Basis(Vector3.UP, _look.x) * Basis(Vector3.RIGHT, _look.y)
	var placed: Transform3D = Transform3D(b.orthonormalized(), pose.origin)
	_placed = placed
	var shown: Transform3D = placed
	if _swoop < 1.0:
		# Down from the park view: the place and the turn ease in, the
		# field of view stays narrow and opens up near the seat.
		_swoop = minf(1.0, _swoop + maxf(delta, 0.0) / SWOOP_IN_S)
		var e: float = smoothstep(0.0, 1.0, _swoop)
		var q: Quaternion = _swoop_from.basis.get_rotation_quaternion().slerp(placed.basis.get_rotation_quaternion(), e)
		shown = Transform3D(Basis(q), _swoop_from.origin.lerp(placed.origin, e))
		var t: float = lerpf(_swoop_tan, tan(deg_to_rad(camera.fov) * 0.5), _swoop * _swoop * _swoop)
		camera.fov = clampf(rad_to_deg(2.0 * atan(t)), 1.0, 170.0)
		_reach(shown.origin.distance_to(placed.origin))
		if _swoop >= 1.0:
			fx.visible = true
	_place_camera(shown)
	# The rider's car carries its light into a tunnel once seated.
	ModelStyle.set_underground_eye(placed.origin, 1.0 if _swoop >= 1.0 else 0.0)
	var night: float = float(_lighting.call("night")) if _lighting != null and is_instance_valid(_lighting) and _lighting.has_method("night") else 0.0
	_hand_look(park, ride)
	fx.update(placed, speed_mps * (_facing_way if _tracked else 1.0), night, game_dt, delta, reduce_motion)
	_warm_step()
	_fresh = false
	return ""


## The park's lights in the world, for the light trails at night. Called
## before start(). The coasters' track bulbs are added and the lights handed
## to the light trails over the first frames of the ride (_warm_step()), one
## coaster and WARM_GLOWS lights a frame, while the view swoops in.
func set_lights(park: Park, lamp_points: PackedVector3Array) -> void:
	_lights = lamp_points.slice(0, RideFx.GLOW_MAX)
	_light_colors = PackedColorArray()
	_light_colors.resize(_lights.size())
	_light_colors.fill(ModelStyle.lin("bulb_warm"))
	_warm_park = park
	_warm_ids = park.rides.ids.duplicate() if park != null else PackedInt32Array()
	_warm_k = 0
	_warm_glow = 0
	fx.clear_glows()


## One step of the start's work spread over frames: a coaster's bulbs, then
## the lights in chunks; and some of the near grass round the seat.
func _warm_step() -> void:
	fx.warm_grass(_placed.origin, WARM_GRASS)
	if _warm_park != null and _warm_k < _warm_ids.size():
		while _warm_k < _warm_ids.size():
			var more: Array = RideFx.ride_lights(_warm_park, _warm_ids[_warm_k], RideFx.GLOW_MAX - _lights.size())
			_warm_k += 1
			if not (more[0] as PackedVector3Array).is_empty():
				_lights.append_array(more[0])
				_light_colors.append_array(more[1])
				return
	if _warm_glow < mini(_lights.size(), RideFx.GLOW_MAX):
		_warm_glow = fx.fill_glows(_lights, _light_colors, _warm_glow, WARM_GLOWS)


## The ground for the near grass: the park's world and the terrain view.
func set_ground(world: World, terrain: Node) -> void:
	_world = world
	fx.set_ground(world, RideFx.lawn_tuft(terrain))


func _start_fx() -> void:
	# Hands show on tracked rides where riders sit up with a lap bar.
	var hands: bool = _tracked and not ["flying", "spinning", "suspended", "inverted"].has(_train_look) and (Looks.pack_of_train(_train_look) == null or Looks.train_flag(_train_look, "hands"))
	fx.start(PackedVector3Array(), PackedColorArray(), ride_id * 7 + seat * 3, hands)


## The hands take the skin and shirt of the guest in the eye's seat; an
## empty seat keeps the last look.
func _hand_look(park: Park, ride: Ride) -> void:
	if _rider_index < 0 or _rider_index >= ride.riders.size():
		return
	var g: Guest = park.guests.by_id.get(ride.riders[_rider_index])
	if g == null:
		return
	var bits: int = CrowdView.guest_bits(g)
	fx.set_hand_look(((bits >> 5) & 3) | ((bits & 7) << 2))


## The rider's eye as last placed, in world space. The camera shows it once
## the swoop in is over.
func eye() -> Transform3D:
	return _placed


## True when a rider (hips at r's origin, seated along -Z) is not drawn this
## frame: the eye's own seat, the riders beside it in a spinning car or a
## tracked train's front row (hide_radius), and on a flat ride anyone the
## near plane would cut open (BODY_POINTS).
func hides_rider(r: Transform3D) -> bool:
	var d2: float = r.origin.distance_squared_to(hide_point)
	if _tracked or d2 < HIDE_RADIUS * HIDE_RADIUS:
		return d2 < hide_radius * hide_radius
	var spot: Vector3 = _hide_seat.affine_inverse() * r.origin
	for k: int in _hidden_spots.size():
		if _hidden_spots[k].distance_squared_to(spot) < SAME_SPOT_M * SAME_SPOT_M:
			if body_reach(r, _placed.origin) < clear_reach():
				_hidden_spots[k] = spot
				return true
			_hidden_spots.remove_at(k)
			return false
	if cuts_rider(r, _placed):
		_hidden_spots.append(spot)
		return true
	return false


## True when the flat near plane would cut a rider (hips at r's origin) seen
## from eye: a part (BODY_POINTS, BODY_R round) less deep than FLAT_NEAR and
## inside the widest view at its depth.
static func cuts_rider(r: Transform3D, eye: Transform3D) -> bool:
	var inv: Transform3D = eye.affine_inverse()
	var tan_h: float = tan(deg_to_rad((HFOV_DEG + HFOV_WIDEN_DEG) * 0.5))
	var tan_v: float = tan(deg_to_rad(VFOV_MAX_DEG * 0.5))
	for p: Vector3 in BODY_POINTS:
		var q: Vector3 = inv * (r * p)
		var depth: float = -q.z
		if depth < -BODY_R or depth > FLAT_NEAR + BODY_R:
			continue
		var d: float = maxf(depth, 0.0)
		if absf(q.x) < d * tan_h + BODY_R and absf(q.y) < d * tan_v + BODY_R:
			return true
	return false


## How far from the eye the flat near plane's cut reaches at most (its far
## corner at the widest view), plus BODY_R and UNHIDE_M.
static func clear_reach() -> float:
	var tan_h: float = tan(deg_to_rad((HFOV_DEG + HFOV_WIDEN_DEG) * 0.5))
	var tan_v: float = tan(deg_to_rad(VFOV_MAX_DEG * 0.5))
	return FLAT_NEAR * sqrt(1.0 + tan_h * tan_h + tan_v * tan_v) + BODY_R + UNHIDE_M


## How near a rider (hips at r's origin) comes to a point: the least
## distance from it to any of BODY_POINTS.
static func body_reach(r: Transform3D, to: Vector3) -> float:
	var best: float = INF
	for p: Vector3 in BODY_POINTS:
		best = minf(best, (r * p).distance_to(to))
	return best


## Vertical field of view (degrees) for a horizontal one on a screen shape.
static func vertical_fov(hfov_deg: float, aspect: float) -> float:
	var v: float = rad_to_deg(2.0 * atan(tan(deg_to_rad(hfov_deg) * 0.5) / maxf(aspect, 0.1)))
	return clampf(v, VFOV_MIN_DEG, VFOV_MAX_DEG)


## The roll of a basis as the climb of its right side, in radians: the bank
## in a turn, 0 all the way round a plain loop.
static func roll_of(b: Basis) -> float:
	return asin(clampf(b.x.normalized().y, -1.0, 1.0))


## Turns a basis about its own forward axis so its roll (roll_of) is at most
## limit, with the smallest turn. Forward is kept exactly.
static func limit_roll(b: Basis, limit: float) -> Basis:
	var r: float = roll_of(b)
	if absf(r) <= limit:
		return b
	var f: Vector3 = -b.z.normalized()
	var right: Vector3 = b.x.normalized()
	var target: float = sin(clampf(r, -limit, limit))
	# Turning by a about f: right.y becomes right.y cos a + (f x right).y sin a.
	var u: float = f.cross(right).y
	var a0: float = right.y
	var amp: float = sqrt(a0 * a0 + u * u)
	if amp < 1e-5:
		return b
	var phase: float = atan2(u, a0)
	var spread: float = acos(clampf(target / amp, -1.0, 1.0))
	var c1: float = wrapf(phase - spread, -PI, PI)
	var c2: float = wrapf(phase + spread, -PI, PI)
	var turn: float = c1 if absf(c1) < absf(c2) else c2
	return Basis(f, turn) * b


# Tracked rides ---------------------------------------------------------------

func _configure(park: Park, rides: RideView) -> void:
	var ride: Ride = park.rides.ride(ride_id)
	_flat_shift = Vector3.ZERO
	_flat_turn = 0.0
	_flat_down = 0.0
	_flat_lean = Vector2.ZERO
	_hidden_spots = PackedVector3Array()
	_tracked = ride != null and ride.track != null
	_rider_index = -1
	cockpit = {}
	cockpit_sink = 0.0
	if not _tracked:
		var n: int = rides.seat_transforms(ride_id).size() if rides != null else 0
		var count: int = mini(n, FLAT_SEAT_CHOICES)
		@warning_ignore("integer_division")
		_flat_seat = seat * n / maxi(1, count) if n > 0 else 0
		hide_radius = HIDE_RADIUS_FLAT
		if ride != null and ride.boats != null and rides != null:
			_flat_seat = _boat_seat(rides.seat_boats(ride_id), (_boat_base + seat) % maxi(1, park.rides.boat_count(ride)))
		elif rides != null and n > 0:
			# Among this choice's own seats, the first with nothing of the ride
			# within FAR_VIEW_M ahead (not facing the hub or a tower). Else a
			# seat that faces its own bench back, a wall or another rider's
			# head: the next one. If every one does, the eye moves a little
			# in the first, where it sees past.
			var clear: bool = false
			# The seat worked out over the whole run (seat_picks.gd), if this
			# model has one; else the checks below at rest.
			var picked: int = SeatPicks.pick(ride.def.model if ride.def != null else "", n, seat)
			if picked >= 0:
				_flat_seat = picked
				clear = true
				var look: Vector2 = SeatPicks.look(ride.def.model, n, seat)
				_flat_turn = deg_to_rad(look.x)
				_flat_down = deg_to_rad(look.y)
			@warning_ignore("integer_division")
			var span: int = maxi(1, n / maxi(1, count))
			for k: int in (0 if clear else mini(span, SEAT_TRIES)):
				var wide: int = (_flat_seat + k) % n
				if not rides.seat_view_blocked(ride_id, wide, EYE_UP, EYE_FWD, FAR_VIEW_M):
					_flat_seat = wide
					clear = true
					break
			for k: int in (0 if clear else mini(n, SEAT_TRIES)):
				var cand: int = (_flat_seat + k) % n
				if not rides.seat_view_blocked(ride_id, cand, EYE_UP, EYE_FWD, FACE_REACH):
					_flat_seat = cand
					clear = true
					break
			if not clear:
				for shift: Vector3 in EYE_SHIFTS:
					if not rides.seat_view_blocked(ride_id, _flat_seat, EYE_UP, EYE_FWD, FACE_REACH, shift):
						_flat_shift = shift
						break
		if rides != null and n > 0 and _flat_shift == Vector3.ZERO and (rides.seat_head_ahead(ride_id, _flat_seat, EYE_UP, EYE_FWD, HEADS_AHEAD_M, HIDE_RADIUS_FLAT) or rides.seat_view_blocked(ride_id, _flat_seat, EYE_UP, EYE_FWD, HEADS_AHEAD_M)):
			if not rides.seat_view_blocked(ride_id, _flat_seat, EYE_UP, EYE_FWD, FACE_REACH, Vector3(0.0, EYE_OVER_HEADS, 0.0)):
				_flat_shift = Vector3(0.0, EYE_OVER_HEADS, 0.0)
		if rides != null and n > 0:
			_flat_lean = rides.seat_lean(ride_id, _flat_seat)
			var box: AABB = rides.ride_box(ride_id)
			_flat_has_mid = box.size != Vector3.ZERO
			_flat_mid = box.get_center()
			_shut_in = ride != null and ride.def != null and SeatPicks.shut_in(ride.def.model, n, _flat_seat)
			_out = 0.0
		return
	var track: TrackRide = ride.track
	var cars: int = maxi(1, track.cars)
	_eye_lift = 0.0
	cockpit = {}
	cockpit_sink = 0.0
	@warning_ignore("integer_division")
	_train = seat / cars
	_car = seat % cars
	var def: RideDef = track.def if track.def != null else ride.def
	var look: Dictionary = Looks.resolve_ride(def, ride.train_look)
	_train_look = str(look["train"])
	_wood = str(look["track"]) == "wood"
	var seats_per_train: int = track.seats_per_train()
	@warning_ignore("integer_division")
	var per_car: int = seats_per_train / cars if seats_per_train > 0 else 0
	hide_radius = HIDE_RADIUS
	if _train_look == "spinning":
		# The car spins; the eye sits at its middle, above the riders' backs,
		# and faces along the track.
		_seat_local = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0))
		hide_radius = HIDE_RADIUS_SPIN
		return
	if _train_look == "raft":
		# The eye sits on the back of the rim and looks across the raft
		# down the river; the raft's turning is left out (see _tracked_pose).
		_seat_local = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.42, 1.0))
		hide_radius = HIDE_RADIUS_SPIN
		return
	if _train_look == "monorail" or _train_look == "monorail_hung":
		# A closed cabin: the eye looks out of the front car's windscreen,
		# just past the glass, whichever seat was picked.
		_car = 0
		_seat_local = Transform3D(Basis.IDENTITY, Vector3(0.0, CABIN_EYE_Y - EYE_UP, CABIN_EYE_Z + EYE_FWD))
		hide_radius = HIDE_RADIUS
		return
	var list: Array[Transform3D] = TrainCars.seat_list(_train_look, per_car)
	_seat_local = front_seat(list)
	hide_radius = front_row_reach(list) + HIDE_RADIUS
	var part: int = TrainCars.FRONT if _car == 0 else (TrainCars.REAR if _car == cars - 1 and TrainCars.has_rear(_train_look) else TrainCars.MIDDLE)
	if face_blocked(look, part, per_car, _seat_local):
		_seat_local = front_seat(list, false)
	_eye_lift = eye_lift(look, part, per_car, _seat_local)
	# With a cockpit the car's own front is not drawn: nothing to look over,
	# but the engine a cart pulls.
	if RideCockpit.family(look) in ["steel", "wood", "boat", "hanging"]:
		_eye_lift = 0.0
	if _car > 0:
		_eye_lift += EYE_BEHIND
	_eye_local = _seat_local * Vector3(0.0, EYE_UP + _eye_lift, -EYE_FWD)
	var ck: String = "%s|%d|%d|%.3f|%.3f|%.3f" % [str(look.get("key", look.get("train", ""))), part, per_car, _eye_local.x, _eye_local.y, _eye_local.z]
	if not _cockpits.has(ck):
		_cockpits[ck] = RideCockpit.build(look, part, per_car, _eye_local)
	cockpit = _cockpits[ck]
	var nearest: int = 0
	for i: int in list.size():
		if list[i].origin.distance_to(_seat_local.origin) < list[nearest].origin.distance_to(_seat_local.origin):
			nearest = i
	_rider_index = _train * seats_per_train + _car * per_car + nearest


## The first boat moving on the water, else the first one out of its berth,
## else boat 0.
static func _boat_out(park: Park, ride: Ride) -> int:
	if ride == null or ride.boats == null:
		return 0
	var away: int = -1
	for b: int in park.rides.boat_count(ride):
		if park.rides.boat_moving(ride, b):
			return b
		if away < 0 and ride.boats.state[b] != BoatHire.Boat.DOCKED and ride.boats.state[b] != BoatHire.Boat.UNLOADING:
			away = b
	return maxi(away, 0)


## The seat that faces the way a boat goes: the last of its seats (the
## passenger behind the rower, the right hand seat of a swan). 0 when the
## boat has no seat.
static func _boat_seat(seat_boats: PackedInt32Array, boat: int) -> int:
	var found: int = 0
	for i: int in seat_boats.size():
		if seat_boats[i] == boat:
			found = i
	return found


## How far the eye must rise over head height so that nothing of its own car
## close ahead (CLEAR_AHEAD, CLEAR_SIDE) stands above a line CLEAR_TAN below
## level: a tall dash or a locomotive's cab. At most EYE_LIFT_MAX. Worked out
## once per look, part, seat count and seat from the car's mesh.
static func eye_lift(look: Dictionary, part: int, per_car: int, seat_local: Transform3D) -> float:
	var eye: Vector3 = seat_local * Vector3(0.0, EYE_UP, -EYE_FWD)
	var key: String = "%s|%d|%d|%.2f" % [str(look.get("train", "")), part, per_car, eye.x]
	if _lifts.has(key):
		return _lifts[key]
	var boxes: PackedVector3Array = _car_boxes(look, part, per_car)
	var lift: float = 0.0
	for b: int in range(0, boxes.size(), 2):
		var lo: Vector3 = boxes[b]
		var hi: Vector3 = boxes[b + 1]
		var near_ahead: float = maxf(eye.z - hi.z, 0.15)
		if eye.z - lo.z < 0.15 or near_ahead > CLEAR_FAR or lo.x > eye.x + CLEAR_SIDE or hi.x < eye.x - CLEAR_SIDE:
			continue
		# Parts reaching well over the head (a hanger) cannot be seen over,
		# and a roof over the head is seen under.
		if hi.y > eye.y + EYE_LIFT_MAX + 0.3 or lo.y > eye.y:
			continue
		lift = maxf(lift, hi.y + near_ahead * (CLEAR_TAN if near_ahead <= CLEAR_AHEAD else CLEAR_TAN_FAR) - eye.y)
	lift = minf(lift, EYE_LIFT_MAX)
	_lifts[key] = lift
	return lift


## True when part of the car stands right in front of the eye at eye height
## (a hanger pole between two seats): the eye must take a seat of its own.
static func face_blocked(look: Dictionary, part: int, per_car: int, seat_local: Transform3D) -> bool:
	var eye: Vector3 = seat_local * Vector3(0.0, EYE_UP, -EYE_FWD)
	var boxes: PackedVector3Array = _car_boxes(look, part, per_car)
	for b: int in range(0, boxes.size(), 2):
		var lo: Vector3 = boxes[b]
		var hi: Vector3 = boxes[b + 1]
		if eye.z - hi.z > FACE_AHEAD or eye.z - lo.z < 0.0:
			continue
		# Narrow parts only: a wide dash is seen over (eye_lift()).
		if lo.x > eye.x + FACE_SIDE or hi.x < eye.x - FACE_SIDE or hi.x - lo.x > 0.4:
			continue
		if lo.y >= eye.y + 0.25 or hi.y <= eye.y - 0.1:
			continue
		# The triangle itself on one of the lines, not only its box: a thin
		# slanted hanger has a wide box but may pass beside the eye.
		var tris: PackedVector3Array = _tris[str(look.get("train", "")) + "|%d|%d" % [part, per_car]]
		@warning_ignore("integer_division")
		var t: int = b / 2 * 3
		var x: float = -FACE_SIDE
		while x <= FACE_SIDE + 0.001:
			for y: float in [-0.1, 0.07, 0.25]:
				var a: Vector3 = eye + Vector3(x, y, 0.0)
				if Geometry3D.segment_intersects_triangle(a, a + Vector3(0.0, 0.0, -FACE_AHEAD), tris[t], tris[t + 1], tris[t + 2]) != null:
					return true
			x += FACE_STEP
	return false


## The bounds of every triangle of a car mesh, low and high corners in turn.
## Kept per look, part and seat count.
static func _car_boxes(look: Dictionary, part: int, per_car: int) -> PackedVector3Array:
	var key: String = "%s|%d|%d" % [str(look.get("train", "")), part, per_car]
	if _boxes.has(key):
		return _boxes[key]
	var out: PackedVector3Array = PackedVector3Array()
	var tris: PackedVector3Array = PackedVector3Array()
	# Built with its triangle lists kept, so they are read here and not
	# read back from the server (which waits for the graphics chip).
	var keeping: bool = MeshKit.keeping()
	MeshKit.keep_lists(true)
	var mesh: ArrayMesh = TrainCars.build(look, part, per_car)["mesh"] as ArrayMesh
	MeshKit.keep_lists(keeping)
	var verts: PackedVector3Array = MeshKit.verts_of(mesh)
	for t: int in range(0, verts.size() - 2, 3):
		var lo: Vector3 = Vector3.INF
		var hi: Vector3 = -Vector3.INF
		for k: int in 3:
			var v: Vector3 = verts[t + k]
			lo = lo.min(v)
			hi = hi.max(v)
			tris.append(v)
		out.append(lo)
		out.append(hi)
	_boxes[key] = out
	_tris[key] = tris
	return out


## The eye's seat: the middle of the two front seats nearest the middle of
## the car (or the one, on a car with one seat a row), from a car's seat list.
static func front_seat(list: Array[Transform3D], pair: bool = true) -> Transform3D:
	if list.is_empty():
		return Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, 0.0))
	var row: Array[Transform3D] = _front_row(list)
	var best: Transform3D = row[0]
	for s: Transform3D in row:
		if absf(s.origin.x) < absf(best.origin.x) - 0.01:
			best = s
	var out: Transform3D = best
	for s: Transform3D in row:
		# Two seats either side of the middle; not seats out on wings either
		# side of the track, where the middle is empty air.
		if pair and s != best and absf(absf(s.origin.x) - absf(best.origin.x)) < 0.01 and absf(s.origin.x) > 0.01 and absf(s.origin.x) < PAIR_MAX_X:
			out.origin = (best.origin + s.origin) * 0.5
			break
	return out


## How far from the eye's seat the seats it sits between are, so their
## riders are hidden too.
static func front_row_reach(list: Array[Transform3D]) -> float:
	if list.is_empty():
		return 0.0
	var eye_seat: Vector3 = front_seat(list).origin
	var reach: float = 0.0
	for s: Transform3D in _front_row(list):
		var d: float = s.origin.distance_to(eye_seat)
		if d < 0.5:
			reach = maxf(reach, d)
	return reach


static func _front_row(list: Array[Transform3D]) -> Array[Transform3D]:
	var front_z: float = INF
	for s: Transform3D in list:
		front_z = minf(front_z, s.origin.z)
	var row: Array[Transform3D] = []
	for s: Transform3D in list:
		if s.origin.z <= front_z + 0.05:
			row.append(s)
	return row


func _tracked_pose(track: TrackRide, car_xf: Transform3D, fraction: float, game_dt: float, speed: float) -> Transform3D:
	var xf: Transform3D = TrackView.car_frame(car_xf, _train_look)
	if _train_look == "suspended":
		xf = TrackView.car_motion(xf, track, _train_look, _train, _car, fraction)
	xf = TrackExtras.seat_turn(xf, track, _train, _car, fraction, 0.0 if reduce_motion else TrackExtras.CAM_SEAT)
	if _train_look == "raft":
		var front: float = TrackView.front_at(track, _train, fraction)
		xf = xf * Transform3D(Basis(Vector3.UP, TrackView.raft_turn(track, _train, front, true)), Vector3.ZERO)
	var s: Transform3D = xf * _seat_local
	var eye_pos: Vector3 = s * Vector3(0.0, EYE_UP + _eye_lift, -EYE_FWD)
	var b: Basis = s.basis
	match _train_look:
		"spinning":
			b = xf.basis
			eye_pos = s * Vector3(0.0, EYE_UP + 0.2, 0.0)
		"flying":
			# Riders lie face down; the eye looks ahead and a little down.
			b = xf.basis * Basis(Vector3.RIGHT, deg_to_rad(-20.0))
	hide_point = s.origin
	b = b * Basis(Vector3.RIGHT, deg_to_rad(EYE_PITCH_DEG))
	if reduce_motion:
		b = limit_roll(b, deg_to_rad(ROLL_LIMIT_REDUCED_DEG))
	var target: Quaternion = b.orthonormalized().get_rotation_quaternion()
	if _fresh:
		_q = target
	else:
		var tau: float = SMOOTH_REDUCED_S if reduce_motion else SMOOTH_S
		_q = _q.slerp(target, 1.0 - exp(-game_dt / tau)).normalized()
	var out: Basis = Basis(_q)
	if reduce_motion:
		# The smoothing can lag past the limit for a moment; hold it.
		out = limit_roll(out, deg_to_rad(ROLL_LIMIT_REDUCED_DEG))
	if _wood and not reduce_motion:
		var d: float = track.trains[_train].front + track.speed(_train) * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
		var amp: float = clampf(speed / SHAKE_FULL, 0.0, 1.0)
		var n1: float = sin(d * 1.31) * 0.6 + sin(d * 2.93 + 1.7) * 0.4
		var n2: float = sin(d * 1.77 + 0.6) * 0.6 + sin(d * 3.41 + 2.1) * 0.4
		eye_pos += out.y * n1 * SHAKE_M * amp
		out = out * Basis(Vector3.RIGHT, deg_to_rad(SHAKE_DEG) * n2 * amp) * Basis(Vector3.BACK, deg_to_rad(SHAKE_DEG) * n1 * amp * 0.6)
	eye_pos += _sway_offset(xf.origin, xf.basis, game_dt)
	if _world != null:
		# A car low in a bank above the ground: the eye stays out of it. In a
		# tunnel (the track under the ground) it is left alone.
		var ground: float = _world.ground_at(eye_pos.x, eye_pos.z)
		if xf.origin.y > _world.ground_at(xf.origin.x, xf.origin.z) - 0.5 and eye_pos.y < ground + EYE_GROUND_MIN and eye_pos.y > ground - 3.0:
			eye_pos.y = ground + EYE_GROUND_MIN
	return Transform3D(out, eye_pos)


## How far the cockpit sinks so that the track ahead is not hidden behind
## it: the track's middle line from 5 to 24 meters ahead of the train's front,
## in the car's space. It goes down quickly and comes back up slowly.
func _sink_cockpit(track: TrackRide, rail_xf: Transform3D, fraction: float, game_dt: float) -> void:
	if cockpit.is_empty() or (cockpit.get("tops", PackedVector2Array()) as PackedVector2Array).is_empty():
		cockpit_sink = 0.0
		return
	var inv: Transform3D = TrackView.car_frame(rail_xf, _train_look).affine_inverse()
	var front: float = track.trains[_train].front + track.speed(_train) * TrackRide.TICK * clampf(fraction, 0.0, 1.0)
	var pts: PackedVector3Array = PackedVector3Array()
	for d: float in [5.0, 8.0, 12.0, 17.0, 24.0]:
		pts.append(inv * track.frame_at_distance(front + d).origin)
	var pitch: float = deg_to_rad(-EYE_PITCH_DEG)
	var half: float = tan(deg_to_rad(camera.fov) * 0.5)
	var low: float = tan(pitch + atan(half))
	# The cockpit's top stays at least COCKPIT_KEEP of the height up.
	var keep: float = tan(pitch + atan(half * (1.0 - 2.0 * COCKPIT_KEEP)))
	var want: float = RideCockpit.sink(cockpit["tops"] as PackedVector2Array, _eye_local, pts, cockpit_squash(), low, keep)
	if _fresh:
		cockpit_sink = want
	else:
		cockpit_sink = move_toward(cockpit_sink, want, game_dt * (4.0 if want > cockpit_sink else 1.2))


## The head's sway from the car's movement: thrown out of a turn, pressed
## down in a dip, lifted over a crest. Only moves the eye. Held while paused.
func _sway_offset(origin: Vector3, b: Basis, game_dt: float) -> Vector3:
	if _fresh:
		_sway_last = origin
		_sway_vel = Vector3.ZERO
		_sway = Vector2.ZERO
	if reduce_motion:
		return Vector3.ZERO
	if game_dt > 0.0 and not _fresh:
		var v: Vector3 = (origin - _sway_last) / game_dt
		var before: Vector3 = _sway_vel
		_sway_vel = _sway_vel.lerp(v, 1.0 - exp(-game_dt / SWAY_VEL_S))
		var a: Vector3 = (_sway_vel - before) / game_dt
		var want: Vector2 = Vector2(clampf(-a.dot(b.x.normalized()) * SWAY_SIDE, -SWAY_MAX, SWAY_MAX), clampf(-a.dot(b.y.normalized()) * SWAY_UP, -SWAY_MAX_UP, SWAY_MAX_UP))
		_sway = _sway.lerp(want, 1.0 - exp(-game_dt / SWAY_S))
	_sway_last = origin
	return b.x.normalized() * _sway.x + b.y.normalized() * _sway.y


# Flat rides ------------------------------------------------------------------

## The view's pitch (x) and roll (y), radians, from a seat's tilt past its
## rest lean: a share of it, held to FLAT_TILT_MAX_DEG. A look turned to the
## side (turn, radians) feels the seat's pitch as roll and its roll as pitch,
## so a seat rising nose up does not point a side look at the sky.
static func flat_tilt(seat: Basis, lean: Vector2, turn: float) -> Vector2:
	var e: Vector3 = seat.get_euler()
	var p: float = wrapf(e.x - lean.x, -PI, PI) * FLAT_TILT
	var r: float = wrapf(e.z - lean.y, -PI, PI) * FLAT_TILT
	var c: float = cos(turn)
	var n: float = sin(turn)
	var lim: float = deg_to_rad(FLAT_TILT_MAX_DEG)
	return Vector2(clampf(p * c - r * n, -lim, lim), clampf(p * n + r * c, -lim, lim))


func _flat_pose(s: Transform3D, delta: float, paused: bool) -> Transform3D:
	var f: Vector3 = -s.basis.z
	var eye_pos: Vector3 = s.origin + s.basis.y * EYE_UP + f * EYE_FWD + s.basis * _flat_shift
	hide_point = s.origin
	_hide_seat = s
	# Over the top of a wheel the seat's way turns round in one go: the view
	# keeps facing the same way instead of swinging about. It takes whichever
	# of the seat's way and its back is nearer the last frame's; a seat
	# looping about its own way (a hammer's arm, a rolling cage) keeps its
	# way. The first frame takes the seat's way, the one the seat check
	# looked down.
	var seat_yaw: float = _seat_yaw_prev
	if absf(f.y) < 0.95:
		var ahead: float = wrapf(atan2(-f.x, -f.z) + _flat_turn, -PI, PI)
		var back: float = wrapf(ahead + PI, -PI, PI)
		if _fresh:
			seat_yaw = ahead
		else:
			seat_yaw = ahead if absf(wrapf(ahead - _seat_yaw_prev, -PI, PI)) <= absf(wrapf(back - _seat_yaw_prev, -PI, PI)) else back
	var tilt: Vector2 = flat_tilt(s.basis, _flat_lean, _flat_turn)
	if reduce_motion:
		# Horizon held level, looking a little down.
		tilt = Vector2(-0.06, 0.0)
	var cap: float = FLAT_TURN_CAP_REDUCED if reduce_motion else FLAT_TURN_CAP
	if _fresh:
		_flat_yaw = seat_yaw
		_seat_yaw_prev = seat_yaw
		_target_prev = seat_yaw
		_seat_rate = 0.0
		_flat_tilt = tilt
	else:
		var turn: float = wrapf(seat_yaw - _seat_yaw_prev, -PI, PI)
		_seat_yaw_prev = seat_yaw
		if delta > 0.0:
			if not paused:
				_seat_rate = lerpf(_seat_rate, absf(turn) / delta, 1.0 - exp(-delta / FLAT_RATE_S))
			# Where the view wants to look: the seat's way, and as the seat
			# turns past the limit, more and more the ride's middle.
			var target: float = seat_yaw
			var to_mid: Vector3 = _flat_mid - eye_pos
			to_mid.y = 0.0
			if _flat_has_mid and to_mid.length() > FLAT_MID_NEAR_M:
				var w: float = smoothstep(cap * FLAT_MID_FROM, cap, _seat_rate)
				if w > 0.0:
					var mid_yaw: float = atan2(-to_mid.x, -to_mid.z)
					target = wrapf(seat_yaw + wrapf(mid_yaw - seat_yaw, -PI, PI) * w, -PI, PI)
			# Follow the target's own turn and settle onto it, never
			# turning faster than the limit.
			var moved: float = wrapf(target - _target_prev, -PI, PI)
			_target_prev = target
			var step: float = moved
			if not paused:
				step += wrapf(target - _flat_yaw - moved, -PI, PI) * (1.0 - exp(-delta / FLAT_PULL_S))
			_flat_yaw = wrapf(_flat_yaw + clampf(step, -cap * delta, cap * delta), -PI, PI)
			if not paused or reduce_motion:
				_flat_tilt = _flat_tilt.lerp(tilt, 1.0 - exp(-delta / FLAT_SMOOTH_S))
	var b: Basis = Basis.from_euler(Vector3(_flat_tilt.x - _flat_down, _flat_yaw, _flat_tilt.y))
	return Transform3D(b, eye_pos)


## Over the ride and out to the side of the seat, looking down at the
## ride's middle: where a shut in seat's eye waits while the ride stands.
func _out_pose(rides: RideView, seat_eye: Transform3D) -> Transform3D:
	var box: AABB = rides.ride_box(ride_id)
	if box.size == Vector3.ZERO:
		return seat_eye
	var mid: Vector3 = box.get_center()
	var out: Vector3 = Vector3(seat_eye.origin.x - mid.x, 0.0, seat_eye.origin.z - mid.z)
	if out.length() < 0.1:
		out = seat_eye.basis.z * Vector3(1.0, 0.0, 1.0)
	out = out.normalized() if out.length() > 0.01 else Vector3.BACK
	var half: float = maxf(box.size.x, box.size.z) * 0.5
	var at: Vector3 = Vector3(mid.x, box.end.y + OUT_OVER_M, mid.z) + out * (half + OUT_SIDE_M)
	var look: Vector3 = Vector3(mid.x, box.position.y + box.size.y * 0.4, mid.z)
	if at.distance_to(look) < 0.5:
		return seat_eye
	return Transform3D(Basis.looking_at(look - at, Vector3.UP), at)


func _aspect() -> float:
	if is_inside_tree():
		var size: Vector2 = get_viewport().get_visible_rect().size
		if size.y > 0.0:
			return size.x / size.y
	return 16.0 / 10.0


# The level view --------------------------------------------------------------

func _enter_world(lighting: Node3D) -> void:
	_lighting = lighting
	_saved.clear()
	ModelStyle.set_view_haze(HAZE_START, HAZE_END)
	if lighting == null:
		return
	var sun: DirectionalLight3D = lighting.get("sun") as DirectionalLight3D
	if sun != null:
		_saved["sun"] = sun
		_saved["mode"] = sun.directional_shadow_mode
		_saved["distance"] = sun.directional_shadow_max_distance
		_saved["split"] = sun.directional_shadow_split_1
		_saved["normal_bias"] = sun.shadow_normal_bias
		_saved["blend"] = sun.directional_shadow_blend_splits
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = SHADOW_DISTANCE
		sun.directional_shadow_split_1 = SHADOW_SPLIT
		sun.directional_shadow_blend_splits = false
		sun.shadow_normal_bias = 1.0
	var sky: ShaderMaterial = _sky_material(lighting)
	if sky != null:
		sky.set_shader_parameter("eye_sky", 1.0)


func _leave_world() -> void:
	ModelStyle.set_view_haze(0.0, 0.0)
	ModelStyle.set_underground_eye(Vector3.ZERO, 0.0)
	var sun: DirectionalLight3D = _saved.get("sun") as DirectionalLight3D
	if sun != null and is_instance_valid(sun):
		sun.directional_shadow_mode = _saved["mode"] as DirectionalLight3D.ShadowMode
		sun.directional_shadow_max_distance = float(_saved["distance"])
		sun.directional_shadow_split_1 = float(_saved["split"])
		sun.shadow_normal_bias = float(_saved["normal_bias"])
		sun.directional_shadow_blend_splits = bool(_saved["blend"])
	_saved.clear()
	if _lighting != null and is_instance_valid(_lighting):
		var sky: ShaderMaterial = _sky_material(_lighting)
		if sky != null:
			sky.set_shader_parameter("eye_sky", 0.0)
	_lighting = null


static func _sky_material(lighting: Node3D) -> ShaderMaterial:
	var env: Environment = lighting.get("env") as Environment
	if env == null or env.sky == null:
		return null
	return env.sky.sky_material as ShaderMaterial
