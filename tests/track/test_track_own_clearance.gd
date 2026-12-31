# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## A piece may not share a tile and a height band with the ride's own track
## (TrackArea.clearance, "own_track"). Each piece keeps the rectangle of tiles
## its boxes stand on (TrackSegment.box_rect), and the check skips a piece
## whose rectangle does not hold the tile: the same answer, sooner.

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## The first piece of t, in the order clearance looks (each box of seg in
## turn, then the pieces in order), with a box on the same tile whose height
## band meets the box's; -1 for none. No rectangle used.
func _first_overlap(t: TrackRide, seg: TrackSegment, skip: int) -> int:
	for box: Array in seg.boxes:
		var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
		var from: int = maxi(0, int(box[2]))
		var to: int = int(box[3])
		for i: int in t.segments.size():
			if i == skip:
				continue
			for other: Array in t.segments[i].boxes:
				if int(other[0]) == tile.x and int(other[1]) == tile.y and maxi(0, int(other[2])) < to and from < int(other[3]):
					return i
	return -1


## Every piece in the catalog, made in two headings: its rectangle holds the
## tile of each of its boxes, its corners are tiles of boxes, and a copy
## keeps it. No boxes, an empty rectangle.
func test_a_piece_rectangle_holds_its_boxes() -> void:
	var made: int = 0
	for id: String in TrackCatalog.ids():
		var p: TrackPiece = TrackCatalog.piece(id)
		for dir: int in [1, 2]:
			var seg: TrackSegment = TrackSegment.make(p, Vector2i(40, 40), dir, 8, false)
			made += 1
			var rect: Rect2i = seg.box_rect
			var lo: Vector2i = Vector2i(1 << 30, 1 << 30)
			var hi: Vector2i = Vector2i(-(1 << 30), -(1 << 30))
			for box: Array in seg.boxes:
				var tile: Vector2i = Vector2i(int(box[0]), int(box[1]))
				lo = Vector2i(mini(lo.x, tile.x), mini(lo.y, tile.y))
				hi = Vector2i(maxi(hi.x, tile.x), maxi(hi.y, tile.y))
				if not rect.has_point(tile):
					fail("%s heading %d: tile %s outside %s" % [id, dir, tile, rect])
			if not seg.boxes.is_empty() and rect != Rect2i(lo, hi - lo + Vector2i.ONE):
				fail("%s heading %d: %s, not the tiles' %s to %s" % [id, dir, rect, lo, hi])
			if seg.copy().box_rect != rect:
				fail("%s: the copy's rectangle differs" % id)
	assert_true(made > 100, "every piece: %d" % made)
	assert_eq(TrackSegment.new().box_rect, Rect2i(), "no boxes")
	assert_eq(TrackSegment.rect_of([]), Rect2i())


## On a closed coaster with hills and curves, each piece put again where it
## stands meets the track: clearance names the same first piece as a look at
## every box without the rectangles. With the piece itself skipped, the
## same again.
func test_own_track_is_found_as_without_the_rectangles() -> void:
	var p: Park = Fx.park(96)
	var ids: Array = Fx.hill(3) + ["curve_small_r", "straight", "curve_large_r", "slope_0_1", "slope_1_0", "curve_medium_r", "slope_0_m1", "slope_m1_0", "straight"]
	var r: Ride = Fx.layout(p, 30, 30, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete())
	var met: int = 0
	for k: int in t.segments.size():
		var again: TrackSegment = t.segments[k].copy()
		for skip: int in [-1, k]:
			var want: int = _first_overlap(t, again, skip)
			var got: Dictionary = TrackArea.clearance(p, r.id, t, again, skip)
			if want < 0:
				assert_true(got.is_empty() or str(got.get("error", "")) != "own_track", "piece %d skip %d: no own track, got %s" % [k, skip, got])
				continue
			met += 1
			assert_eq(str(got.get("error", "")), "own_track", "piece %d skip %d" % [k, skip])
			assert_eq(int(got.get("segment", -1)), want, "piece %d skip %d: the same first piece" % [k, skip])
	assert_true(met >= t.segments.size(), "each piece meets itself at least: %d" % met)


## Building into the track: two straights, then a full turn of small curves
## to the right on the level comes back across them, and the park refuses
## the piece that would run into them.
func test_a_piece_that_runs_into_the_track_is_refused() -> void:
	var p: Park = Fx.park(96)
	p.finance.add(p, "L01", 100000000)
	var id: int = Fx.start(p, 30, 30, 0, 1, 3, "looping_coaster")
	assert_true(id != 0, "the station")
	if id == 0:
		return
	var refused: CommandResult = null
	var built: int = 0
	for piece: String in ["straight", "straight", "curve_small_r", "curve_small_r", "curve_small_r", "curve_small_r", "straight", "straight"]:
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		if not res.ok:
			refused = res
			break
		built += 1
	assert_not_null(refused, "a full turn on the level runs into the track")
	if refused == null:
		return
	assert_true(built >= 4, "the first curves fit: %d pieces" % built)
	assert_eq(refused.error, "own_track", str(refused.data))
	assert_true(int(refused.data.get("segment", -1)) >= 0, "names the piece in the way")
