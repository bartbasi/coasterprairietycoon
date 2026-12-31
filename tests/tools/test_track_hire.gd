# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride that broke down while nobody can fix it: the builder's context button
## hires a mechanic with one tap, the wage in its words, as the ride page and the
## next step line do. Once one works here, the builder waits for the repair.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")
const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")

var rig: Variant
var host: ToolHost
var track: TrackTool
var park: Park
var ride: Ride


func after_each() -> void:
	if rig != null:
		rig.free_all()
	rig = null


func _open() -> void:
	park = Fx.park(96)
	var ids: Array = ["straight"] + Fx.hill(3, true) + ["straight"]
	ride = Fx.layout(park, 20, 40, 0, ids, false)
	assert_not_null(ride, "built")
	ride.opened_tick = 5
	# Staff come in at the park's entrance: one path tile far from the ride.
	assert_true(park.execute(WorldArea.path_place([[80, 80, 0, -1]], PathNode.KIND_PATH, "paved")).ok, "the entrance path")
	var gate: Array[PathNode] = park.world.paths.nodes_at(Vector2i(80, 80))
	assert_false(gate.is_empty(), "a node there")
	if not gate.is_empty():
		park.world.gate_node = gate[0].id
	rig = Rig.new(park)
	host = rig.host
	host.edit_track(ride.id)
	track = host.track
	track.search_at_once = true


func test_one_tap_hires_a_mechanic_for_a_broken_ride() -> void:
	_open()
	if ride == null:
		return
	ride.state = Ride.State.BROKEN
	assert_eq(track.waiting_kind(), TrackTool.Wait.BROKEN)
	assert_true(track.needs_mechanic())
	assert_eq(track.context_action(), "hire")
	var wage: int = park.staff.wage("mechanic", 1)
	assert_true(wage > 0, "a mechanic is paid")
	assert_true(track.waiting_words().ends_with("One costs %s a month." % ToolText.money(wage)), track.waiting_words())
	var fee: int = StaffStore.HIRE_FEE
	assert_eq(track.context_label(), "Hire a mechanic, %s" % ToolText.money(fee))
	var cash: int = park.finance.cash
	track.run_context()
	assert_eq(cash - park.finance.cash, fee, "the tap takes what the button says")
	assert_eq(park.staff.count_of("mechanic"), 1, "one tap, one mechanic")
	assert_false(track.needs_mechanic())
	assert_eq(track.waiting_words(), TrackTool.WAIT_BROKEN, "now it waits for the repair")
	assert_ne(track.context_action(), "hire", "no second one")
	# A second tap does not hire another.
	assert_false(track.hire_mechanic())
	assert_eq(park.staff.count_of("mechanic"), 1)


func test_without_money_the_button_names_no_wage() -> void:
	_open()
	if ride == null:
		return
	ride.state = Ride.State.BROKEN
	park.finance.enabled = false
	assert_eq(track.context_label(), "Hire a mechanic")
	assert_eq(track.waiting_words(), TrackTool.WAIT_BROKEN_HIRE)


func test_a_ride_that_runs_offers_no_hire() -> void:
	_open()
	if ride == null:
		return
	assert_false(track.needs_mechanic(), "not broken")
	assert_ne(track.context_action(), "hire")
