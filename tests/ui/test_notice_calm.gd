# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The message line never blinks (Bart: "the notices flicker"). A notice fades in
## and out once, the same words only keep it longer, news waits until the line
## on show was readable, and a answer to a tap replaces it at once. The frame by
## frame recorder for a whole park is tests/ui/flicker_record.gd.

const DT: float = 1.0 / 60.0

var hud: UiHud


func before_each() -> void:
	UiSettings.persist = false
	UiScale.reduce_motion = false
	hud = UiHud.new()
	hud.rebuild(UiScale.Form.COMPACT, false)


func after_each() -> void:
	if hud != null and is_instance_valid(hud):
		hud.free()
	UiScale.reduce_motion = false


func _run(seconds: float) -> void:
	for i: int in roundi(seconds * 60.0):
		hud.tick_toast(DT)


func test_a_notice_fades_in_over_a_few_frames_and_not_at_once() -> void:
	hud.show_toast("Saved.", 4.0)
	assert_eq(hud.toast_panel.modulate.a, 0.0)
	hud.tick_toast(DT)
	var first: float = hud.toast_panel.modulate.a
	assert_true(first > 0.0 and first < 0.3, "a step of the fade, not a flash: %f" % first)
	_run(0.2)
	assert_eq(hud.toast_panel.modulate.a, 1.0)


func test_reduce_motion_shows_it_at_once() -> void:
	UiScale.reduce_motion = true
	hud.show_toast("Saved.", 4.0)
	hud.tick_toast(DT)
	assert_eq(hud.toast_panel.modulate.a, 1.0)


func test_the_same_words_again_only_keep_the_line_longer() -> void:
	hud.show_toast("Cash is low.", 2.0)
	_run(0.5)
	var serial: int = hud.shown_serial
	var alpha: float = hud.toast_panel.modulate.a
	hud.show_toast("Cash is low.", 4.0, Callable(), false)
	assert_eq(hud.shown_serial, serial, "no new notice")
	assert_eq(hud.toast_panel.modulate.a, alpha, "no restart of the fade")
	assert_true(hud._toast_left_s > 3.0, "it stays longer")
	assert_true(hud._toast_queue.is_empty())


func test_news_waits_until_the_line_on_show_was_readable() -> void:
	hud.show_toast("First.", 4.0, Callable(), false)
	_run(0.3)
	hud.show_toast("Second.", 4.0, Callable(), false)
	assert_eq(hud.toast_label.text, "First.")
	_run(0.5)
	assert_eq(hud.toast_label.text, "First.", "not yet read")
	var last: float = hud.toast_panel.modulate.a
	var went_up_again: bool = false
	var came: bool = false
	for i: int in 240:
		hud.tick_toast(DT)
		var now: float = hud.toast_panel.modulate.a
		if hud.toast_label.text == "Second.":
			came = true
		if now > last + 0.001 and hud.toast_label.text == "First.":
			went_up_again = true
		last = now
	assert_true(came, "then the second comes")
	assert_false(went_up_again, "the first fades once and does not flash back")


func test_an_answer_to_a_tap_replaces_the_line_at_once_with_no_blink() -> void:
	hud.show_toast("First.", 4.0, Callable(), false)
	_run(0.5)
	var alpha: float = hud.toast_panel.modulate.a
	hud.show_toast("Placed it.", 3.0)
	assert_eq(hud.toast_label.text, "Placed it.")
	assert_eq(hud.toast_panel.modulate.a, alpha)


func test_at_most_two_news_wait_and_a_tappable_one_goes_first() -> void:
	hud.show_toast("Now.", 4.0, Callable(), false)
	_run(0.2)
	hud.show_toast("Plain one.", 4.0, Callable(), false)
	hud.show_toast("Plain two.", 4.0, Callable(), false)
	hud.show_toast("Tap me.", 4.0, func() -> void: pass, false)
	assert_eq(hud._toast_queue.size(), 2)
	var words: Array[String] = []
	for entry: Dictionary in hud._toast_queue:
		words.append(str(entry["text"]))
	assert_true(words.has("Tap me."), "the tappable one stays")
	_run(2.0)
	assert_eq(hud.toast_label.text, "Tap me.", "and is shown before the plain one")


func test_a_line_that_waited_under_a_card_comes_back_for_a_while() -> void:
	hud.show_toast("Saved.", 1.0)
	_run(0.3)
	hud.toast_covered = true
	_run(0.5)
	assert_eq(hud.toast_panel.modulate.a, 0.0)
	hud.toast_covered = false
	_run(0.1)
	assert_eq(hud.toast_panel.modulate.a, 0.0, "not at once: the rows under the card lay out first")
	_run(0.4)
	assert_true(hud.toast_panel.modulate.a > 0.0)
	assert_true(hud._toast_left_s >= UiHud.MIN_SHOWN_S - 0.6, "it is read, not a blink of time left")


func test_a_reply_waits_under_a_card_as_long_as_it_takes_and_news_does_not() -> void:
	hud.toast_covered = true
	hud.show_toast("Could not save.", 4.0)
	_run(30.0)
	hud.toast_covered = false
	_run(0.6)
	assert_true(hud.toast_panel.visible and hud.toast_panel.modulate.a > 0.0, "a reply is never lost")
	assert_eq(hud.toast_label.text, "Could not save.")
	_run(8.0)
	assert_false(hud.toast_panel.visible)
	hud.toast_covered = true
	hud.show_toast("It rains.", 4.0, Callable(), false)
	_run(30.0)
	hud.toast_covered = false
	_run(0.6)
	assert_false(hud.toast_panel.visible, "old news is dropped, the bell keeps it")


func test_a_line_that_waits_under_a_card_takes_no_tap() -> void:
	hud.show_toast("Tap me.", 4.0, func() -> void: pass)
	_run(0.3)
	assert_eq(hud.toast_panel.mouse_filter, Control.MOUSE_FILTER_STOP)
	hud.toast_covered = true
	_run(0.1)
	assert_eq(hud.toast_panel.mouse_filter, Control.MOUSE_FILTER_IGNORE, "it is clear, so it lets taps through")
	hud.toast_covered = false
	_run(0.6)
	assert_eq(hud.toast_panel.mouse_filter, Control.MOUSE_FILTER_STOP)


## A busy minute: news, answers and cards, 60 frames a second. The alpha only
## goes up while a notice is new and only goes down at its end or under a card:
## it never goes down and up again inside a second for the same notice.
func test_a_busy_minute_has_no_down_and_up_again() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	var alphas: Array[float] = []
	var serials: Array[int] = []
	for frame: int in 3600:
		if frame % 90 == 0:
			var kind: int = rng.randi_range(0, 3)
			hud.show_toast("News %d." % (frame / 90 % 5), 4.0, Callable(), kind != 0)
		hud.toast_covered = (frame / 300) % 4 == 3
		hud.tick_toast(DT)
		alphas.append(hud.toast_panel.modulate.a if hud.toast_panel.visible else 0.0)
		serials.append(hud.shown_serial)
	var reversals: int = 0
	for i: int in range(2, alphas.size()):
		if alphas[i - 1] < alphas[i - 2] - 0.01:
			for j: int in range(i, mini(alphas.size(), i + 60)):
				if serials[j] != serials[i - 1]:
					break
				# Under a card the line may close and open again once the card goes.
				if alphas[j] > alphas[j - 1] + 0.01 and not hud.toast_covered and (j / 300) % 4 != 3 and (i / 300) % 4 != 3:
					reversals += 1
					break
	assert_eq(reversals, 0)


func test_a_line_that_comes_back_after_a_card_is_read_again_before_news_cuts_it() -> void:
	hud.show_toast("First.", 20.0, Callable(), false)
	_run(0.5)
	hud.show_toast("Second.", 4.0, Callable(), false)
	hud.toast_covered = true
	_run(0.5)
	hud.toast_covered = false
	_run(0.35)
	assert_true(hud.toast_panel.modulate.a > 0.0, "back")
	assert_eq(hud.toast_label.text, "First.")
	_run(0.8)
	assert_eq(hud.toast_label.text, "First.", "read again before the news takes its place")
	assert_true(hud.toast_panel.modulate.a > 0.5)


## A HUD whose message line a test can put under a row: the real check needs the
## HUD in a running tree.
class StuckHud extends UiHud:
	var stuck: bool = false
	var rows_on: Array[int] = []

	func _visible_rows() -> Array[int]:
		return rows_on

	func toast_blocked() -> bool:
		return stuck


## A row that comes to lie over the line (and has no room to move it clear)
## hides it only after it was readable, and lets it back only after the row has
## stayed away a while: nothing fades out and in again inside a second.
func test_a_row_hides_the_line_only_after_it_was_read_and_it_stays_away_a_while() -> void:
	hud.free()
	var stuck_hud: StuckHud = StuckHud.new()
	hud = stuck_hud
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.show_toast("Saved.", 20.0)
	_run(0.5)
	assert_eq(hud.toast_panel.modulate.a, 1.0, "up and clear")
	stuck_hud.stuck = true
	_run(0.5)
	assert_eq(hud.toast_panel.modulate.a, 1.0, "a line only just up is read first")
	_run(0.8)
	assert_eq(hud.toast_panel.modulate.a, 0.0, "then it gives way")
	stuck_hud.stuck = false
	_run(0.5)
	assert_eq(hud.toast_panel.modulate.a, 0.0, "the row is gone, but not yet back: it stays away a while")
	_run(1.2)
	assert_true(hud.toast_panel.modulate.a > 0.0, "back after the row stayed away")


func test_a_row_that_comes_and_goes_inside_a_second_does_not_blink_the_line() -> void:
	hud.free()
	var stuck_hud: StuckHud = StuckHud.new()
	hud = stuck_hud
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.show_toast("Saved.", 20.0)
	_run(2.0)
	var lowest: float = 1.0
	for i: int in 10:
		stuck_hud.stuck = i % 2 == 0
		_run(0.2)
		lowest = minf(lowest, hud.toast_panel.modulate.a)
	assert_eq(lowest, 1.0, "a row at the edge that flips every 0.2 s never reaches the line")


## A row the player opens (one that was not there a moment ago) closes the line
## at once, as a card does, even when the line has only just come up.
func test_a_row_the_player_opens_closes_the_line_at_once() -> void:
	hud.free()
	var stuck_hud: StuckHud = StuckHud.new()
	hud = stuck_hud
	hud.rebuild(UiScale.Form.COMPACT, false)
	hud.show_toast("Saved.", 20.0)
	_run(0.4)
	assert_eq(hud.toast_panel.modulate.a, 1.0)
	stuck_hud.stuck = true
	stuck_hud.rows_on = [4242]
	_run(0.5)
	assert_eq(hud.toast_panel.modulate.a, 0.0, "gone at once, not after the reading time")
