# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends RefCounted
## A sandbox park with launch pads, for the show editor tests.


static var _defs: DefLibrary = null


## The definitions, loaded once for all the tests of the run.
static func defs() -> DefLibrary:
	if _defs == null:
		_defs = DefLoader.new().load_all()
	return _defs


## A sandbox park from the real definitions. pads launch pads are placed by
## commands on free tiles near the middle.
static func park(pads: int = 3, seed_value: int = 51) -> Park:
	var p: Park = Park.new(defs(), seed_value)
	p.scenario.start(p, defs().scenario("sandbox_meadow"))
	p.execute(ParkArea.park_open(true))
	place_pads(p, pads)
	return p


## Places up to count pads on the first free owned tiles from the middle out.
static func place_pads(p: Park, count: int) -> int:
	var placed: int = 0
	var mid: Vector2i = Vector2i(p.world.width / 2, p.world.height / 2)
	for ring: int in 40:
		for dy: int in range(-ring, ring + 1):
			for dx: int in range(-ring, ring + 1):
				if placed >= count:
					return placed
				if maxi(absi(dx), absi(dy)) != ring or (dx + dy) % 3 != 0:
					continue
				var r: CommandResult = p.execute(WorldArea.scenery_place(Fireworks.LAUNCH_PAD, mid.x + dx, mid.y + dy, 0))
				if r.ok:
					placed += 1
	return placed
