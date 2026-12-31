# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## When no way back can exist, the builder says which end is walled in and
## what to do, on a real park (TrackCloser.walled).

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")

var park: Park
var rig: Variant
var host: ToolHost


func before_each() -> void:
	park = Fx.park()
	rig = Rig.new(park)
	host = rig.host


func after_each() -> void:
	rig.free_all()


func test_an_end_facing_the_map_edge_says_there_is_no_room_at_this_end() -> void:
	var id: int = Fx.start(park, 20, 5, 0, 0)
	assert_true(id > 0, "a station whose open end faces the map's edge")
	host.edit_track(id)
	assert_not_null(host.track)
	# Built without the tool: no Undo takes it back, and a built station
	# cannot be moved (QA eighth round, finding 3).
	assert_eq(host.track._no_way_back(), "The park ends ahead. Demolish it and build it somewhere else.", "the station alone: nothing to take off")


## A station built on a warned spot all the same says what can be done once
## it stands: Undo when one Undo takes it back, else Demolish. The ghost at
## (20, 5) facing north warns that the park ends in front of it.
func test_a_built_station_says_undo_when_one_undo_takes_it_back() -> void:
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	_put_station(track, Vector2i(20, 5), 0)
	assert_eq(track.station_warning(), "The park ends in front of the station. Move the station.")
	track.build()
	assert_false(track.placing_station, "built all the same")
	var id: int = track.ride_id
	assert_true(host.undo_takes_ride(id))
	assert_eq(track._no_way_back(), "The park ends ahead. Undo, then place it somewhere else.")
	# A step about another ride on top: Undo no longer takes this one back.
	assert_true(host.run(TrackArea.track_start("looping_coaster", 40, 40, 0, 0, 6), "Another station", 0).ok)
	assert_false(host.undo_takes_ride(id))
	assert_eq(track._no_way_back(), "The park ends ahead. Demolish it and build it somewhere else.")


## With a piece built after the station, one Undo takes off only that piece,
## so the words say Demolish; once it is undone, Undo again (review R30-L1).
## The station's back is on the park's south edge: its first tile is (30, 63),
## heading north.
func test_a_station_with_a_piece_after_it_says_demolish_not_undo() -> void:
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	_put_station(track, Vector2i(30, 63), 0)
	assert_eq(track.station_warning(), "The park ends behind the station. Move the station.")
	track.build()
	var id: int = track.ride_id
	assert_eq(track._no_way_back(), "The park ends behind. Undo, then place it somewhere else.")
	var piece: Dictionary = TrackBuilder.next_piece(park, id, true, TrackBuilder.target(0, 0, 0))
	assert_false(piece.is_empty())
	assert_true(host.run(piece, "Straight", id).ok)
	assert_false(host.undo_takes_ride(id), "one Undo takes the straight")
	assert_eq(track._no_way_back(), "The park ends behind. Demolish it and build it somewhere else.")
	host.undo()
	assert_eq(park.rides.ride(id).track.front_count, 0, "the straight is off")
	assert_eq(track._no_way_back(), "The park ends behind. Undo, then place it somewhere else.")


## A station built on a warned spot says its own line in the strip's warning
## at once, with no piece laid yet, also when the next piece does not fit
## (QA ninth round, finding 6). Line 1 still tells about the next piece. At
## (20, 5) facing north the park ends in front of it, so no piece fits
## ahead. At (40, 30) with a tree just behind it the piece ahead fits and
## Build stays on, and the warning still says what stands behind. Once a
## piece is laid the track's own end decides what the strip says.
func test_a_built_warned_station_says_its_line_before_any_piece() -> void:
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	_put_station(track, Vector2i(20, 5), 0)
	track.build()
	assert_false(track.placing_station, "built all the same")
	var r: Dictionary = track.readout()
	assert_eq(str(r["warning"]), "The park ends ahead. Undo, then place it somewhere else.")
	assert_false(str(r["line1"]).is_empty(), "line 1 tells about the piece")
	assert_false(bool(r["ok"]), "no piece fits ahead")
	assert_eq(track.readout(), r, "the same again: worked out once for this state")
	park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	host.start_track("looping_coaster")
	track = host.track
	_put_station(track, Vector2i(40, 30), 0)
	track.build()
	var id: int = track.ride_id
	r = track.readout()
	assert_eq(str(r["warning"]), "Scenery stands behind the station. Clear it with Demolish.")
	assert_true(str(r["line1"]).ends_with("OK."), "line 1 tells about the piece: %s" % str(r["line1"]))
	assert_true(bool(r["ok"]), "the piece ahead fits: Build stays on")
	var piece: Dictionary = TrackBuilder.next_piece(park, id, true, TrackBuilder.target(0, 0, 0))
	assert_true(host.run(piece, "Straight", id).ok)
	track.refresh()
	r = track.readout()
	assert_true(str(r["line1"]).ends_with("OK."), "a piece laid: the piece's own line: %s" % str(r["line1"]))
	assert_ne(str(r["warning"]), "Scenery stands behind the station. Clear it with Demolish.", "not the bare station's warning")


## Where a tool clears what stands in the way, a built station names it
## first, before Undo: the hill with Land, water with Land, a path or ride
## with Demolish. The ghost still says to move it.
func test_a_built_station_names_the_tool_that_clears_the_way_first() -> void:
	var U: TrackTool.Placed = TrackTool.Placed.UNDO
	assert_eq(TrackTool.walled_words("front", "hill", true, U), "The hill is right in front of the station. Lower it with Land.")
	assert_eq(TrackTool.walled_words("front", "water", true, U), "Water is right in front of the station. Drain it with Land.")
	assert_eq(TrackTool.walled_words("front", "built", true, U), "A path or ride is in front of the station. Clear it with Demolish.")
	assert_eq(TrackTool.walled_words("station", "water", true, U), "Water behind the station blocks the way in. Drain it with Land.")
	assert_eq(TrackTool.walled_words("station", "built", false, TrackTool.Placed.DEMOLISH), "A path or ride stands behind the station. Clear it with Demolish.")
	assert_eq(TrackTool.walled_words("station", "fence", false, U), "No land to buy behind. Undo, then place it somewhere else.")
	assert_eq(TrackTool.walled_words("station", "edge", true, TrackTool.Placed.DEMOLISH), "The park ends behind. Demolish it and build it somewhere else.")
	assert_eq(TrackTool.walled_words("station", "", true, U), "No room behind it. Undo, then place it somewhere else.")
	assert_eq(TrackTool.walled_words("front", "fence", true, TrackTool.Placed.DEMOLISH), "No land for sale ahead. Demolish it and build it somewhere else.")
	assert_eq(TrackTool.walled_words("front", "", true, U), "No room ahead. Undo, then place it somewhere else.")
	assert_eq(TrackTool.walled_words("front", "hill", true), "The hill is right in front of the station. Move the station.", "the ghost moves")
	for code: String in ["front", "station"]:
		for by: String in Array(TrackCloser.STOPS) + [""]:
			for bare: bool in [false, true]:
				for placed: TrackTool.Placed in [TrackTool.Placed.UNDO, TrackTool.Placed.DEMOLISH]:
					assert_false(TrackTool.walled_words(code, by, bare, placed).contains("Move the station"), "%s %s %s" % [code, by, bare])


## Finish it for me shows quiet, not orange, while it is known that it cannot
## work, and turns orange again once what stood in the way is gone. A tap
## still says why. Three straights (TrackQueries.FINISH_MIN) out of the
## station at (40, 30) facing north, a tree just behind it at (40, 31).
func test_finish_it_for_me_is_quiet_while_it_cannot_work() -> void:
	var id: int = Fx.start(park, 40, 30, 0, 0)
	for i: int in TrackQueries.FINISH_MIN:
		assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	var tree: int = park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	assert_true(tree > 0)
	host.edit_track(id)
	var track: TrackTool = host.track
	assert_eq(track.context_action(), "close")
	assert_true(track.context_quiet(), "walled in behind by the tree")
	assert_eq(track._no_way_back(), "Scenery stands behind the station. Clear it with Demolish.")
	park.world.remove_scenery(tree)
	assert_false(track.context_quiet(), "the tree is gone")
	var free: int = Fx.start(park, 20, 40, 0, 1)
	for i: int in TrackQueries.FINISH_MIN:
		assert_eq(Fx.build(park, free, 0, 0, 0), "straight")
	host.edit_track(free)
	assert_eq(host.track.context_action(), "close")
	assert_false(host.track.context_quiet(), "room at both ends")


func test_a_tree_behind_the_station_says_there_is_no_room_behind_it() -> void:
	var id: int = Fx.start(park, 40, 30, 0, 0)
	assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	host.edit_track(id)
	assert_eq(host.track._no_way_back(), "Scenery stands behind the station. Clear it with Demolish.")


## The ground behind the station 3 m above it: the words name the hill and
## the tool that lowers it.
func test_a_hill_behind_the_station_names_the_land_tool() -> void:
	park.world.set_corner(29, 30, 3)
	park.world.set_corner(29, 31, 3)
	var id: int = Fx.start(park, 30, 30, 0, 1)
	assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	host.edit_track(id)
	assert_eq(host.track._no_way_back(), "The ground behind the station is too high. Lower it with Land.")


## The open end at the land's edge, with pieces built: buy land, or take one
## off; and when that land is not for sale, take pieces off.
func test_the_lands_edge_at_the_open_end_says_buy_or_take_a_piece_off() -> void:
	# Not owned north of y = 18. The station runs north from (30, 30) to
	# (30, 25), seven straights to (30, 18): the next tile is not the park's.
	park.world.set_owned_rect(Rect2i(0, 0, 64, 18), false)
	park.world.set_sale_rect(Rect2i(0, 0, 64, 18), 5000)
	var id: int = Fx.start(park, 30, 30, 0, 0)
	for i: int in 7:
		assert_eq(Fx.build(park, id, 0, 0, 0), "straight", "straight %d" % i)
	host.edit_track(id)
	assert_eq(TrackCloser.walled(park, park.rides.ride(id)), "front")
	assert_eq(host.track._no_way_back(), "Your land ends here. Buy more with Land, or take a piece off.")
	# Land that is not for sale: buying is no way out, so the words do not say it.
	park.world.set_sale_rect(Rect2i(0, 0, 64, 18), 0)
	assert_eq(host.track._no_way_back(), "The land ahead is not for sale. Take a piece or two off and turn.")
	# A finish takes pieces off by itself, so its button stays orange.
	assert_eq(host.track.context_action(), "close")
	assert_false(host.track.context_quiet(), "the open end walled in: a finish may take pieces off")


## A cut off end that no wall at either end explains: the closer says "land"
## and so do the words. Buying land is said only while some is for sale.
func test_an_end_the_land_cuts_off_says_so() -> void:
	var id: int = Fx.start(park, 30, 30, 0, 0)
	host.edit_track(id)
	host.track._search_why = "land"
	assert_eq(host.track._no_way_back(), "Your land cuts this end off. Take a piece or two off and turn.", "nothing for sale")
	park.world.set_owned_rect(Rect2i(0, 0, 64, 4), false)
	park.world.set_sale_rect(Rect2i(0, 0, 64, 4), 5000)
	assert_eq(host.track._no_way_back(), "Your land cuts this end off. Buy more with Land, or turn.")


## When the ride's own track is what stands in the way, at either end,
## taking pieces off makes room: the words say so and never to move the
## station (review R26-L5).
func test_own_track_in_the_way_says_take_pieces_off() -> void:
	for code: String in ["station", "front"]:
		var words: String = TrackTool.walled_words(code, "track", false)
		assert_true(words.contains("Take pieces off") or words.contains("Take a piece or two off"), words)
		assert_false(words.contains("Move"), words)


## Every line the builder can say when no way back is found fits the strip on
## one line at 100 % text on the Fold5, inside and out, so the second sentence
## (what to do) is never dropped. The strip's first line is bold 14 sp and
## keeps 70 dp for its icon and margins (UiTrackPanel._strip_fit). At 2.625
## px per dp the font is 37 px and 70 dp is 183.75 px. Inside (2176 by 1812
## px, Tall) the strip is 480 dp, 1260 px. Outside (2316 by 904 px, Compact)
## it runs from 144 dp to 4 dp short of Pause, 212 dp from the right:
## 2316 - 360 dp = 1371 px. So the room is 1260 - 183.75 = 1076.25 px. The
## message card wraps, so it takes any of them.
func test_every_no_way_back_line_fits_the_strip() -> void:
	var lines: PackedStringArray = PackedStringArray()
	for code: String in ["front", "station"]:
		for by: String in Array(TrackCloser.STOPS) + [""]:
			for bare: bool in [false, true]:
				for placed: TrackTool.Placed in [TrackTool.Placed.GHOST, TrackTool.Placed.UNDO, TrackTool.Placed.DEMOLISH]:
					lines.append(TrackTool.walled_words(code, by, bare, placed))
	lines.append_array([TrackTool.LOW_WORDS, TrackTool.DEAD_END_WORDS, TrackTool.LAND_WORDS, TrackTool.FENCE_WORDS, TrackTool.FAR_WORDS, TrackTool.FAR_TURN_WORDS, TrackTool.FAR_HIGH_WORDS,
		"The train stops before the end. Tap Make this climb a lift.", "The train stops before the end. Tap Carry the lift over the top.",
		"The train stops on piece 999. Make the hill before it higher.", "The train stops before the end. Make the hill before it higher.",
		"The track points straight down. Level it out first.", "Come down below 64 m first.",
		"No gentle finish here. Try Simple, or take a piece or two off.", "No wild finish here. Try Simple, or take a piece or two off.",
		"No way back yet. Turn toward the station first.", "No way back from here. Take a piece or two off, then try again."])
	var k: float = 2.625
	var room: float = minf(480.0 * k, 2316.0 - 360.0 * k) - 70.0 * k
	assert_near(room, 1076.25, 0.01)
	var font: Font = UiFont.bold()
	for line: String in lines:
		assert_true(line.count(". ") <= 1, "two sentences at most: " + line)
		var w: float = font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14.0 * k)).x
		assert_true(w <= room, "%.0f px, more than the %.0f the Fold5 strip has: %s" % [w, room, line])


## The station ghost with its first tile at first, heading dir, length 6.
static func _put_station(track: TrackTool, first: Vector2i, dir: int) -> void:
	track._station_dir = dir
	track._station_length = 6
	track._station_center = first + World.DIRS[dir] * 2
	track.refresh()


## A tree just behind the station ghost: the station fits, so Build station
## stays on, but no way back can come in. The strip warns in line 1 and keeps
## the price in line 2. Moved clear of the tree, the warning goes.
func test_the_station_ghost_warns_when_no_way_back_can_come_in() -> void:
	park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	assert_true(track.placing_station)
	_put_station(track, Vector2i(40, 30), 0)
	var r: Dictionary = track.readout()
	assert_true(bool(r["ok"]), "the station fits: %s" % str(r["line1"]))
	assert_eq(str(r["warning"]), "Scenery stands behind the station. Clear it with Demolish.")
	assert_true(str(r["line2"]).begins_with("Station $") and str(r["line2"]).contains("Cash $"), str(r["line2"]))
	assert_true(bool(track.info()["can_confirm"]), "Build station stays on")
	assert_eq(track.build_label(), "Build station")
	_put_station(track, Vector2i(30, 30), 0)
	r = track.readout()
	assert_eq(str(r["warning"]), "", "clear behind: no warning")
	assert_true(str(r["line1"]).begins_with("Station, 6 tiles."), str(r["line1"]))
	# Facing the map's edge: the front end is walled in.
	_put_station(track, Vector2i(20, 5), 0)
	assert_eq(track.station_warning(), "The park ends in front of the station. Move the station.")
	# A station that does not fit says why in red, never the amber line.
	_put_station(track, Vector2i(40, 2), 0)
	assert_false(bool(track.readout()["ok"]), "the station runs off the map")
	assert_eq(str(track.readout()["warning"]), "")


## The warning is worked out again only when the ghost moves, turns or
## changes length, or the ground changes: a second refresh at the same spot
## keeps what the first found.
func test_the_station_ghost_works_the_warning_out_only_when_it_moves() -> void:
	park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	_put_station(track, Vector2i(40, 30), 0)
	assert_false(track.station_warning().is_empty())
	track._walled_text = "kept"
	track.refresh()
	track.refresh()
	assert_eq(track.station_warning(), "kept", "same spot, same heading: not worked out again")
	_put_station(track, Vector2i(40, 30), 1)
	assert_eq(track.station_warning(), "", "turned: worked out again, and the tree is beside it now")
	_put_station(track, Vector2i(40, 30), 0)
	assert_eq(track.station_warning(), "Scenery stands behind the station. Clear it with Demolish.")
	track._walled_text = "kept"
	park.world.add_scenery("tree_maple", Vector2i(50, 50), 1, 0, 0, 8, 0, 0, 0, true)
	track.refresh()
	assert_eq(track.station_warning(), "Scenery stands behind the station. Clear it with Demolish.", "the ground changed: worked out again")


## A dragging finger moves the ghost several times a second, and the check
## can take some milliseconds: during a drag the line waits until the ghost
## rests a moment or the finger lets go (review R26-L5).
func test_a_dragged_station_ghost_says_its_line_once_it_rests() -> void:
	park.world.add_scenery("tree_maple", Vector2i(40, 31), 1, 0, 0, 8, 0, 0, 0, true)
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	var walled: String = "Scenery stands behind the station. Clear it with Demolish."
	track._dragging = true
	_put_station(track, Vector2i(40, 30), 0)
	track._walled_moved_ms = Time.get_ticks_msec() + 100000
	assert_eq(track.station_warning(), "", "still moving: not worked out yet")
	track.drag_end(Vector2.ZERO)
	assert_false(track._dragging)
	assert_eq(track.station_warning(), walled, "let go: worked out")
	track._dragging = true
	_put_station(track, Vector2i(30, 30), 0)
	assert_eq(track.station_warning(), "", "the old line goes as soon as it moves")
	_put_station(track, Vector2i(40, 30), 0)
	track._walled_moved_ms = Time.get_ticks_msec() + 100000
	assert_eq(track.station_warning(), "", "back on the walled spot, still moving")
	track._walled_moved_ms = Time.get_ticks_msec() - TrackTool.WALLED_REST_MS
	assert_eq(track.station_warning(), walled, "rested a moment: worked out")
	assert_true(track._dragging, "while the finger is still down")


## In the tutorial park the card asks for one marked spot, and that spot
## always closes: the ghost never warns there, even with a tree behind it.
func test_the_station_ghost_does_not_warn_in_the_tutorial() -> void:
	var lib: DefLibrary = Fx.library()
	var tp: Park = Park.new(lib, 7)
	tp.scenario.start(tp, lib.scenario(Tutorial.SCENARIO_ID))
	var trig: Variant = Rig.new(tp)
	trig.host.start_track("junior_coaster")
	var track: TrackTool = trig.host.track
	var first: Vector2i = Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.end.y - 1)
	_put_station(track, first, Tutorial.STATION_DIR)
	assert_true(bool(track.readout()["ok"]), str(track.readout()["line1"]))
	assert_eq(TrackCloser.station_walled(tp, track._ghost_cmd), {}, "the marked spot closes")
	var behind: Vector2i = first - World.DIRS[Tutorial.STATION_DIR]
	var ground: int = tp.world.tile_low(behind)
	assert_true(tp.world.add_scenery("tree_maple", behind, 1, 0, ground, ground + 8, 0, 0, 0, true) > 0, "a tree behind the marked spot")
	track.refresh()
	assert_eq(str(TrackCloser.station_walled(tp, track._ghost_cmd).get("end", "")), "station", "walled in now")
	assert_eq(track.station_warning(), "", "but the tutorial does not say so")
	trig.free_all()


func test_room_at_both_ends_keeps_the_old_words() -> void:
	var id: int = Fx.start(park, 40, 30, 0, 0)
	assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	host.edit_track(id)
	assert_true(host.track._no_way_back().begins_with("No way back"))


func test_the_rough_spots_are_walked_one_by_one_in_words() -> void:
	var id: int = Fx.start(park, 40, 30, 0, 0)
	for i: int in 4:
		assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	host.edit_track(id)
	var track: TrackTool = host.track
	assert_true(track.rough_spots().is_empty(), "no test yet")
	assert_true(track.next_rough().is_empty())
	# As a finished test would leave them, worst first.
	track._sore = [
		{"segment": 2, "kind": "lateral", "value": 3.4, "limit": 2.8, "cure": "bank", "by": "player"},
		{"segment": 4, "kind": "slow", "value": 0.5, "limit": 1.0, "cure": "lift", "by": "close"},
	]
	track._sore_key = track._track_key()
	assert_eq(int(track.next_rough()["segment"]), 2)
	assert_eq(track.selected_segment, 2, "the piece is selected")
	assert_true(rig.notices[rig.notices.size() - 1].begins_with("1 of 2. Too sharp here: 3.4 g sideways, guests take 2.8. Lean this turn more."), rig.notices[rig.notices.size() - 1])
	assert_eq(int(track.next_rough()["segment"]), 4)
	assert_eq(int(track.next_rough()["segment"]), 2, "round to the first")
	assert_eq(int(track.next_rough(-1)["segment"]), 4, "and back")
	assert_eq(TrackTool.rough_words({"kind": "slow", "cure": ""}), "The train nearly stops here. Build a steeper drop before it.")
	# A changed track forgets them.
	assert_eq(Fx.build(park, id, 0, 0, 0), "straight")
	assert_true(track.rough_spots().is_empty())


func test_the_first_station_spot_has_room_in_front_of_it() -> void:
	# A row of trees across the middle: the spot must not face into it.
	for x: int in range(20, 44):
		park.world.add_scenery("tree_maple", Vector2i(x, 28), 1, 0, 0, 8, 0, 0, 0, true)
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	assert_true(track.placing_station)
	assert_true(track._room_ahead(), "the first spot has room ahead: %s dir %d" % [track._station_center, track.station_dir()])
	assert_true(track._station_fits())


## The spot the tool offers by itself passes over one the ghost would warn
## about for the next that fits and does not. The view's middle is (30, 30)
## and the screen's long axis runs north (dir 0). The station there runs from
## (30, 32) to (30, 27), with a tree just behind it at (30, 33): walled in
## behind. Turned a quarter it runs from (28, 30) to (33, 30), the tree to
## its side: free.
func test_the_first_station_spot_passes_over_one_the_ghost_warns_about() -> void:
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	var c: Vector2i = Vector2i(30, 30)
	assert_true(park.world.add_scenery("tree_maple", Vector2i(30, 33), 1, 0, 0, 8, 0, 0, 0, true) > 0)
	track._spot_tries = 0
	track._station_dir = 0
	assert_eq(track._station_spot_near(c), c)
	assert_eq(track.station_dir(), 0, "the old pick faces north, the tree behind it")
	assert_eq(TrackCloser.station_walled(park, track._station_command()), {"end": "station", "by": "scenery"})
	assert_eq(track._spot_judged, 0, "the old pick asks nothing")
	track._spot_tries = TrackTool.SPOT_TRIES
	track._station_dir = 0
	assert_eq(track._station_spot_near(c), c)
	assert_eq(track.station_dir(), 1, "turned a quarter, clear of the tree")
	assert_eq(track._spot_judged, 2, "it asked about two spots")
	assert_eq(TrackCloser.station_walled(park, track._station_command()), {})
	track.refresh()
	assert_true(bool(track.readout()["ok"]), str(track.readout()["line1"]))
	assert_eq(track.station_warning(), "")
	assert_eq(track._walled_key, track._walled_key_of(track._ghost_cmd), "the ghost kept the line the search worked out")
	assert_true(track._walled_wait.is_empty())


## When no spot near is free of the warning within SPOT_TRIES, the first spot
## that fits stays, with its line. A tree behind each way the station can
## stand at (30, 30), and one try more allowed: both asked, the first kept.
func test_the_first_station_spot_keeps_the_first_when_none_near_is_free() -> void:
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	var c: Vector2i = Vector2i(30, 30)
	assert_true(park.world.add_scenery("tree_maple", Vector2i(30, 33), 1, 0, 0, 8, 0, 0, 0, true) > 0)
	assert_true(park.world.add_scenery("tree_maple", Vector2i(27, 30), 1, 0, 0, 8, 0, 0, 0, true) > 0)
	track._spot_tries = 1
	track._station_dir = 0
	assert_eq(track._station_spot_near(c), c)
	assert_eq(track.station_dir(), 0, "the first spot")
	assert_eq(track._spot_judged, 2)
	track.refresh()
	assert_eq(track.station_warning(), "Scenery stands behind the station. Clear it with Demolish.")
	assert_eq(track._walled_key, track._walled_key_of(track._ghost_cmd), "its own line, not the second spot's")
	# It looks no further than SPOT_LOOKS places and headings past the first.
	track._spot_tries = TrackTool.SPOT_TRIES
	track._spot_looks = 0
	track._station_dir = 0
	assert_eq(track._station_spot_near(c), c)
	assert_eq(track.station_dir(), 0)
	assert_eq(track._spot_judged, 1, "no look past the first")


## The tutorial park keeps its first spot as it was: its card asks for its
## own spot, and the ghost never warns there.
func test_the_tutorial_first_station_spot_is_as_it_was() -> void:
	var lib: DefLibrary = Fx.library()
	var tp: Park = Park.new(lib, 7)
	tp.scenario.start(tp, lib.scenario(Tutorial.SCENARIO_ID))
	var trig: Variant = Rig.new(tp)
	trig.host.start_track("junior_coaster")
	var track: TrackTool = trig.host.track
	var c: Vector2i = Vector2i(Tutorial.STATION_SPOT.position.x, Tutorial.STATION_SPOT.end.y - 3)
	track._spot_tries = 0
	track._station_dir = Tutorial.STATION_DIR
	var old: Vector2i = track._station_spot_near(c)
	var old_dir: int = track.station_dir()
	assert_true(track._station_fits())
	var behind: Vector2i = track._station_first() - World.DIRS[old_dir]
	var ground: int = tp.world.tile_low(behind)
	assert_true(tp.world.add_scenery("tree_maple", behind, 1, 0, ground, ground + 8, 0, 0, 0, true) > 0, "a tree behind the old pick")
	assert_eq(str(TrackCloser.station_walled(tp, track._station_command()).get("end", "")), "station", "walled in now")
	track._spot_tries = TrackTool.SPOT_TRIES
	track._station_dir = Tutorial.STATION_DIR
	assert_eq(track._station_spot_near(c), old)
	assert_eq(track.station_dir(), old_dir)
	assert_eq(track._spot_judged, 0, "nothing asked in the tutorial")
	trig.free_all()


## The search's rings come in the order the search always looked: row by
## row from the top, left to right, only the tiles r out.
func test_the_spot_rings_keep_the_old_order() -> void:
	var c: Vector2i = Vector2i(9, 7)
	for r: int in 4:
		var old: Array[Vector2i] = []
		for y: int in range(c.y - r, c.y + r + 1):
			for x: int in range(c.x - r, c.x + r + 1):
				if maxi(absi(x - c.x), absi(y - c.y)) == r:
					old.append(Vector2i(x, y))
		assert_eq(TrackTool._ring(c, r), old, "ring %d" % r)


## The first spot search reads notes it makes once (_spot_note) in place of
## asking the world again for each spot, and the notes copy World.blocker's
## rules for one tile (review R30-L2). Near a slope, a pond, a raised pond
## whose water stands under its ground, a tree, a path, land not the park's
## and the map's edge, with building under the ground off and on: each
## tile's note is what the plain checks ask of it (on the map, the park's,
## dry, and blocker finds nothing from its low corner up STATION_CLEARANCE,
## and whether it is level), and every other spot of the search says what
## the plain checks say, at every heading.
func test_the_first_spot_notes_say_what_the_plain_checks_say() -> void:
	var w: World = park.world
	for x: int in range(16, 19):
		for y: int in range(4, 9):
			w.set_corner(x, y, 2)
	w.set_corner(20, 12, 1)
	w.set_water(Vector2i(6, 18), 2)
	w.set_water(Vector2i(7, 18), 2)
	# A pond 2 m deep over a block raised to 3 m: on the block's top the
	# water stands under the ground, on its slopes over it.
	for x: int in range(24, 29):
		for y: int in range(4, 9):
			w.set_corner(x, y, 3)
	for x: int in range(23, 29):
		for y: int in range(3, 9):
			w.set_water(Vector2i(x, y), 2)
	assert_false(w.is_water(Vector2i(25, 5)), "the water under the block's top")
	assert_true(w.water_level(Vector2i(25, 5)) > 0)
	assert_true(w.is_water(Vector2i(23, 5)), "the water over its slope")
	assert_true(w.add_scenery("tree_maple", Vector2i(14, 15), 1, 0, 0, 8, 0, 0, 0, true) > 0)
	for x: int in range(2, 9):
		assert_not_null(w.add_path(Vector2i(x, 10), 0, -1, PathNode.KIND_PATH, "paved"))
	w.set_owned_rect(Rect2i(20, 20, 10, 6), false)
	host.start_track("looping_coaster")
	var track: TrackTool = host.track
	var center: Vector2i = Vector2i(12, 12)
	for under: bool in [false, true]:
		w.underground = under
		track._spot_note(center)
		var wrong: PackedStringArray = PackedStringArray()
		var differ: int = 0
		for i: int in track._spot_states.size():
			@warning_ignore("integer_division")
			var t: Vector2i = track._spot_origin + Vector2i(i % track._spot_side, i / track._spot_side)
			var want: int = -1
			if w.in_map(t) and w.is_owned(t) and not w.is_water(t):
				var low: int = w.tile_low(t)
				if w.blocker(t, low, low + TrackTool.STATION_CLEARANCE).is_empty():
					want = low * 2 + (1 if low == w.tile_top(t) else 0)
			if track._spot_states[i] != want:
				differ += 1
				if wrong.size() < 5:
					wrong.append("%s noted %d, plain %d" % [t, track._spot_states[i], want])
		assert_eq(differ, 0, "tiles, under the ground %s: %s" % [under, ", ".join(wrong)])
		var levels: int = 0
		var rooms: int = 0
		for y: int in range(center.y - TrackTool.STATION_SEARCH, center.y + TrackTool.STATION_SEARCH + 1, 2):
			for x: int in range(center.x - TrackTool.STATION_SEARCH, center.x + TrackTool.STATION_SEARCH + 1, 2):
				if not w.in_map(Vector2i(x, y)):
					continue
				for dir: int in 4:
					track._station_center = Vector2i(x, y)
					track._station_dir = dir
					var level: bool = track._station_level()
					assert_eq(track._spot_level(), level, "level at %s heading %d, under the ground %s" % [Vector2i(x, y), dir, under])
					if not level:
						continue
					levels += 1
					var room: bool = track._room_ahead()
					if room:
						rooms += 1
					assert_eq(track._spot_room(), room, "room at %s heading %d, under the ground %s" % [Vector2i(x, y), dir, under])
		# Both answers came up often enough to count.
		assert_true(levels > 200 and rooms > 50 and rooms < levels, "%d level, %d with room, under the ground %s" % [levels, rooms, under])
	w.underground = false
