# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tools/capture/seventh_round.gd"
## The cards in the real park screen while the window changes shape, by finger:
## the Demolish question, the failed test card (then its engineer button, after
## the turns), the passed card, a card closed on purpose (the strip says the
## engineer can still fix it and a tap brings the card back), and the ride panel
## of a failed ride. Windowed, one at a time, a fresh user folder:
##
##   APPDATA="<a new folder>" bash scripts/gpu.sh 900 --path . --resolution 1088x906 \
##       --script res://tests/ui/real_cards.gd -- --park=s02 --part=cards
##
## Lines: RC| notes, FINDING| findings, RCFAIL| what did not hold.

var _rc_fails: int = 0


func _init() -> void:
	_out = "user://real_cards/"


func _rc_fail(text: String) -> void:
	_rc_fails += 1
	print("RCFAIL| %s" % text)


func _has(word: String) -> bool:
	return _card_words().contains(word)


func _t7_cards() -> void:
	var p: Park = _park()
	await _ready_one(0, false)
	var r: Ride = _coaster()
	await _riders_on(r, 150.0)
	if not await _open_editor(r):
		_rc_fail("the editor did not open")
		return
	# A. The Demolish question through two turns, then answered.
	for i: int in 30:
		if not _panel().controls[&"demolish_last"].disabled:
			break
		await f.seconds(1.0)
	await f.tap_button(_panel().controls[&"demolish_last"])
	await f.seconds(0.6)
	if not _has("UiConfirm"):
		_rc_fail("no Demolish question after the tap")
	await _turn("rc_demolish", func() -> String: return "cards '%s', buttons %s" % [_card_words(), _buttons_now()])
	if not _has("UiConfirm"):
		_rc_fail("the Demolish question did not live through the turns")
	var cancel: UiButton = f.button("Cancel")
	if cancel != null:
		await f.tap_button(cancel)
	else:
		_rc_fail("no Cancel button on the question after the turns")
	await f.seconds(0.5)
	if _has("UiConfirm"):
		_rc_fail("Cancel did not close the question")
	# B. A failed test, with its card through the turns.
	print("RC| before: context '%s', state %d, cards '%s'" % [_context_words(), r.track.test_state, _card_words()])
	await _ctl("context")
	await _finish_wait(60.0)
	print("RC| after finish: context '%s', state %d, cards '%s', pieces %d" % [_context_words(), r.track.test_state, _card_words(), r.track.segments.size()])
	await _ctl("build")
	await f.seconds(1.0)
	await _close_rounds(10)
	print("RC| after build: context '%s', state %d, cards '%s'" % [_context_words(), r.track.test_state, _card_words()])
	for l: TrackSegment in r.track.segments:
		if l.flags & TrackSegment.FLAG_LIFT != 0:
			l.flags &= ~TrackSegment.FLAG_LIFT
	print("RC| SETUP by script: lift pieces taken off so the test fails")
	if _context_words() == "Stop test":
		await _ctl("context")
		await f.until(func() -> bool: return _context_words() == "Test", 30.0)
	print("RC| before test: context '%s', state %d" % [_context_words(), r.track.test_state])
	await _ctl("context")
	await f.seconds(3.0)
	print("RC| 3 s after test tap: context '%s', state %d, cards '%s'" % [_context_words(), r.track.test_state, _card_words()])
	var up: bool = await f.until(func() -> bool: return _has("UiTestCard") and r.track.test_state == TrackRide.TestState.FAILED, 240.0)
	await f.seconds(1.5)
	if not up:
		_rc_fail("the failed card did not come up (state %d, cards '%s')" % [r.track.test_state, _card_words()])
		return
	print("RC| failed card up: %s" % _buttons_now())
	await _turn("rc_failed", func() -> String:
		var miss: PackedStringArray = PackedStringArray()
		for t: String in ["Have the engineer", "Fix it myself", "Keep building"]:
			var bt: UiButton = f.button(t, true)
			if bt == null:
				miss.append("%s: gone" % t)
			elif not _in_view(bt):
				miss.append("%s: out of view" % t)
		return "cards '%s', missing %s" % [_card_words(), str(miss)])
	if not _has("UiTestCard"):
		_rc_fail("the failed card did not live through the turns")
	# C. Closed on purpose: the strip says the engineer can fix it, a tap brings the card back.
	var keep: UiButton = f.button("Keep building")
	if keep != null:
		await f.tap_button(keep)
		await f.seconds(1.0)
	if _has("UiTestCard"):
		_rc_fail("Keep building did not close the card")
	var strip: UiButton = _panel().strip
	print("RC| card closed on purpose: strip '%s' / '%s'" % [strip.label, strip.sub_label])
	if not strip.sub_label.contains("engineer"):
		_rc_fail("the strip does not say the engineer can still fix it: '%s'" % strip.sub_label)
	await f.tap_button(strip)
	await f.seconds(1.0)
	if not _has("UiTestCard"):
		_rc_fail("a tap on the strip did not bring the card back")
	# D. The ride panel of the failed ride offers the engineer too.
	keep = f.button("Keep building")
	if keep != null:
		await f.tap_button(keep)
		await f.seconds(0.8)
	var done: UiButton = f.button("Done")
	if done != null:
		await f.tap_button(done)
		await f.seconds(0.4)
	await f.tap_button(_panel().controls[&"close"])
	await f.seconds(1.0)
	await _close_tool()
	await _clear()
	await _bring(r.track.station_tile)
	await f.tap(_tile_screen(r.track.station_tile))
	await f.seconds(1.0)
	var pan: UiRidePanel = _node_of("UiRidePanel") as UiRidePanel
	print("RC| ride panel: %s, test state %d, ride state %d, buttons %s" % [str(pan != null), r.track.test_state, r.state, _buttons_now()])
	await f.shot("rc_ridepanel")
	if pan == null or pan.engineer_offer == null or not pan.engineer_offer.visible:
		_rc_fail("the ride panel of the failed ride does not offer the engineer")
	else:
		print("RC| ride panel offers: '%s'" % pan.engineer_offer.engineer_button.label)
	await _close_panels_loose()
	# E. The engineer fix from the card, after the turns.
	if not await _open_editor(r):
		_rc_fail("the editor did not open again")
		return
	# The last test still stands as failed, so the strip says the engineer can help:
	# a tap on it brings the card (the context button now offers the lift instead).
	await f.seconds(1.0)
	print("RC| editor again: strip '%s' / '%s', state %d, cards '%s'" % [_panel().strip.label, _panel().strip.sub_label, r.track.test_state, _card_words()])
	if not _has("UiTestCard"):
		await f.tap_button(_panel().strip)
		await f.seconds(1.0)
	if not _has("UiTestCard"):
		_rc_fail("the strip did not bring the card back after reopening the editor")
	await _turn("rc_failed2", func() -> String: return "cards '%s'" % _card_words())
	var eng: UiButton = f.button("Have the engineer", true)
	if eng == null:
		_rc_fail("no engineer button after the turns (cards '%s')" % _card_words())
	else:
		await f.tap_button(eng)
		await f.until(func() -> bool: return r.track.test_state == TrackRide.TestState.PASSED, 240.0)
		await f.seconds(2.0)
		if not _has("UiTestCard"):
			_rc_fail("no passed card after the engineer's fix")
		print("RC| passed card: %s" % _buttons_now())
		await _turn("rc_passed", func() -> String:
			var miss: PackedStringArray = PackedStringArray()
			for t: String in ["Undo the fix", "Ride panel", "Save design", "Keep building"]:
				var bt: UiButton = f.button(t, true)
				if bt == null:
					miss.append("%s: gone" % t)
				elif not _in_view(bt):
					miss.append("%s: out of view" % t)
			return "cards '%s', missing %s" % [_card_words(), str(miss)])
		if not _has("UiTestCard"):
			_rc_fail("the passed card did not live through the turns")
		var keep2: UiButton = f.button("Keep building")
		if keep2 != null:
			await f.tap_button(keep2)
			await f.seconds(0.6)
	await _close_panels_loose()
	await _close_tool()
	await _clear()
	print("RC| done, %d failures" % _rc_fails)
	if _rc_fails > 0:
		f.finding("Medium", "ui-dev", "Cards and the window changing shape", "%d checks failed, see RCFAIL lines" % _rc_fails)
