# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The extras of the flat rides (docs/design/FEATURES.md, F4), made the same way
## for every ride from its finished model: "bulbs" (a bulb rail around the base),
## "show_<kind>" (the effect of one kind, at the four corners), "padded" (a
## cushion at every seat, in the trim color) and "jets" (water jets along the
## rail, boats only). They are drawn only when the player has fitted them. The
## plain model never includes them. A ride takes the extras that its definition
## lists in "extras"; the table below says the same in letters (l lights,
## e effects, s seats, p splash) and a test keeps the two in step.

const TRIM: String = "#F2B134"
const PLATFORM_Y: float = 0.6
## Effects by kind. Rides that are not named here get sparkles.
const SHOW_KINDS: Dictionary = {
	"steam": ["rocket_tower", "clockwork_titan", "clockwork_whirl", "propeller", "dock_crane", "lava_launcher", "orbit_works", "tugboat_rock", "firebird", "meteor_strike", "twin_hammers", "thunder_claw", "double_blast", "big_beat", "spin_drum"],
	"bells": ["carousel", "grand_carousel", "music_box", "circus_tent", "fun_house", "umbrella_whirl", "busy_bees", "rolling_barrels", "caterpillar_dash", "frog_hoppers", "hula_disc", "flower_power", "big_wheel"],
	"bubbles": ["jellyfish_drift", "deep_dive", "kraken_tubs", "sea_serpent_spin", "whale_tail", "spinning_cups", "wishing_well", "half_pipe_surf", "ice_breaker", "snow_sleds", "balloon_rise"],
}

## model id -> letters of the extras its ride takes.
const TABLE: Dictionary = {
	"airship_swing": "les", "balloon_rise": "les", "beetle_bowl": "les",
	"big_beat": "les", "big_wheel": "les", "black_hole": "les",
	"bumper_boats": "lsp", "bumper_cars": "les", "busy_bees": "les",
	"canyon_swing": "les", "carousel": "les", "caterpillar_dash": "les",
	"cinema_3d": "le", "circus_tent": "le", "clockwork_titan": "les",
	"clockwork_whirl": "les", "comet_swings": "les", "crossfire": "les",
	"cyclone_disc": "les", "deep_dive": "les", "dock_crane": "les",
	"double_blast": "les", "dragon_chase": "les", "firebird": "les",
	"flip_gondola": "les", "flower_power": "les", "flying_carpet": "les",
	"freefall_tower": "les", "frog_hoppers": "les", "fun_house": "le",
	"grand_carousel": "les", "gravity_garden": "les", "great_pendulum": "les",
	"gyro_rings": "les", "half_pipe_surf": "les", "haunted_house": "le",
	"hedge_maze": "le", "hula_disc": "les", "ice_breaker": "les",
	"jellyfish_drift": "les", "kraken_tubs": "les", "lantern_wheel": "les",
	"lava_launcher": "les", "looping_ship": "les", "mantis_strike": "les",
	"meteor_strike": "les", "mini_golf": "le", "moon_hopper": "les",
	"motion_simulator": "les", "music_box": "les", "nova_wheel": "les",
	"observation_tower": "les", "orbit_works": "les", "propeller": "les",
	"red_planet": "les", "rising_ring": "les", "rocket_tower": "les",
	"rodeo_bulls": "les", "rolling_barrels": "les", "rowing_boats": "lsp",
	"scorpion_sting": "les", "sea_serpent_spin": "les", "sky_hook": "les",
	"sky_needle": "les", "snap_jaws": "les", "snow_sleds": "les",
	"spin_drum": "les", "spinning_cups": "les", "spiral_slide": "le",
	"storm_chasers": "les", "storm_king": "les", "swan_boats": "lsp",
	"swing_tower": "les", "swinging_ship": "les", "tesla_coils": "les",
	"thunder_claw": "les", "tugboat_rock": "les", "tumble_bench": "les",
	"twin_hammers": "les", "twisting_arm": "les", "umbrella_whirl": "les",
	"viper_pit": "les", "whale_tail": "les", "whirlwind_tower": "les",
	"windmill_wheel": "les", "wishing_well": "les",
}


## Adds the extras the model's ride takes. Safe to call on any model.
static func apply(model_id: String, res: ModelResult) -> void:
	if res == null or res.mesh == null or not TABLE.has(model_id):
		return
	var letters: String = TABLE[model_id]
	var box: Rect2 = _platform(res.mesh)
	var top: float = _top(res.mesh)
	if letters.contains("l"):
		res.extras["bulbs"] = {"mesh": _bulbs(box, 0.0, false), "parts": []}
	if letters.contains("e"):
		res.extras["show_" + show_kind(model_id)] = {"mesh": _show(show_kind(model_id), box, top), "parts": []}
	if letters.contains("s") and not res.seats.is_empty():
		res.extras["padded"] = _padded(res)
	if letters.contains("p"):
		res.extras["jets"] = {"mesh": _bulbs(box, 0.0, true), "parts": []}


## The kind of effect a model has.
static func show_kind(model_id: String) -> String:
	for kind: String in SHOW_KINDS:
		if (SHOW_KINDS[kind] as Array).has(model_id):
			return kind
	return "sparkle"


## The ground plan of the ride: the xz box of its low parts (the platform),
## or of the whole base mesh when nothing is low. Never wider than 7.6 m.
static func _platform(mesh: ArrayMesh) -> Rect2:
	var lo: Vector2 = Vector2(INF, INF)
	var hi: Vector2 = Vector2(-INF, -INF)
	var all_lo: Vector2 = Vector2(INF, INF)
	var all_hi: Vector2 = Vector2(-INF, -INF)
	# The kept lists on a worker, so nothing is read back there.
	for p: Vector3 in MeshKit.verts_of(mesh):
		all_lo = Vector2(minf(all_lo.x, p.x), minf(all_lo.y, p.z))
		all_hi = Vector2(maxf(all_hi.x, p.x), maxf(all_hi.y, p.z))
		if p.y < PLATFORM_Y:
			lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
			hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	if lo.x > hi.x:
		lo = all_lo
		hi = all_hi
	if lo.x > hi.x:
		return Rect2(-1.0, -1.0, 2.0, 2.0)
	var c: Vector2 = (lo + hi) * 0.5
	var half: Vector2 = Vector2(minf((hi.x - lo.x) * 0.5, 3.8), minf((hi.y - lo.y) * 0.5, 3.8))
	half = Vector2(maxf(half.x, 0.8), maxf(half.y, 0.8))
	return Rect2(c - half, half * 2.0)


static func _top(mesh: ArrayMesh) -> float:
	var top: float = 0.0
	for p: Vector3 in MeshKit.verts_of(mesh):
		top = maxf(top, p.y)
	return top


## A rail of posts with a bulb on each (jets: a thin water jet on each post).
static func _bulbs(box: Rect2, _unused: float, jets: bool) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var trim: Color = ModelStyle.metal(ModelStyle.hex_lin(TRIM))
	var lamp: Color = ModelStyle.glow(ModelStyle.hex_lin("#FFE49A"))
	var water: Color = ModelStyle.glass(ModelStyle.hex_lin("#6FD0FF"))
	var white_drop: Color = ModelStyle.gloss(ModelStyle.hex_lin("#FFFFFF"))
	var inset: float = 0.1
	var lo: Vector2 = box.position + Vector2(inset, inset)
	var hi: Vector2 = box.end - Vector2(inset, inset)
	var corners: Array[Vector2] = [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
	for i: int in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		var n: int = maxi(int(a.distance_to(b) / (1.4 if jets else 0.7)), 2)
		for k: int in n:
			var p: Vector2 = a.lerp(b, float(k) / float(n))
			if jets:
				var drift: Vector2 = (box.get_center() - p).normalized() * 0.35
				kit.cylinder(Vector3(p.x, 0.1, p.y), Vector3(p.x + drift.x * 1.6, 1.9, p.y + drift.y * 1.6), 0.1, 0.04, 5, water, false, false)
				kit.sphere(Vector3(p.x + drift.x * 1.6, 1.95, p.y + drift.y * 1.6), 0.2, water, 6, 4, true)
				kit.sphere(Vector3(p.x + drift.x * 2.2, 1.5, p.y + drift.y * 2.2), 0.12, white_drop, 4, 3, true)
				continue
			kit.cylinder(Vector3(p.x, 0.0, p.y), Vector3(p.x, 0.42, p.y), 0.035, 0.03, 4, trim, false, false)
			kit.sphere(Vector3(p.x, 0.5, p.y), 0.085, lamp, 5, 3, true)
		if not jets:
			var c0: Vector3 = Vector3(a.x, 0.4, a.y)
			var c1: Vector3 = Vector3(b.x, 0.4, b.y)
			kit.cylinder(c0, c1, 0.018, 0.018, 3, trim, false, false)
	return kit.build(false)


## One effect at each corner of the ride. Large and bright, so that it reads
## at play zoom (about 30 px per tile edge on a phone).
static func _show(kind: String, box: Rect2, top: float) -> ArrayMesh:
	var kit: MeshKit = MeshKit.new()
	var white: Color = ModelStyle.gloss(ModelStyle.hex_lin("#FFFFFF"))
	var gold: Color = ModelStyle.metal(ModelStyle.hex_lin(TRIM))
	var glow: Color = ModelStyle.glow(ModelStyle.hex_lin("#FFE066"))
	var glow2: Color = ModelStyle.glow(ModelStyle.hex_lin("#FF7AD0"))
	var bubble: Color = ModelStyle.glass(ModelStyle.hex_lin("#7FD6FF"))
	var rim: Color = ModelStyle.gloss(ModelStyle.hex_lin("#38B6FF"))
	var y0: float = clampf(top * 0.25, 1.2, 2.4)
	var corners: Array[Vector2] = [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	var center: Vector2 = box.get_center()
	for i: int in 4:
		var p: Vector2 = corners[i].lerp(center, 0.1)
		match kind:
			"steam":
				kit.cylinder(Vector3(p.x, 0.0, p.y), Vector3(p.x, y0 - 0.3, p.y), 0.14, 0.1, 6, ModelStyle.metal(ModelStyle.hex_lin("#C9D1DC")), true, true)
				for k: int in 4:
					kit.sphere(Vector3(p.x + 0.12 * float(k % 2), y0 + 0.5 * float(k), p.y), 0.3 + 0.1 * float(k), white, 7, 5, true)
			"bells":
				kit.cylinder(Vector3(p.x, 0.0, p.y), Vector3(p.x, y0 + 0.9, p.y), 0.05, 0.05, 5, gold, true, true)
				for s: float in [-1.0, 1.0]:
					var bx: float = p.x + s * 0.34
					kit.cylinder(Vector3(bx, y0 + 0.9, p.y), Vector3(bx, y0 + 0.7, p.y), 0.02, 0.02, 3, gold, false, false)
					kit.cylinder(Vector3(bx, y0 + 0.7, p.y), Vector3(bx, y0, p.y), 0.08, 0.34, 8, gold, true, true)
					kit.sphere(Vector3(bx, y0 - 0.04, p.y), 0.1, glow, 5, 3, true)
			"bubbles":
				for k: int in 5:
					var a: float = float(k) * 1.7 + float(i)
					kit.sphere(Vector3(p.x + cos(a) * 0.35, y0 + 0.45 * float(k), p.y + sin(a) * 0.35), 0.34 - 0.04 * float(k), bubble, 6, 4, true)
					kit.sphere(Vector3(p.x + cos(a) * 0.35 - 0.08, y0 + 0.45 * float(k) + 0.1, p.y + sin(a) * 0.35), 0.06, white, 4, 3, true)
				kit.cylinder(Vector3(p.x, 0.0, p.y), Vector3(p.x, y0 - 0.5, p.y), 0.12, 0.08, 6, rim, true, true)
			_:
				kit.cylinder(Vector3(p.x, 0.0, p.y), Vector3(p.x, y0 - 0.4, p.y), 0.04, 0.04, 4, gold, true, true)
				for k: int in 3:
					var xf: Transform3D = Transform3D(Basis(Vector3.UP, float(i) * 0.8 + float(k) * 0.9), Vector3(p.x, y0 + 0.55 * float(k), p.y))
					kit.star(xf, 0.55 - 0.1 * float(k), 0.08, glow if k % 2 == 0 else glow2, 4, 0.3)
	return kit.build(false)


## A round cushion under every rider, on the seat's own part.
static func _padded(res: ModelResult) -> Dictionary:
	var gold: Color = ModelStyle.metal(ModelStyle.hex_lin(TRIM))
	var base_kit: MeshKit = MeshKit.new()
	var kits: Dictionary = {}
	# Few sides when there are many seats, so the extra stays small.
	var sides: int = 8
	if res.seats.size() * 32 > 1500:
		sides = 6
	if res.seats.size() * 24 > 1500:
		sides = 4
	for seat: Dictionary in res.seats:
		var part: int = int(seat.get("part", -1))
		var xf: Transform3D = seat.get("xf", Transform3D.IDENTITY)
		var kit: MeshKit = base_kit
		if part >= 0:
			if not kits.has(part):
				kits[part] = MeshKit.new()
			kit = kits[part]
		kit.cylinder(xf * Vector3(0.0, -0.14, 0.0), xf * Vector3(0.0, -0.04, 0.0), 0.27, 0.25, sides, gold, true, true)
	var parts: Array = []
	var ids: Array = kits.keys()
	ids.sort()
	for part_id: int in ids:
		parts.append({"mesh": (kits[part_id] as MeshKit).build(false), "pivot": Transform3D.IDENTITY, "parent": part_id})
	var out: Dictionary = {"parts": parts}
	if not base_kit.verts.is_empty():
		out["mesh"] = base_kit.build(false)
	return out
