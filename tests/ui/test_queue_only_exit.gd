# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A ride whose exit path touches only a queue: the panel says so in its own
## words and lights the exit path's tiles, then puts them out. An exit that is
## cut off some other way keeps the old words and lights nothing.

const Fixture: GDScript = preload("res://tests/sim/guests/guest_fixture.gd")

## What the view was asked to draw.
class SpyView extends ParkView:
	var calls: Array = []

	func show_tiles(tiles: Array[Vector2i], ok: bool) -> void:
		calls.append([tiles.duplicate(), ok])


var park: Park
var host: ToolHost
var spy: SpyView
var panel: UiRidePanel
var ride_id: int = 0


func before_each() -> void:
	park = Fixture.make_park()
	host = ToolHost.new()
	host.park = park
	spy = SpyView.new()
	host.view = spy
	# A carousel east of the main path, its exit path on the cross path at (15, 14).
	var placed: CommandResult = park.execute(RideArea.ride_place("carousel", 13, 10, 0))
	assert_true(placed.ok, "placed: %s" % placed.error)
	ride_id = int(placed.data.get("id", 0))
	assert_true(park.execute(RideArea.ride_gate(ride_id, "entrance", 13, 13, 2)).ok, "entrance")
	assert_true(park.execute(RideArea.ride_gate(ride_id, "exit", 15, 13, 2)).ok, "exit")
	var cut: Array = [Fixture.node_at(park, Vector2i(14, 14)), Fixture.node_at(park, Vector2i(16, 14))]
	assert_true(park.execute(WorldArea.path_remove(cut)).ok, "the cross path is cut either side of the exit")


func after_each() -> void:
	if panel != null:
		panel.free()
		panel = null
	spy.free()
	host.free()


func _panel() -> UiRidePanel:
	panel = UiRidePanel.new(ride_id, park, host)
	panel.refresh()
	return panel


## A queue line under the exit path, with free ends so nothing joins it to the exit.
func _queue_beside_the_exit() -> void:
	var line: CommandResult = park.execute(WorldArea.path_place([[14, 15, 0, -1], [15, 15, 0, -1], [16, 15, 0, -1]], PathNode.KIND_QUEUE, "paved"))
	assert_true(line.ok, "queue placed: %s" % line.error)


func test_an_exit_that_only_touches_the_queue_says_so_and_lights_its_tiles() -> void:
	_queue_beside_the_exit()
	var exit_id: int = Fixture.node_at(park, Vector2i(15, 14))
	assert_true(park.world.paths.island_touches_queue_only(exit_id), "the sim agrees")
	var shown: UiRidePanel = _panel()
	assert_eq(shown._problem.text, UiText.QUEUE_ONLY)
	assert_false(spy.calls.is_empty(), "the view was asked to draw")
	var last: Array = spy.calls.back()
	assert_eq(last[0], [Vector2i(15, 14)] as Array[Vector2i], "the exit path's tile")
	assert_false(last[1], "marked as not good")


func test_the_tiles_go_out_when_the_panel_goes() -> void:
	_queue_beside_the_exit()
	var shown: UiRidePanel = _panel()
	shown._light_tiles(false)
	var last: Array = spy.calls.back()
	assert_true((last[0] as Array).is_empty(), "an empty list clears the marks")
	assert_true(last[1])


func test_a_plain_cut_off_exit_keeps_the_old_words_and_lights_nothing() -> void:
	var shown: UiRidePanel = _panel()
	assert_false(shown._problem.text.is_empty(), "there is a problem to say")
	assert_ne(shown._problem.text, UiText.QUEUE_ONLY)
	assert_true(spy.calls.is_empty(), "nothing is lit")
