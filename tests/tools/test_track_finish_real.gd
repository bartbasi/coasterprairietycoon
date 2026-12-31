# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Finish it for me with the real finisher on tight land, through the tool:
## "Another one" goes through every Gentle finish there is, and the list ends
## with the gentle finish still on screen and "no other one", never with Simple's
## finish put in its place.

const Rig: GDScript = preload("res://tests/tools/fakes/rig.gd")
const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


func _run(p: Park, r: Ride, style: int) -> TrackFinisher:
	var f: TrackFinisher = TrackFinisher.new(p, r.id, style, 0)
	var guard: int = 0
	while not f.step(1000000) and guard < 10000000:
		guard += 1
	return f


func _own(p: Park, tiles: Array[Vector2i], cmd: Dictionary) -> void:
	for seg: TrackSegment in TrackBuilder.preview_finish(p, cmd):
		for box: Array in seg.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(tile):
				tiles.append(tile)


func test_another_one_ends_with_no_other_one_on_tight_land_and_keeps_the_gentle_finish() -> void:
	var p: Park = Fx.park()
	p.finance.add(p, "L01", 100000000)
	var r: Ride = Fx.layout(p, 20, 30, 0, Fx.times("straight", 4), false)
	# Land that holds only the track, Simple's way and the first Gentle finish.
	var simple: TrackFinisher = _run(p, r, TrackFinisher.Style.SIMPLE)
	var gentle: TrackFinisher = _run(p, r, TrackFinisher.Style.GENTLE)
	var tiles: Array[Vector2i] = []
	for seg: TrackSegment in r.track.segments:
		for box: Array in seg.boxes:
			var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
			if not tiles.has(tile):
				tiles.append(tile)
	_own(p, tiles, simple.command())
	_own(p, tiles, gentle.command())
	p.world.set_owned_rect(Rect2i(0, 0, 64, 64), false)
	for tile: Vector2i in tiles:
		p.world.set_owned_rect(Rect2i(tile, Vector2i.ONE), true)
	var rig: Variant = Rig.new(p)
	var host: ToolHost = rig.host
	host.now_override = 100000
	host.edit_track(r.id)
	var track: TrackTool = host.track
	var look: Callable = func() -> void:
		var guard: int = 0
		while track.is_searching() and guard < 20000:
			track.frame(0)
			guard += 1
	track.close_circuit()
	look.call()
	track.choose_finish(TrackFinisher.Style.GENTLE)
	look.call()
	assert_true(bool(track.finish_state()["found"]), "a first Gentle finish")
	assert_false(bool(track.finish_state()["plain"]), "and it is a Gentle one")
	var pieces: int = int(track.finish_state()["pieces"])
	var rounds: int = 0
	while rounds < 14 and not bool(track.finish_state()["no_more"]) and not bool(track.finish_state()["plain"]):
		pieces = int(track.finish_state()["pieces"])
		track.another_finish()
		look.call()
		rounds += 1
	var state: Dictionary = track.finish_state()
	assert_true(rounds < 14, "the list ends")
	assert_false(bool(state["plain"]), "the end of the list is never Simple's finish put in its place")
	assert_true(bool(state["no_more"]), "the end of the list says there is no other one")
	assert_true(bool(state["found"]), "and the finish on screen stays")
	assert_eq(int(state["style"]), TrackFinisher.Style.GENTLE)
	assert_eq(int(state["shown_style"]), TrackFinisher.Style.GENTLE, "the Gentle chip stays marked")
	assert_true(bool(track.readout()["ok"]), "with its price and a working Build")
	assert_true(str(track.readout()["line2"]).begins_with("No other one found."), str(track.readout()["line2"]))
	assert_false(str(track.readout()["line2"]).contains("found here"), "no words about Simple's finish")
	assert_eq(int(state["pieces"]), pieces, "the same finish as before the last tap")
	rig.free_all()


## With and without Simple's finish handed over, a Gentle and a Wild search end
## with the same finish on screen.
func test_the_finish_on_screen_is_the_same_with_and_without_the_base() -> void:
	for style: int in [TrackFinisher.Style.GENTLE, TrackFinisher.Style.WILD]:
		var p: Park = Fx.park()
		p.finance.add(p, "L01", 100000000)
		var r: Ride = Fx.layout(p, 20, 30, 0, Fx.times("straight", 4), false)
		var alone: TrackFinisher = _run(p, r, style)
		var rig: Variant = Rig.new(p)
		var host: ToolHost = rig.host
		host.now_override = 100000
		host.edit_track(r.id)
		var track: TrackTool = host.track
		var look: Callable = func() -> void:
			var guard: int = 0
			while track.is_searching() and guard < 20000:
				track.frame(0)
				guard += 1
		track.close_circuit()
		look.call()
		assert_false(track._base.is_empty(), "Simple's search left its finish")
		track.choose_finish(style)
		look.call()
		assert_true(bool(track.finish_state()["found"]))
		assert_eq(int(track.finish_state()["take_off"]), alone.take_off, "style %d: the same pieces off" % style)
		assert_eq(int(track.finish_state()["pieces"]), alone.route.size(), "style %d: the same pieces" % style)
		assert_eq(track._route_cmd, alone.command(), "style %d: the same finish on screen with and without the base" % style)
		rig.free_all()
