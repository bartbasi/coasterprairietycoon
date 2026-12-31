# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Placing a design reads it once and checks it once (Park.apply_pending with
## DesignArea.plan_of), and gives the same park as checking it again in the
## apply did. A plan is never kept past its own command.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const DESIGN: String = "soapbox_derby_hay_bale_dash"


func _command(p: Park, tile: Vector2i) -> Dictionary:
	var d: TrackDesign = p.defs.designs[DESIGN]
	return DesignArea.design_place(d.to_dict(), tile.x, tile.y, 12, 0)


func test_a_place_reads_the_design_once() -> void:
	var p: Park = Fx.park(96, 12)
	var cmd: Dictionary = _command(p, Vector2i(30, 30))
	var before: int = TrackDesign.plans_built
	var res: CommandResult = p.execute(cmd)
	assert_true(res.ok, "placed: %s %s" % [res.error, res.data])
	assert_eq(TrackDesign.plans_built, before + 1, "one read of the design")


## The way it went before: Park.check, then the apply checking again.
func test_the_same_park_as_checking_twice() -> void:
	var a: Park = Fx.park(96, 12)
	var b: Park = Fx.park(96, 12)
	var res_a: CommandResult = a.execute(_command(a, Vector2i(30, 30)))
	var checked: CommandResult = b.check(_command(b, Vector2i(30, 30)))
	assert_true(checked.ok)
	var res_b: CommandResult = b.area_of("design_place").apply(b, _command(b, Vector2i(30, 30)))
	# As Park.apply_pending does after an apply.
	b.day_night.mark_dirty()
	b.services.mark_dirty()
	assert_true(res_a.ok and res_b.ok)
	assert_eq(res_a.cost, res_b.cost)
	assert_eq(res_a.inverse, res_b.inverse)
	for k: int in 100:
		a.tick()
		b.tick()
	assert_eq(SaveStore.state_hash(a), SaveStore.state_hash(b))


func test_a_hostile_design_still_meets_every_check() -> void:
	var p: Park = Fx.park(96, 12)
	var bad: Dictionary = _command(p, Vector2i(30, 30))
	((bad["design"] as Dictionary)["front"] as Array).reverse()
	assert_eq(p.execute(bad).error, "bad_design", "pieces that do not join")
	var area: CommandArea = p.area_of("design_place")
	assert_eq(area.apply(p, bad).error, "bad_design", "an apply on its own checks too")
	var cash: Dictionary = _command(p, Vector2i(30, 30))
	p.finance.add(p, "L01", -p.finance.cash)
	assert_eq(p.execute(cash).error, "no_cash")
	assert_eq(p.rides.ids.size(), 0, "nothing built")


func test_a_second_place_on_the_same_spot_is_checked_again() -> void:
	var p: Park = Fx.park(96, 12)
	var cmd: Dictionary = _command(p, Vector2i(30, 30))
	# Both in one queue: the second must see the first.
	p.submit(cmd)
	p.submit(cmd)
	var results: Array[CommandResult] = p.apply_pending()
	assert_true(results[0].ok, "the first fits")
	assert_eq(results[1].error, "blocked", "the second is in its way")
	assert_eq(p.rides.ids.size(), 1)
