# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The picture behind the front door (src/ui/ui_front_art.gd): the big rides
## keep out from behind the buttons in every form, the wheel's cabins and the
## coaster's legs stand on the lawn, the day passes, and it stands still with
## reduce motion on or when hidden.

## [device pixels, density]: the Fold's cover screen, the open Fold, a phone
## and a window.
const FORMS: Array[Array] = [
	[Vector2(2316, 904), 2.625],
	[Vector2(2176, 1812), 2.4],
	[Vector2(2340, 1080), 3.0],
	[Vector2(1280, 800), 1.0],
]

var art: UiFrontArt


func after_each() -> void:
	if art != null:
		art.free()
	UiScale.reduce_motion = false
	UiScale.k = 1.0
	UiScale.density_override = 0.0


## Where the buttons sit: on the right when the screen is short, in the
## middle when it is tall (as UiFrontDoor lays them out).
func _buttons(px: Vector2, density: float) -> Rect2:
	var w: float = 240.0 * density
	var h: float = 200.0 * density
	if px.y / density < 560.0:
		return Rect2(px.x * 0.75 - w * 0.5, px.y * 0.5 - h * 0.5, w, h)
	return Rect2(px.x * 0.5 - w * 0.5, px.y * 0.55 - h * 0.3, w, h)


func _make(px: Vector2, keep: Rect2) -> void:
	art = UiFrontArt.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(art)
	art.size = px
	art.keep_clear = [keep] as Array[Rect2]
	art.advance(0.1)


func test_the_big_rides_stay_clear_of_the_buttons() -> void:
	for form: Array in FORMS:
		var px: Vector2 = form[0]
		var keep: Rect2 = _buttons(px, float(form[1]))
		_make(px, keep)
		var wheel_l: float = art._wheel_c.x - art._wheel_r * 1.15
		var wheel_r: float = art._wheel_c.x + art._wheel_r * 1.15
		assert_true(wheel_r < keep.position.x or wheel_l > keep.end.x, "%s: the wheel %.0f to %.0f is clear of %s" % [str(px), wheel_l, wheel_r, str(keep)])
		assert_true(wheel_l >= -1.0, "%s: the whole wheel is on screen" % str(px))
		assert_true(art._track.size() > 20, "%s: a coaster is drawn" % str(px))
		for p: Vector2 in art._track:
			assert_false(p.x > keep.position.x and p.x < keep.end.x, "%s: track point %s is behind the buttons" % [str(px), str(p)])
			if p.x > keep.position.x and p.x < keep.end.x:
				break
		art.free()
		art = null


func test_cabins_and_legs_stand_on_the_lawn() -> void:
	for form: Array in FORMS:
		var px: Vector2 = form[0]
		_make(px, _buttons(px, float(form[1])))
		var lowest_cabin: float = art._wheel_c.y + art._wheel_r + art._wheel_r * 0.13 * 1.8
		assert_true(lowest_cabin < art._ground, "%s: the lowest cabin (%.0f) is above the ground (%.0f)" % [str(px), lowest_cabin, art._ground])
		var lowest_track: float = -INF
		for p: Vector2 in art._track:
			lowest_track = maxf(lowest_track, p.y)
		assert_true(lowest_track <= art._ground, "%s: the track stays above the lawn" % str(px))
		# The track starts at the station and ends in the tunnel, at the ground.
		assert_near(art._track[art._track.size() - 1].y, art._ground, art.size.y * 0.06)
		assert_near(art._track[0].y, art._ground, art.size.y * 0.06)
		art.free()
		art = null


func test_the_day_passes_and_the_train_moves() -> void:
	_make(Vector2(1280, 800), _buttons(Vector2(1280, 800), 1.0))
	var u: float = art.day_u
	var d: float = art._train_d
	art.advance(UiFrontArt.CYCLE_S * 0.5)
	assert_near(fposmod(art.day_u - u, 1.0), 0.5, 0.01)
	assert_ne(art._train_d, d)


func test_reduce_motion_and_hidden_stand_still() -> void:
	_make(Vector2(1280, 800), _buttons(Vector2(1280, 800), 1.0))
	var t: float = art.time_s
	UiScale.reduce_motion = true
	art._process(0.5)
	assert_eq(art.time_s, t, "still with reduce motion")
	UiScale.reduce_motion = false
	art.visible = false
	art._process(0.5)
	assert_eq(art.time_s, t, "still while hidden")
	art.visible = true
	art._process(0.05)
	# A headless run may have no visible window: then it keeps still too.
	assert_eq(art.time_s > t, art.is_visible_in_tree(), "moves only when it can be seen")


func test_opening_the_fold_lays_the_door_out_again() -> void:
	# The cover screen is 344 dp tall, the open Fold 755 dp.
	var door: UiFrontDoor = UiFrontDoor.new(true)
	assert_true(door.is_side_by_side(), "the cover screen puts the name beside the buttons")
	var play: UiButton = door.play_button
	door.fit_height(755.0)
	assert_false(door.is_side_by_side(), "the open Fold stacks the name over the buttons")
	assert_eq(door.play_button, play, "the same buttons")
	assert_true(door.play_button.get_parent() != null and door.title.get_parent() == door.play_button.get_parent(), "name and buttons share one column")
	door.fit_height(344.0)
	assert_true(door.is_side_by_side(), "closing it again goes back")
	assert_true(door.title.get_parent() != door.play_button.get_parent(), "name and buttons side by side")
	door.free()


func test_the_draw_stays_in_a_few_layers() -> void:
	_make(Vector2(1280, 800), _buttons(Vector2(1280, 800), 1.0))
	art.day_u = 0.8
	art._draw()
	assert_eq(art._rids.size(), UiFrontArt.ITEM_COUNT)
	assert_true(UiFrontArt.ITEM_COUNT < 60, "a few dozen canvas items at most")


func test_the_sun_never_stands_behind_the_name() -> void:
	# Where the name is on each screen, as parts of the screen: wide and high up on
	# the open Fold, on the left beside the buttons on the cover screen.
	var names: Array[Array] = [
		[FORMS[0], Rect2(0.02, 0.18, 0.47, 0.4)],
		[FORMS[1], Rect2(0.2, 0.11, 0.61, 0.26)],
		[FORMS[2], Rect2(0.03, 0.18, 0.47, 0.4)],
		[FORMS[3], Rect2(0.2, 0.11, 0.61, 0.26)],
	]
	for entry: Array in names:
		var form: Array = entry[0]
		var px: Vector2 = form[0]
		var part: Rect2 = entry[1]
		_make(px, _buttons(px, float(form[1])))
		var title: Rect2 = Rect2(part.position * px, part.size * px)
		art.calm = title
		art.advance(0.1)
		for step: int in 21:
			art._arc = float(step) / 20.0
			var sun: Vector2 = art._sun_pos()
			var near: Vector2 = sun.clamp(title.position, title.end)
			assert_true(sun.distance_to(near) >= 56.0 * art._s, "%s: the sun at %s is clear of the name %s" % [str(px), str(sun), str(title)])
			if sun.distance_to(near) < 56.0 * art._s:
				break
		art.free()
		art = null
