# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Train and car counts through a save and an undo. A count a player can
## reach never drops a ride on loading, a loaded track keeps the count it was
## saved with, and undoing the piece that closed a circuit gives back the
## count the closing cut to what fits. Found by the fuzzer (SimFuzzer).

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


## The whole park as the save store writes it, the way the fuzzer compares.
func _state(p: Park) -> String:
	return JSON.stringify(SaveStore.park_to_dict(p), "", true, true)


## Saves the park to JSON text and loads it back, as the game does.
func _reload(p: Park) -> Park:
	var parsed: Variant = JSON.parse_string(_state(p))
	assert_true(parsed is Dictionary, "the save parses")
	if not (parsed is Dictionary):
		return null
	var back: Park = SaveStore.park_from_dict(parsed, Fx.library())
	assert_not_null(back, "the save loads: " + SaveStore.last_error)
	return back


## The saved track without its version, which every edit moves on (an undo
## too), as the fuzzer compares an undo.
func _track_text(t: TrackRide) -> String:
	var d: Dictionary = t.to_dict()
	d.erase("version")
	return JSON.stringify(d)


## The ride's saved track, as the file holds it.
func _saved_track(p: Park, id: int) -> Dictionary:
	var d: Dictionary = SaveStore.park_to_dict(p)
	for item: Variant in SimRead.array_at(d.get("rides", {}) as Dictionary, "rides"):
		if item is Dictionary and int((item as Dictionary).get("id", -1)) == id:
			var track: Variant = (item as Dictionary).get("track")
			return track if track is Dictionary else {}
	return {}


## A chairlift starts with its 80 chairs (data/rides/chairlift.json) while
## its line is unfinished; only one runs until the line is closed. Loading
## used to refuse any count over 64 and drop the whole ride. The save text
## is the same as the version before wrote (to_dict did not change), so a
## file of that version that still holds the ride loads it again now.
func test_an_unfinished_chairlift_keeps_its_eighty_chairs_through_a_save() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 24, 30, 0, 1, 6, "chairlift")
	assert_ne(id, 0, "station built")
	if id == 0:
		return
	assert_eq(p.rides.ride(id).track.train_count, 80, "the type's default")
	assert_eq(int(_saved_track(p, id).get("trains", 0)), 80, "the file says 80, as before")
	var back: Park = _reload(p)
	if back == null:
		return
	assert_not_null(back.rides.ride(id), "the chairlift is still there")
	if back.rides.ride(id) == null:
		return
	assert_eq(back.rides.ride(id).track.train_count, 80, "and keeps its 80 chairs")
	assert_true(_state(p) == _state(back), "the loaded park saves the same")


## A finished chairlift with more than 64 chairs: a line of 110 straights
## between the two stations, 24 + 440 + 4 = 468 m, loops out and back round
## both wheels, 2 x 468 + 2 x pi x 1.5 = 945 m. A chair for every 12 m (a
## 2.5 m chair and a 9.5 m gap) gives 78, under the type's 80.
func test_a_finished_chairlift_with_more_than_64_chairs_survives_a_save() -> void:
	var p: Park = Fx.park(128)
	var r: Ride = Fx.layout(p, 4, 30, 0, Fx.times("straight", 110), true, true, "chairlift")
	assert_not_null(r, "line built and closed")
	if r == null:
		return
	assert_true(r.track.is_circuit_complete(), "closed by the far station")
	assert_near(r.track.length(), 945.4, 0.1, "the loop")
	assert_eq(r.track.trains.size(), 78, "a chair for every 12 m")
	assert_eq(r.track.train_count, 78)
	# The ride takes in its far station on the next tick after the edit
	# (RideStore.sync_platforms), as the game always runs one before a save.
	p.tick()
	var back: Park = _reload(p)
	if back == null:
		return
	assert_not_null(back.rides.ride(r.id), "the chairlift is still there")
	if back.rides.ride(r.id) == null:
		return
	assert_eq(back.rides.ride(r.id).track.trains.size(), 78, "with all its chairs")
	assert_true(_state(p) == _state(back), "the loaded park saves the same")


## A new track holds the type's default trains (a spinning coaster's 4)
## until its circuit closes; loading used to cut it to what fits on an open
## track, one. The fuzzer's case was a spinning coaster's station alone.
func test_an_unfinished_coaster_keeps_its_default_trains_through_a_save() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 37, 29, 0, 3, 4, "spinning_coaster")
	assert_ne(id, 0, "station built")
	if id == 0:
		return
	assert_eq(p.rides.ride(id).track.train_count, 4, "the type's default")
	assert_eq(p.rides.ride(id).track.trains.size(), 1, "one runs on an open track")
	var back: Park = _reload(p)
	if back == null:
		return
	assert_eq(back.rides.ride(id).track.train_count, 4, "kept")
	assert_eq(back.rides.ride(id).track.trains.size(), 1)
	assert_true(_state(p) == _state(back), "the loaded park saves the same")


## Close builds the way home as one batch. Closing cuts the count to what
## fits: a station and a lift are two blocks, so one train. The cut trains
## are paid back at the price the station charged for them. Undoing the
## batch takes the pieces away, gives the 4 back and charges for them again,
## so the track and the money are as they were, to the last cent.
##
## By hand: a spinning coaster's car costs $600 (car_price 60000 cents) and
## a train is one car. The station charged for the type's default 4 trains,
## 4 x 1 x 60000 = 240000. Closing keeps 1, so 3 x 1 x 60000 = 180000 comes
## back, all of it, as the ride has never been open (refund_of).
func test_undoing_the_close_gives_the_train_count_back() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(2), false, true, "spinning_coaster")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.train_count, 4, "open, the type's default")
	var before: String = _track_text(t)
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	assert_false(route.is_empty(), "a way home")
	var res: CommandResult = p.execute(route)
	assert_true(res.ok, "closed: " + res.error)
	if not res.ok:
		return
	assert_true(t.is_circuit_complete())
	assert_eq(t.train_count, 1, "cut to what fits")
	assert_eq(res.refund, 180000, "the 3 cut trains paid back")
	assert_eq(p.finance.cash, cash - res.cost + 180000, "the pieces paid, the trains back")
	assert_eq(r.paid, paid + res.cost - 180000, "the ride cost that much less")
	assert_eq(p.finance.source_total("L16", r.id, 0), 180000, "booked as a refund")
	for inv: Dictionary in res.inverse:
		var c: Dictionary = inv.duplicate(true)
		c["sum_checked"] = true
		assert_true(p.execute(c).ok, "the undo runs")
	assert_false(t.is_circuit_complete(), "open again")
	assert_eq(t.train_count, 4, "the count from before")
	assert_true(_track_text(t) == before, "the track as it was")
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid, "what the ride cost, as before")
	assert_eq(p.finance.source_total("L16", r.id, 0), 0, "the refund and its charge cancel")
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## Closing piece by piece: the last piece cuts the trains and pays them back,
## and its undo is one removal that carries the count and the money. The
## numbers are the ones worked out above: 180000 for the 3 cut trains.
func test_the_piece_that_closes_pays_the_cut_trains_back() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(2), false, true, "spinning_coaster")
	assert_not_null(r, "built")
	if r == null:
		return
	var t: TrackRide = r.track
	var route: Dictionary = TrackBuilder.close_circuit(p, r.id)
	var items: Array = route.get("commands", [])
	assert_true(items.size() >= 1, "a way home")
	if items.is_empty():
		return
	for i: int in items.size() - 1:
		assert_true(p.execute(items[i]).ok, "piece %d" % i)
	assert_eq(t.train_count, 4, "still open")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var last: CommandResult = p.execute(items[items.size() - 1])
	assert_true(last.ok, "the last piece: " + last.error)
	if not last.ok:
		return
	assert_true(t.is_circuit_complete(), "closed")
	assert_eq(t.train_count, 1)
	assert_eq(last.refund, 180000, "the 3 cut trains")
	assert_eq(int(last.data.get("train_refund", 0)), 180000, "said in the result")
	assert_eq(p.finance.cash, cash - last.cost + 180000)
	var undo: Dictionary = last.inverse[0]
	assert_eq(int(undo.get("trains", 0)), 4, "the undo carries the count")
	assert_eq(int(undo.get("train_cash", 0)), 180000, "and the money")
	# The undo charges 180000 and pays back the piece in full (an undo). With
	# no cash it waits, unless the tool host checked the whole undo's sum.
	var keep: int = p.finance.cash
	p.finance.cash = 0
	assert_eq(p.execute(undo).error, "no_cash", "the trains must be paid for")
	p.finance.cash = keep
	var back: CommandResult = p.execute(undo)
	assert_true(back.ok, "the undo runs: " + back.error)
	assert_eq(back.cost, 180000, "the trains charged again")
	assert_eq(back.refund, last.cost, "the piece paid back")
	assert_eq(t.train_count, 4)
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid)
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## The undo's count and money are checked like any command field. Putting 3
## trains back on this closed coaster (1 runs) is worth 180000, and as the
## ride has never been open the charge must be exactly that: less would gain
## trains for nothing, more would take money for nothing.
func test_a_count_on_a_removal_is_checked() -> void:
	var p: Park = Fx.park(64)
	var r: Ride = Fx.layout(p, 10, 30, 0, Fx.hill(2), true, true, "spinning_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	assert_eq(r.track.train_count, 1)
	for bad: Variant in [0, 11, -1, 1.5, "4", null, 1e300]:
		var c: Dictionary = TrackArea.track_remove_last(r.id, true)
		c["trains"] = bad
		c["train_cash"] = 0
		assert_eq(p.execute(c).error, "bad_value", "trains %s" % str(bad))
	for bad: Variant in [-1, 0, 179999, 180001, 1.5, "180000", null, 1e300]:
		var c: Dictionary = TrackArea.track_remove_last(r.id, true)
		c["trains"] = 4
		c["train_cash"] = bad
		assert_eq(p.execute(c).error, "bad_value", "train_cash %s" % str(bad))
	var no_cash: Dictionary = TrackArea.track_remove_last(r.id, true)
	no_cash["trains"] = 4
	assert_eq(p.execute(no_cash).error, "bad_value", "a count needs its money")
	var no_count: Dictionary = TrackArea.track_remove_last(r.id, true)
	no_count["train_cash"] = 0
	assert_eq(p.execute(no_count).error, "bad_value", "money needs its count")
	assert_true(r.track.is_circuit_complete(), "nothing taken away")
	assert_eq(r.track.train_count, 1, "nothing put back")


## A saved count is clamped to the type's range, or past the far ceiling
## (a tampered save) left at the type's default. It never drops the ride.
func test_a_saved_count_out_of_range_is_clamped() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 10, 30, 0, 1, 6, "looping_coaster")
	assert_ne(id, 0, "station built")
	if id == 0:
		return
	var t: TrackRide = p.rides.ride(id).track
	# Looping coaster: 3 to 8 cars, 6 by default; 1 to 3 trains, 1 by default.
	var cases: Array = [
		[{"trains": 2, "cars": 7}, 2, 7],
		[{"trains": 65, "cars": 99}, 3, 8],
		[{"trains": 5000, "cars": 5000}, 1, 6],
		[{"trains": 0, "cars": 0}, 1, 6],
		[{"trains": "x", "cars": null}, 1, 6],
		[{"trains": 2.5, "cars": -3}, 1, 6],
	]
	for item: Array in cases:
		var d: Dictionary = t.to_dict()
		var change: Dictionary = item[0]
		for key: String in ["trains", "cars"]:
			d[key] = change[key]
		var copy: TrackRide = TrackRide.new()
		copy.def = t.def
		assert_true(copy.from_dict(p, d), "loads with %s" % str(change))
		assert_eq(copy.train_count, int(item[1]), "trains from %s" % str(change))
		assert_eq(copy.cars, int(item[2]), "cars from %s" % str(change))
	var missing: Dictionary = t.to_dict()
	missing.erase("trains")
	missing.erase("cars")
	var old: TrackRide = TrackRide.new()
	old.def = t.def
	assert_true(old.from_dict(p, missing), "loads without the counts")
	assert_eq(old.train_count, 1, "the default")
	assert_eq(old.cars, 6, "the default")


## Taking a block brake off a closed coaster leaves fewer places for trains
## to wait, so the count is cut (TrackRide.refresh). The cut train is paid
## back, and the undo puts the block and the train back and charges again.
##
## By hand: station, lift and block brake are three places to wait, so 2
## trains fit (one place stays free). Without the block, 1 fits. A looping
## coaster's car costs $500 (car_price 50000 cents) and a train is 6 cars by
## default, so the cut train is worth 6 x 50000 = 300000, all of it paid
## back as the ride has never been open. The block itself costs more than a
## plain piece, and that difference comes back as well.
func test_taking_a_block_brake_off_pays_the_cut_train_back() -> void:
	var p: Park = Fx.park(64)
	var ids: Array = Fx.hill(2)
	ids.append("straight:block")
	var r: Ride = Fx.layout(p, 10, 30, 0, ids, true, true, "looping_coaster")
	assert_not_null(r, "built and closed")
	if r == null:
		return
	var t: TrackRide = r.track
	assert_eq(t.max_trains(), 2, "station, lift and block")
	assert_true(p.execute(TrackArea.track_trains(r.id, 2, 6)).ok, "a second train")
	var at: int = -1
	for i: int in t.segments.size():
		if t.segments[i].flags & TrackSegment.FLAG_BLOCK != 0:
			at = i
	assert_true(at > 0, "the block brake")
	if at < 0:
		return
	assert_eq(t.max_trains_if(at, 0), 1, "room for one without it")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var before: String = _track_text(t)
	var off: CommandResult = p.execute(TrackArea.track_modify(r.id, at, "", 0))
	assert_true(off.ok, "block off: " + off.error)
	if not off.ok:
		return
	assert_eq(t.train_count, 1, "cut to what fits")
	assert_eq(int(off.data.get("train_refund", 0)), 300000, "the cut train")
	assert_true(off.refund > 300000, "and the block's price above a plain piece")
	assert_eq(p.finance.cash, cash + off.refund, "both paid back")
	var undo: Dictionary = off.inverse[0]
	assert_eq(int(undo.get("trains", 0)), 2, "the undo carries the count")
	assert_eq(int(undo.get("train_cash", 0)), 300000, "and the money")
	# More trains than fit once the block is back would be paid for and lost.
	var greedy: Dictionary = undo.duplicate(true)
	greedy["trains"] = 3
	greedy["train_cash"] = 600000
	assert_eq(p.execute(greedy).error, "bad_value", "3 trains do not fit")
	var c: Dictionary = undo.duplicate(true)
	c["sum_checked"] = true
	var back: CommandResult = p.execute(c)
	assert_true(back.ok, "the undo runs: " + back.error)
	assert_eq(t.train_count, 2, "the train is back")
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid, "what the ride cost, as before")
	assert_true(_track_text(t) == before, "the track as it was")
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## Longer trains need more room on a monorail, which spaces its trains by
## distance. The trains control counts the room with the new car count, so a
## change never charges for a train that would not fit.
##
## By hand: the loop is a 3 tile station (12 m), three straights (12 m) and
## four small curves of c meters each, L = 24 + 4c. A small curve has a 6 m
## radius and eases in and out, so c is more than a plain quarter circle,
## 6 x pi / 2 = 9.42 m. The test checks it is under 14.25 m too, which keeps
## L between 61.7 and 81 m. A monorail train takes 2.5 m a car plus a 12 m
## gap (no engine). With 3 cars that is 19.5 m: L / 19.5 is at least 3.16,
## so 3, the type's most. With 6 cars it is 27 m: L / 27 is under 3, so 2
## trains. Going from 3 trains of 3 cars to 2 trains of 6 costs
## 90000 x (6 x 2 - 3 x 3) = 270000 cents ($900 a car).
func test_more_cars_count_the_room_they_need() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "monorail")
	assert_ne(id, 0, "station")
	if id == 0:
		return
	for piece: String in ["curve_small_r", "curve_small_r", "straight", "straight", "straight", "curve_small_r", "curve_small_r"]:
		var res: CommandResult = p.execute(TrackArea.track_build(id, true, piece))
		assert_true(res.ok, "%s: %s" % [piece, res.error])
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_true(t.is_circuit_complete(), "closed")
	var c: float = TrackCatalog.piece("curve_small_r").length
	assert_true(c > 9.42 and c < 14.25, "a small curve is %.2f m" % c)
	assert_near(t.length(), 24.0 + 4.0 * c, 0.01, "L = 24 + 4c")
	assert_eq(t.max_trains_with(3), 3, "3 cars: the type's most")
	assert_eq(t.max_trains_with(6), 2, "6 cars: 2 trains")
	assert_eq(t.max_trains_with(t.cars), t.max_trains(), "its own count")
	assert_true(p.execute(TrackArea.track_trains(id, 3, 3)).ok, "3 trains of 3")
	var cash: int = p.finance.cash
	var no: CommandResult = p.execute(TrackArea.track_trains(id, 3, 6))
	assert_eq(no.error, "bad_value", "3 trains of 6 do not fit")
	assert_eq(int(no.data.get("max", 0)), 2, "the most for 6 cars")
	assert_eq(p.finance.cash, cash, "nothing paid")
	assert_eq(t.train_count, 3)
	assert_eq(t.cars, 3)
	var yes: CommandResult = p.execute(TrackArea.track_trains(id, 2, 6))
	assert_true(yes.ok, "2 trains of 6: " + yes.error)
	assert_eq(yes.cost, 270000, "the 3 more cars")
	assert_eq(p.finance.cash, cash - 270000)
	assert_eq(t.train_count, 2, "both run, none lost")
	assert_eq(t.trains.size(), 2)


const SHUTTLE_TYPE: String = "count_shuttle_test"


## A finished shuttle runs one train (max_trains), so finishing one cuts the
## others and pays them back. Undoing the finish puts them back and charges
## again. No type has a shuttle with two trains today, so the test makes
## one from the launched coaster (as tests/track/test_track_shuttle.gd).
##
## By hand: a launched coaster's car costs $800 (car_price 80000 cents) and a
## train is 5 cars by default. With 2 trains by default, finishing keeps 1,
## so 5 x 80000 = 400000 comes back.
func test_finishing_a_shuttle_pays_the_cut_train_back() -> void:
	var lib: DefLibrary = Fx.library()
	var base: RideDef = lib.ride("launched_coaster")
	var d: RideDef = RideDef.new()
	for prop: Dictionary in base.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE != 0:
			d.set(str(prop["name"]), base.get(str(prop["name"])))
	d.id = SHUTTLE_TYPE
	d.track = base.track.duplicate(true)
	d.track["modes"] = ["shuttle"]
	d.track["trains_default"] = 2
	lib.rides[SHUTTLE_TYPE] = d
	_finish_a_shuttle()
	lib.rides.erase(SHUTTLE_TYPE)


func _finish_a_shuttle() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 20, 30, 0, 1, 6, SHUTTLE_TYPE)
	assert_ne(id, 0, "station")
	if id == 0:
		return
	var spike: Array = ["slope_0_1", "slope_1_2", "slope_2_2", "slope_2_2", "slope_2_2"]
	for k: int in 4:
		assert_true(p.execute(TrackArea.track_build(id, true, "straight", "launch")).ok, "launch %d" % k)
	for piece: String in spike:
		assert_true(p.execute(TrackArea.track_build(id, true, piece)).ok, "spike A " + piece)
	for k: int in 2:
		assert_true(p.execute(TrackArea.track_build(id, false, "straight", "brake", 30)).ok, "brakes %d" % k)
	for piece: String in spike:
		assert_true(p.execute(TrackArea.track_build(id, false, piece)).ok, "spike B " + piece)
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_eq(t.train_count, 2, "the test type's default")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var fin: CommandResult = p.execute(TrackArea.track_finish(id))
	assert_true(fin.ok, "finished: " + fin.error)
	if not fin.ok:
		return
	assert_eq(t.train_count, 1, "a shuttle runs one")
	assert_eq(fin.refund, 400000, "the other paid back")
	assert_eq(p.finance.cash, cash + 400000)
	var undo: Dictionary = fin.inverse[0]
	assert_eq(int(undo.get("trains", 0)), 2, "the undo carries the count")
	assert_eq(int(undo.get("train_cash", 0)), 400000, "and the money")
	var c: Dictionary = undo.duplicate(true)
	c["sum_checked"] = true
	var back: CommandResult = p.execute(c)
	assert_true(back.ok, "the undo runs: " + back.error)
	assert_eq(back.cost, 400000, "the train charged again")
	assert_false(t.shuttle_done, "open again")
	assert_eq(t.train_count, 2, "the train is back")
	assert_eq(p.finance.cash, cash, "every cent back")
	assert_eq(r.paid, paid, "what the ride cost, as before")
	assert_true(p.finance.ledger_matches(), "the ledger adds up")


## A new soapbox derby starts with its type's 4 carts, though its open track
## has room for one (max_trains). Going down to 1 pays 3 back, and the undo
## brings the 4 back and charges for them again, whatever the short station
## allows today: only closing the circuit cuts the count to what fits. Found
## by the fuzzer (hills, seed 15).
##
## By hand: a cart costs $240 (car_price 24000 cents) and a train is one
## cart. 4 x 24000 = 96000 down to 1 x 24000 = 24000, so 72000 comes back,
## all of it, as the ride has never been open (refund_of), and the undo
## charges the same 72000.
func test_undo_brings_back_the_count_an_open_track_had() -> void:
	var p: Park = Fx.park(64)
	var id: int = Fx.start(p, 20, 30, 0, 1, 3, "soapbox_derby")
	assert_ne(id, 0, "a soapbox derby station")
	if id == 0:
		return
	var r: Ride = p.rides.ride(id)
	var t: TrackRide = r.track
	assert_eq([t.train_count, t.cars, t.max_trains()], [4, 1, 1], "the type's 4 on a track with room for one")
	var cash: int = p.finance.cash
	var paid: int = r.paid
	var res: CommandResult = p.execute(TrackArea.track_trains(id, 1, 1))
	assert_true(res.ok, res.error)
	if not res.ok:
		return
	assert_eq(p.finance.cash, cash + 72000, "3 carts paid back")
	var back: Dictionary = res.inverse[0]
	assert_eq([int(back["trains"]), int(back["cash"])], [4, -72000], "the undo")
	var undo: CommandResult = p.execute(back)
	assert_true(undo.ok, "undo: %s %s" % [undo.error, undo.data])
	assert_eq(t.train_count, 4, "the count the ride had")
	assert_eq(p.finance.cash, cash, "every cent charged again")
	assert_eq(r.paid, paid)
	# A change of the player's own still counts the room.
	assert_eq(p.check(TrackArea.track_trains(id, 2, 1)).error, "bad_value", "2 carts do not fit an open track")
