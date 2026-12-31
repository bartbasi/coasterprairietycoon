# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## The store screenshots: real screens of the game, drawn by the game's own
## code, over the showpiece park of tools/store/shots_park.gd. Each screen
## is drawn in a SubViewport of the exact size, so the window can be small.
## Needs a window. From the repo root:
##     bash scripts/gpu.sh 1500 --path . --resolution 640x400 -s res://tools/store/shots.gd -- out=<folder>
## Options after "--": out=<folder> (default docs/store/graphics/),
## sizes=phone,tablet7,tablet10,fold5,cover5 (default phone), shots=a,b,...
## (default all, names in SHOTS). Files are <size>_<shot>.png, 24 bit, no
## alpha. It never writes a save or the settings file.
## Extra shots: a_park2 (the park from the other side, for the web site),
## 4_front_seat_all (the front seat of all three coasters) and feature (the
## feature graphic, feature_graphic.png). Put feature last in shots=: the
## pictures after it came out without the HUD. Its options: name=<the title>
## (default config/name), eye=x,y,z, at=x,y,z, fov=, font=, wrap=.
## The store set of 2026-12-31 was made with
##     shots=1_hero,2_coaster,a_park2,4_front_seat,6_ready,7_ride,5_night,8_campaign,3_builder,feature "name=Coaster Prairie Tycoon"

const ShotsPark: GDScript = preload("res://tools/store/shots_park.gd")

## Pixel size and density (pixels per dp) of each picture size.
const SIZES: Dictionary = {
	"phone": {"size": Vector2i(1920, 1080), "density": 2.25},
	"tablet7": {"size": Vector2i(1920, 1200), "density": 2.0},
	"tablet10": {"size": Vector2i(2560, 1600), "density": 2.5},
	"fold5": {"size": Vector2i(2176, 1812), "density": 2.625},
	"cover5": {"size": Vector2i(2316, 904), "density": 2.625},
}
## The pictures, numbered in the order the store shows them. They are taken
## in this order: the day ones first, then the night, then the screens that
## open other parks.
const SHOTS: PackedStringArray = ["1_hero", "2_coaster", "4_front_seat", "6_ready", "7_ride", "5_night", "8_campaign", "3_builder"]
## Ticks into a day of the light cycle for each light.
const LIGHT_AT: Dictionary = {"day": 2500, "golden": 6480, "sunset": 6760, "night": 9000}
## The feature graphic: drawn at twice its size, then made smaller.
const FEATURE_SIZE: Vector2i = Vector2i(1024, 500)
## The view of the fair in the hero, night and ride pictures: tile, zoom, turn.
const FAIR_TILE: Vector2 = Vector2(32, 36)
const FAIR_ZOOM: float = 22.0
const FAIR_TURN: int = 3


## The game's own runner, with a hold: held, it runs no ticks but the speed
## buttons still show 1x, so a picture can wait for its moment.
class HeldRunner extends SimRunner:
	var held: bool = false

	func advance(delta: float) -> Array[Dictionary]:
		if held and park != null:
			park.apply_pending()
			return park.events.drain()
		return super(delta)


var args: Dictionary = {}
var out_dir: String = "res://docs/store/graphics/"
var _sub: SubViewport
var _shell: UiAppShell
var _park: Park
var _builder: RefCounted


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var kv: PackedStringArray = arg.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out_dir = str(args.get("out", out_dir))
	if not out_dir.ends_with("/"):
		out_dir += "/"
	_run.call_deferred()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path) if path.begins_with("res://") or path.begins_with("user://") else path


func _run() -> void:
	UiSettings.persist = false
	UiParkScreen.saving_enabled = false
	UiSettings.show_next_steps = false
	DirAccess.make_dir_recursive_absolute(_abs(out_dir))
	_builder = ShotsPark.new()
	_park = _builder.call("build")
	for n: String in _builder.get("notes"):
		print("SHOTS park: ", n)
	print("SHOTS park: %d guests, %d rides" % [_park.guests.ids.size(), _park.rides.ids.size()])
	var sizes: PackedStringArray = str(args.get("sizes", "phone")).split(",", false)
	var wanted: PackedStringArray = str(args.get("shots", ",".join(SHOTS))).split(",", false)
	var first: bool = true
	for size_name: String in sizes:
		await _open(size_name, first)
		first = false
		for shot: String in wanted:
			await _shot(size_name, shot)
	print("SHOTS done")
	quit(0)


## The app shell in a SubViewport of the size, with the park open in it.
func _open(size_name: String, first: bool) -> void:
	var spec: Dictionary = SIZES[size_name]
	UiScale.density_override = float(spec["density"])
	UiScale.touch_override = 1
	UiScale.has_inset_override = false
	UiSettings.apply_scale()
	if _sub == null:
		_sub = SubViewport.new()
		_sub.own_world_3d = true
		_sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_sub.transparent_bg = false
		_sub.msaa_3d = Viewport.MSAA_4X
		_sub.use_debanding = true
		root.add_child(_sub)
	_sub.size = spec["size"]
	if first:
		_shell = UiAppShell.new()
		_shell.make_audio = false
		_sub.add_child(_shell)
		await _frames(4)
		await _enter(_park)
		# The next morning, once: the date then stays in spring for the day
		# pictures.
		_set_light("day")
	await _frames(20)


## Opens a park in the shell, with the held runner in place of the game's.
func _enter(park: Park) -> void:
	_shell._open_named(park, false)
	await _frames(30)
	var screen: UiParkScreen = _shell.park_screen
	var runner: HeldRunner = HeldRunner.new()
	runner.park = park
	screen.runner = runner
	screen.set_speed(1)
	screen.view.scenery.finish_pending()
	await _frames(10)


func _screen() -> UiParkScreen:
	return _shell.park_screen


func _hold(on: bool) -> void:
	var runner: HeldRunner = _screen().runner as HeldRunner
	if runner != null:
		runner.held = on


func _set_light(light: String, park: Park = null) -> void:
	var p: Park = _park if park == null else park
	var want: int = int(LIGHT_AT[light])
	var pos: int = DayNight.position_at(p.clock.tick)
	p.clock.tick += posmod(want - pos, DayNight.CYCLE_TICKS)


## Morning again if the day has gone on into the evening.
func _daylight() -> void:
	var pos: int = DayNight.position_at(_park.clock.tick)
	if pos < 1500 or pos > 5200:
		_set_light("day")


func _look(focus_tile: Vector2, zoom: float, quarter: int = 0, height: float = 0.0) -> void:
	var rig: CameraRig = _screen().view.camera()
	var turn: int = posmod(quarter - rig.quarter, 4)
	if turn != 0:
		rig.rotate_quarter(turn)
	rig.set_zoom(zoom)
	rig.focus_on(Vector3(focus_tile.x * World.TILE, height, focus_tile.y * World.TILE), true)


func _shot(size_name: String, shot: String) -> void:
	var screen: UiParkScreen = _screen()
	await _clear(screen)
	_hold(false)
	_sunny()
	match shot:
		"1_hero":
			_look(FAIR_TILE, FAIR_ZOOM, FAIR_TURN)
			await _frames(4)
			var best: Array = _best_spot(["coaster", "wooden"], Vector2(0.5, 0.36))
			if best.is_empty():
				print("SHOTS hero: no spot on screen")
			else:
				await _catch(str(best[0]), float(best[1]))
		"2_coaster":
			var ride: Ride = _park.rides.ride(int(_ids().get("coaster", 0)))
			if ride == null:
				return
			var top: float = _loop_top(ride.track)
			# The middle of the train at the top of the loop.
			await _catch("coaster", top + ride.track.train_length() * 0.5)
			var at: Vector3 = ride.track.frame_at_distance(top).origin
			# Turn 3 shows the train on the near side, by the station street.
			_look(Vector2(at.x, at.z) / World.TILE, 70.0, int(args.get("coaster_turn", "3")), at.y * 0.8)
		"4_front_seat":
			# The water coaster's first drop looks over the fair.
			await _seat(screen, str(args.get("seat", "water")), size_name, shot)
			return
		"4_front_seat_all":
			for role: String in ["coaster", "wooden", "water"]:
				await _seat(screen, role, size_name, "%s_%s" % [shot, role])
			return
		"5_night":
			# Higher, so the bursts over the pads are in the picture.
			_look(FAIR_TILE, FAIR_ZOOM, FAIR_TURN, 34.0)
			await _fireworks(size_name, shot)
			return
		"6_ready":
			_daylight()
			_look(FAIR_TILE, FAIR_ZOOM, FAIR_TURN)
			await _frames(20)
			screen.open_ready_coasters()
		"7_ride":
			_daylight()
			_look(FAIR_TILE + Vector2(-4, 0), FAIR_ZOOM, FAIR_TURN)
			screen.open_panel("ride", int(_ids().get("coaster", 0)))
		"8_campaign":
			await _campaign(size_name)
			return
		"3_builder":
			await _builder_shot(size_name)
			return
		"a_park2":
			_look(Vector2(34, 38), 24.0, 2)
		"feature":
			await _feature()
			return
		_:
			print("SHOTS unknown shot ", shot)
			return
	await _frames(90)
	await _save(size_name, shot)


func _ids() -> Dictionary:
	return _builder.get("ids")


func _sunny() -> void:
	_park.weather.kind = Weather.Kind.SUNNY
	_park.weather.next_kind = Weather.Kind.SUNNY
	_park.weather.temperature = 24
	_park.weather.next_temperature = 24


## Closes every card, panel and tool, as a player would before a picture.
func _clear(screen: UiParkScreen) -> void:
	if screen.view.is_riding():
		screen.view.stop_ride_view(false)
	for layer: Control in screen.layers.duplicate():
		if is_instance_valid(layer):
			layer.queue_free()
	screen.layers.clear()
	for panel: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(panel)
	if screen.tools.tool_name() != "":
		screen.tools.close_tool()
	await _frames(3)


## The point on the tracks of the roles nearest the screen point want (0 to
## 1 of the picture), counting only crests and steep drops in the upper half
## of each track's height. Gives [role, distance] or [].
func _best_spot(roles: Array, want: Vector2) -> Array:
	var cam: Camera3D = _screen().view.camera().camera()
	var size: Vector2 = Vector2(_sub.size)
	var best: Array = []
	var best_score: float = INF
	for role: String in roles:
		var ride: Ride = _park.rides.ride(int(_ids().get(role, 0)))
		if ride == null or ride.track == null:
			continue
		var t: TrackRide = ride.track
		var low: float = INF
		var high: float = -INF
		var d: float = 0.0
		while d < t.length():
			var y: float = t.frame_at_distance(d).origin.y
			low = minf(low, y)
			high = maxf(high, y)
			d += 2.0
		d = 0.0
		while d < t.length():
			var p: Vector3 = t.frame_at_distance(d).origin
			var before: float = t.frame_at_distance(fposmod(d - 3.0, t.length())).origin.y
			var after: float = t.frame_at_distance(fposmod(d + 3.0, t.length())).origin.y
			var crest: bool = p.y >= before and p.y >= after
			var drop: bool = after < p.y - 2.0
			if p.y > low + (high - low) * 0.5 and (crest or drop) and not cam.is_position_behind(p):
				var s: Vector2 = cam.unproject_position(p) / size
				var score: float = s.distance_to(want) + (0.0 if crest else 0.05)
				if score < best_score:
					best_score = score
					best = [role, d]
			d += 1.0
	if not best.is_empty():
		print("SHOTS best spot %s at %.0f m (score %.3f)" % [best[0], best[1], best_score])
	return best


## The highest point of the first loop piece.
func _loop_top(t: TrackRide) -> float:
	for i: int in t.segments.size():
		if t.segments[i].piece.contains("loop"):
			var best: float = t.segment_start(i)
			var high: float = -INF
			var d: float = t.segment_start(i)
			while d < t.segment_start(i) + t.segments[i].length:
				var y: float = t.frame_at_distance(d).origin.y
				if y > high:
					high = y
					best = d
				d += 0.25
			return best
	return t.length() * 0.5


## Runs the park, held on screen, until the front of a train of the ride is
## at want metres, a tick a frame for the last stretch.
func _catch(role: String, want: float) -> void:
	var ride: Ride = _park.rides.ride(int(_ids().get(role, 0)))
	if ride == null or ride.track == null:
		print("SHOTS no %s to catch" % role)
		return
	var t: TrackRide = ride.track
	var total: float = t.length()
	want = fposmod(want, total)
	_hold(true)
	var before: float = INF
	var done: int = 0
	for i: int in 40000:
		done = i
		var ahead: float = fposmod(want - t.trains[0].front, total)
		var moving: bool = t.trains[0].phase != TrackTrain.Phase.STATION
		if moving and (ahead < 0.6 or (before < 8.0 and ahead > before + 1.0)):
			break
		before = ahead if moving else INF
		_park.tick()
		if (moving and ahead < 30.0) or i % 200 == 0:
			_sunny()
			await _frames(1)
	print("SHOTS caught %s after %d ticks: front %.1f of %.1f, speed %.1f" % [role, done, t.trains[0].front, want, t.speed(0)])
	await _frames(8)


## Runs the night to the show, a tick a frame, and keeps the picture with the
## most sparks in the air.
func _fireworks(size_name: String, shot: String) -> void:
	var screen: UiParkScreen = _screen()
	var fw: Fireworks = _park.day_night.fireworks
	var pos: int = DayNight.position_at(_park.clock.tick)
	_park.clock.tick += posmod(Fireworks.START_POSITION - 2 - pos, DayNight.CYCLE_TICKS)
	_hold(true)
	await _frames(20)
	var best: float = 0.0
	for i: int in 3000:
		_park.tick()
		_sunny()
		await _frames(1)
		var live: int = screen.view.fireworks.live_sparks()
		# A fresh burst lights the whole park white for a moment: the best
		# picture has many sparks and little of that flash.
		var score: float = float(live) * clampf(1.0 - 1.6 * _flash(screen.view.fireworks), 0.05, 1.0)
		if score > best * 1.1 and live > 200:
			best = score
			await _save(size_name, shot)
			print("SHOTS fireworks: %d sparks, score %.0f at tick %d" % [live, score, i])
		if i > 60 and not fw.is_running(_park.clock.tick):
			break
	_hold(false)


## How strong the light of the brightest burst is on the park now, as the
## fireworks view works it out (0 to about 1).
func _flash(fw: Node) -> float:
	var now: float = float(fw.get("_now"))
	var most: float = 0.0
	for f: Array in fw.get("_flashes"):
		var age: float = now - float(f[0])
		if age < 0.0 or age > 4.0:
			continue
		most = maxf(most, float(f[3]) * smoothstep(0.0, 0.05, age) * exp(-age))
	return most


## Rides the coaster of the role from its own Ride it button, held at the top
## of the first drop, and takes the ride camera's own screen.
func _seat(screen: UiParkScreen, role: String, size_name: String, shot: String) -> void:
	var id: int = int(_ids().get(role, 0))
	var ride: Ride = _park.rides.ride(id)
	if ride == null or ride.track == null:
		return
	var t: TrackRide = ride.track
	var want: float = _drop_at(t) - 8.0
	# Wait in the station first, so the ride along starts in the front seat.
	await _catch(role, want)
	await _clear(screen)
	screen.open_panel("ride", id)
	await _frames(4)
	var panel: UiInfoPanel = null
	for p: UiInfoPanel in screen.panels:
		if p.object_id == id:
			panel = p
	if panel == null or not panel.has_method("_ride_along"):
		print("SHOTS %s: no ride panel" % role)
		return
	panel.call("_ride_along")
	for p2: UiInfoPanel in screen.panels.duplicate():
		screen.close_panel(p2)
	await _frames(60)
	await _save(size_name, shot)
	await _clear(screen)
	await _frames(10)


## The steepest point in the 80 m after the last lift piece.
func _drop_at(t: TrackRide) -> float:
	var from: float = 0.0
	for i: int in t.segments.size():
		if t.segments[i].flags & TrackSegment.FLAG_LIFT:
			from = t.segment_start(i) + t.segments[i].length
	var best: float = from
	var steep: float = 0.0
	var d: float = from
	while d < from + 80.0:
		var a: float = t.frame_at_distance(fposmod(d, t.length())).origin.y
		var b: float = t.frame_at_distance(fposmod(d + 1.0, t.length())).origin.y
		if b - a < steep:
			steep = b - a
			best = d
		d += 0.5
	return best


func _campaign(size_name: String) -> void:
	CampaignProgress.path_override = "user://dev/store_campaign.json"
	var record: CampaignProgress = CampaignProgress.new()
	record.record_win("clover_meadow_slice", 1, 9, 7, 2846000, 5)
	record.record_win("s02_brookside_commons", 2, 2, 14, 3120000, 5)
	record.record_win("s03_pinecone_hollow", 2, 7, 17, 3500000, 5)
	record.record_milestones("s04_harbor_lights_pier", 3)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://dev"))
	record.save_file()
	_shell.show_screen(UiAppShell.Screen.CAMPAIGN)
	await _frames(80)
	await _save(size_name, "8_campaign")
	await _enter(_park)


## A second park with a coaster begun on open land, asked to finish it with
## the builder's Finish it for me.
func _builder_shot(size_name: String) -> void:
	var b: RefCounted = ShotsPark.new()
	var park: Park = b.call("build", 7, true)
	var half: int = int((b.get("ids") as Dictionary).get("half", 0))
	for n: String in b.get("notes"):
		print("SHOTS builder park: ", n)
	park.weather.kind = Weather.Kind.SUNNY
	park.weather.next_kind = Weather.Kind.SUNNY
	park.weather.temperature = 24
	park.weather.next_temperature = 24
	_set_light("day", park)
	await _enter(park)
	var screen: UiParkScreen = _shell.park_screen
	if half == 0:
		print("SHOTS no half built coaster")
		return
	screen.tools.edit_track(half, false)
	await _frames(6)
	var rig: CameraRig = screen.view.camera()
	var turn: int = posmod(0 - rig.quarter, 4)
	if turn != 0:
		rig.rotate_quarter(turn)
	rig.set_zoom(40.0)
	rig.focus_on(Vector3(12.0 * World.TILE, 0.0, 54.0 * World.TILE), true)
	var tool: TrackTool = screen.tools.track
	var panel: UiTrackPanel = screen.track_panel
	if panel != null and panel.controls.has(&"context"):
		(panel.controls[&"context"] as UiButton).pressed.emit()
	var waited: int = 0
	while tool != null and tool.is_searching() and waited < 1200:
		await _frames(1)
		waited += 1
	await _frames(30)
	if panel != null:
		print("SHOTS builder strip: '%s' / '%s'" % [panel.strip.label, panel.strip.sub_label])
	await _save(size_name, "3_builder")


## Prairie grass and wildflowers along the bottom of the feature graphic,
## drawn in code like the icon.
class Prairie extends Control:
	func _draw() -> void:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 11
		var w: float = size.x
		var h: float = size.y
		var greens: Array[Color] = [Color("3f6b2f"), Color("587f34"), Color("8a8a3a"), Color("c49a4a"), Color("2f5a28"), Color("a88a3c")]
		for i: int in 420:
			var x: float = rng.randf_range(-20.0, w + 20.0)
			var tall: float = rng.randf_range(0.35, 1.0) * h
			var lean: float = rng.randf_range(-40.0, 40.0)
			var bw: float = rng.randf_range(5.0, 11.0)
			var c: Color = greens[rng.randi_range(0, greens.size() - 1)]
			var tip: Vector2 = Vector2(x + lean, h - tall)
			var mid: Vector2 = Vector2(x + lean * 0.35, h - tall * 0.55)
			draw_colored_polygon(PackedVector2Array([Vector2(x - bw, h + 2.0), mid + Vector2(-bw * 0.6, 0.0), tip, mid + Vector2(bw * 0.6, 0.0), Vector2(x + bw, h + 2.0)]), c)
		var flowers: Array[Color] = [Color("ffd23a"), Color("ff7a9a"), Color("ffffff"), Color("c88cff"), Color("ff9a3a")]
		for i: int in 70:
			var p: Vector2 = Vector2(rng.randf_range(0.0, w), rng.randf_range(h * 0.35, h * 0.95))
			var r: float = rng.randf_range(7.0, 13.0) * (0.5 + p.y / h)
			draw_line(p, p + Vector2(0.0, r * 3.0), Color("3f8a3a"), 2.5)
			for k: int in 5:
				var a: float = TAU * float(k) / 5.0
				draw_circle(p + Vector2(cos(a), sin(a)) * r * 0.7, r * 0.55, flowers[i % flowers.size()])
			draw_circle(p, r * 0.4, Color("ffe066"))


## The feature graphic: the fair at golden hour from a low perspective view,
## the wooden coaster behind it, prairie grass in front and the name. The name
## is name= on the command line, or the game's name from project.godot.
func _feature() -> void:
	var screen: UiParkScreen = _screen()
	var title: String = str(args.get("name", ProjectSettings.get_setting("application/config/name", "Coaster")))
	var keep: Vector2i = _sub.size
	_sub.size = FEATURE_SIZE * 2
	screen.hud.modulate = Color(1.0, 1.0, 1.0, 0.0)
	_set_light("golden")
	await _frames(10)
	var view: ParkView = screen.view
	var cam: Camera3D = Camera3D.new()
	cam.fov = float(args.get("fov", "42"))
	cam.near = 0.5
	cam.far = 1600.0
	view.add_child(cam)
	var from: PackedStringArray = str(args.get("eye", "210,34,250")).split(",")
	var to: PackedStringArray = str(args.get("at", "100,14,96")).split(",")
	cam.look_at_from_position(Vector3(float(from[0]), float(from[1]), float(from[2])), Vector3(float(to[0]), float(to[1]), float(to[2])), Vector3.UP)
	view.camera().camera().current = false
	cam.make_current()
	ModelStyle.set_view_haze(160.0, 950.0)
	var env: Environment = view.lighting.env
	if env != null and env.sky != null and env.sky.sky_material is ShaderMaterial:
		(env.sky.sky_material as ShaderMaterial).set_shader_parameter("eye_sky", 1.0)
	var layer: CanvasLayer = CanvasLayer.new()
	_sub.add_child(layer)
	var grass: Prairie = Prairie.new()
	grass.position = Vector2(0.0, float(_sub.size.y) * 0.8)
	grass.size = Vector2(float(_sub.size.x), float(_sub.size.y) * 0.2)
	layer.add_child(grass)
	var label: Label = Label.new()
	label.text = title
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.position = Vector2(70.0, 50.0)
	label.size = Vector2(float(_sub.size.x) * float(args.get("wrap", "0.5")), 400.0)
	var ls: LabelSettings = LabelSettings.new()
	ls.font = UiTheme.font(800)
	ls.font_size = int(args.get("font", "132"))
	ls.line_spacing = -18.0
	ls.font_color = Color.WHITE
	ls.outline_size = 22
	ls.outline_color = Color("1d2a5c")
	ls.shadow_size = 18
	ls.shadow_color = Color(0.05, 0.05, 0.15, 0.45)
	ls.shadow_offset = Vector2(0.0, 8.0)
	label.label_settings = ls
	layer.add_child(label)
	await _frames(90)
	await RenderingServer.frame_post_draw
	var image: Image = _sub.get_texture().get_image()
	image.resize(FEATURE_SIZE.x, FEATURE_SIZE.y, Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	var path: String = out_dir + "feature_graphic.png"
	print("SHOTS saved %s %s" % [path, "ok" if image.save_png(_abs(path)) == OK else "FAILED"])
	layer.queue_free()
	cam.queue_free()
	view.camera().camera().make_current()
	ModelStyle.set_view_haze(0.0, 0.0)
	if env != null and env.sky != null and env.sky.sky_material is ShaderMaterial:
		(env.sky.sky_material as ShaderMaterial).set_shader_parameter("eye_sky", 0.0)
	screen.hud.modulate = Color.WHITE
	_sub.size = keep
	await _frames(10)


## Saves the picture as 24 bit with no alpha. No passing notice is in it.
func _save(size_name: String, shot: String) -> void:
	var hud: Control = _shell.park_screen.hud if _shell.park_screen != null and _shell.park_screen.is_inside_tree() else null
	_sunny()
	for i: int in 3:
		if hud != null:
			(hud.get("toast_panel") as Control).visible = false
		await process_frame
	if hud != null:
		(hud.get("toast_panel") as Control).visible = false
	await RenderingServer.frame_post_draw
	if hud != null and (hud.get("toast_panel") as Control).visible:
		print("SHOTS %s: a notice showed, picture not kept" % shot)
		return
	var image: Image = _sub.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var path: String = "%s%s_%s.png" % [out_dir, size_name, shot]
	var err: Error = image.save_png(_abs(path))
	print("SHOTS saved %s %s" % [path, "ok" if err == OK else "FAILED"])
