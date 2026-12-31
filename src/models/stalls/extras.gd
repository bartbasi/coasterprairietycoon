# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## The second counter of a stall (docs/design/FEATURES.md, F8): "hatch2", drawn
## only when the stall has two counters. A second serving window sits in the
## right side of the stall: a lit window in a white frame, a shelf, a small
## striped awning with bulbs, and a server in a hat behind the shelf. The side
## wall is found from the finished model, so it fits every body shape. Food and
## drink stalls and shops only. "server_xf" is where the second server stands
## (the view lights it).

## The stalls that take a second counter: every food stall, drink stall and shop.
const IDS: Array[String] = [
	"balloon_shop", "burger_stall", "candy_apple_stall", "chicken_stall", "coffee_stall", "cotton_candy_stall",
	"donut_stall", "fries_stall", "hat_shop", "hot_chocolate_stall", "hotdog_stall", "ice_cream_stall",
	"lemonade_stall", "noodle_stall", "pizza_stall", "plush_shop", "popcorn_stall", "pretzel_stall",
	"soft_drink_stall", "sunglasses_shop", "taco_stall", "tshirt_shop",
]


## Adds "hatch2". Safe to call on any model.
static func apply(model_id: String, res: ModelResult) -> void:
	if res == null or res.mesh == null or not IDS.has(model_id):
		return
	var look: Dictionary = StallLooks.look(model_id)
	var wx: float = clampf(_wall_x(res.mesh), 0.7, 1.7)
	var trim: Color = StallKit.g(StallKit.P_WHITE)
	var glow: Color = ModelStyle.glow(ModelStyle.hex_lin("#FFE9A8"))
	var awn_a: Color = look.get("awn_a", StallKit.c(StallKit.P_RED))
	var awn_b: Color = look.get("awn_b", StallKit.c(StallKit.P_WHITE))
	var apron: Color = awn_b
	var hat: Color = awn_a
	var skin: Color = StallKit.c("#F0C9A0")
	var navy: Color = StallKit.c(StallKit.P_NAVY)
	var kit: MeshKit = MeshKit.new()
	# The lit window and its white frame.
	kit.block(Vector3(wx, 1.0, -0.5), Vector3(wx + 0.04, 2.1, 0.5), glow, 0.0)
	kit.block(Vector3(wx, 0.92, -0.62), Vector3(wx + 0.12, 1.02, 0.62), trim, 0.0)
	kit.block(Vector3(wx, 2.1, -0.62), Vector3(wx + 0.12, 2.2, 0.62), trim, 0.0)
	for sz: float in [-1.0, 1.0]:
		kit.block(Vector3(wx, 1.0, sz * 0.5 - 0.06 + 0.06 * sz), Vector3(wx + 0.12, 2.1, sz * 0.5 + 0.06 + 0.06 * sz), trim, 0.0)
	# The shelf.
	kit.block(Vector3(wx, 0.98, -0.7), Vector3(wx + 0.5, 1.08, 0.7), trim, 0.0)
	# A small striped awning with a valance and bulbs.
	for k: int in 4:
		var z0: float = -0.8 + 0.4 * float(k)
		var col: Color = awn_a if k % 2 == 0 else awn_b
		kit.block(Vector3(wx, 2.3, z0), Vector3(wx + 0.75, 2.4, z0 + 0.4), col, 0.0)
		kit.block(Vector3(wx + 0.7, 2.12, z0), Vector3(wx + 0.75, 2.3, z0 + 0.4), col, 0.0)
	for k2: int in 3:
		var bulb: Color = ModelStyle.glow(ModelStyle.hex_lin("#FFE49A"))
		kit.sphere(Vector3(wx + 0.74, 2.08, -0.5 + 0.5 * float(k2)), 0.07, bulb, 5, 3, true)
	# The server, standing half in the wall so the bust shows over the shelf.
	var sx: float = wx + 0.1
	kit.cylinder(Vector3(sx, 0.9, 0.0), Vector3(sx, 1.6, 0.0), 0.26, 0.22, 8, apron, true, true)
	kit.sphere(Vector3(sx, 1.82, 0.0), 0.2, skin, 8, 5, true)
	kit.sphere(Vector3(sx + 0.17, 1.86, -0.07), 0.03, navy, 4, 3, true)
	kit.sphere(Vector3(sx + 0.17, 1.86, 0.07), 0.03, navy, 4, 3, true)
	kit.cylinder(Vector3(sx, 1.98, 0.0), Vector3(sx, 2.18, 0.0), 0.17, 0.2, 8, hat, true, true)
	for sz2: float in [-1.0, 1.0]:
		kit.cylinder(Vector3(sx, 1.45, sz2 * 0.25), Vector3(sx + 0.3, 1.1, sz2 * 0.3), 0.06, 0.06, 5, apron, true, true)
	res.extras["hatch2"] = {
		"mesh": kit.build(false),
		"parts": [],
		"server_xf": Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx, 0.14, 0.0)),
	}


## The x of the right side wall: the farthest the body reaches at counter
## height near the middle of the side.
static func _wall_x(mesh: ArrayMesh) -> float:
	var best: float = 0.0
	# The kept lists on a worker, so nothing is read back there.
	for p: Vector3 in MeshKit.verts_of(mesh):
		if p.y > 0.9 and p.y < 2.0 and absf(p.z) < 0.8:
			best = maxf(best, p.x)
	return best
