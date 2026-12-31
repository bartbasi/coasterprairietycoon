# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Checks over every tracked ride and coaster type in data/: what the
## builder can offer them, and limits that must agree with each other.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## Every family a type lists can be built: a curve family needs its size, a
## long slope needs the large size, and every listed size needs its family.
## Splash boats listed long slopes without large curves, so the piece could
## never be picked.
func test_every_family_a_type_lists_can_be_built() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.rides.keys()
	ids.sort()
	var checked: int = 0
	for id: Variant in ids:
		var d: RideDef = lib.rides[id]
		if d.kind != "tracked":
			continue
		checked += 1
		var bad: PackedStringArray = TrackBuilder.unusable_families(d)
		assert_eq(bad.size(), 0, "%s: %s" % [id, "; ".join(bad)])
	assert_true(checked >= 27, "every tracked type checked (%d)" % checked)
	# The check itself: a made up type with the old splash boat pair.
	var odd: RideDef = RideDef.new()
	odd.track = {"families": ["straight", "curve_small", "long_slope"], "curve_sizes": ["small", "large"]}
	assert_eq(TrackBuilder.unusable_families(odd).size(), 2, "long slope without large curves, and a size without its family")


## A player who builds to the full height limit must not fail the test for
## speed. A train that drops the whole height from a standing start reaches
## v = sqrt(2 g h): from the looping coaster's 48 m, sqrt(2 x 9.81 x 48) =
## 30.7 m/s, so its top speed is 1.05 x 30.7 = 32.2, rounded up to 33. The
## 5 % also covers the lift's speed over the crest: from 6 m/s,
## sqrt(6^2 + 2 x 9.81 x 48) = 31.3 m/s. Powered rides hold their drive
## speed downhill, so theirs only has to be above the fastest drive.
func test_a_full_height_drop_is_within_the_top_speed() -> void:
	var lib: DefLibrary = Fx.library()
	var ids: Array = lib.rides.keys()
	ids.sort()
	for id: Variant in ids:
		var d: RideDef = lib.rides[id]
		if d.kind != "tracked":
			continue
		var h: float = float(d.track.get("max_height", 0.0))
		var top: float = float(d.track.get("max_speed", 0.0))
		if str(d.track.get("drive", "")) == "powered":
			assert_true(float(d.track.get("drive_max", 0.0)) <= top, "%s: drives at most %s m/s, top speed %s" % [id, d.track.get("drive_max"), top])
			continue
		var free: float = sqrt(2.0 * TrackRide.GRAVITY * h)
		var crest: float = sqrt(pow(float(d.track.get("lift_max", 0.0)), 2.0) + 2.0 * TrackRide.GRAVITY * h)
		assert_true(top >= 1.05 * free - 0.001, "%s: top speed %s m/s, a %s m drop gives %.1f, so at least %.1f" % [id, top, h, free, 1.05 * free])
		assert_true(top >= crest, "%s: over the crest at the lift's speed %.1f m/s" % [id, crest])
