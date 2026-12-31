# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name ParkRecords
extends RefCounted
## The park's records (FEATURES F7). The first five are checked when a
## tracked ride passes its test, the last two at each month end. A record is
## set only when it beats the old one by a clear margin, so a retest does not
## spam the news. A record stays when its ride is demolished.
##
## Values are whole numbers: speed in hundredths of m/s, drop, height and
## length in centimeters, inversions, excitement in hundredths, riders.

const KINDS: PackedStringArray = ["fastest", "biggest_drop", "tallest", "longest", "most_inversions", "most_exciting", "busiest_month"]
## Plain names for the records page, in KINDS order.
const NAMES: PackedStringArray = ["Fastest ride", "Biggest drop", "Tallest ride", "Longest ride", "Most upside down", "Most exciting", "Busiest month"]
## How much a new value must beat the old one by, in KINDS order.
const MARGINS: PackedInt32Array = [50, 100, 100, 1000, 1, 5, 1]
## Far ceiling on a saved value.
const MAX_VALUE: int = 1000000000
const MAX_NAME: int = 64

## One entry per kind that has a record, in KINDS order. Each holds:
## kind (String), value (int), ride (the ride id, which is never reused),
## name (the ride's name when it was set), month (months since the park
## began, SimClock.month_count) and news (the month of the last news line
## for this kind, so at most one a month).
var entries: Array[Dictionary] = []


func is_empty() -> bool:
	return entries.is_empty()


## The entry for kind, or an empty Dictionary. Read only.
func entry(kind: String) -> Dictionary:
	for e: Dictionary in entries:
		if str(e["kind"]) == kind:
			return e
	return {}


## The record kinds this ride holds now, in KINDS order (for the ride panel
## badge). Pure.
func held_by(ride_id: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for e: Dictionary in entries:
		if int(e["ride"]) == ride_id:
			out.append(str(e["kind"]))
	return out


## True when the record's ride has been demolished (the page says "(gone)").
static func is_gone(park: Park, e: Dictionary) -> bool:
	return park.rides.ride(int(e.get("ride", 0))) == null


## A tracked ride passed its test: the first five records (F7). Not in the
## scenario editor, where time stands still, and not for a scenario's
## starting park, whose rides are tested before the first tick: those rides
## were there already.
func ride_tested(park: Park, r: Ride) -> void:
	if r == null or r.track == null or r.track.measurements == null or park.clock.tick == 0:
		return
	if park.scenario.def != null and park.scenario.def.editor:
		return
	var m: RideMeasurements = r.track.measurements
	_offer(park, "fastest", r, roundi(m.top_speed * 100.0))
	_offer(park, "biggest_drop", r, roundi(m.biggest_drop * 100.0))
	_offer(park, "tallest", r, roundi(m.max_height * 100.0))
	_offer(park, "longest", r, roundi(m.length * 100.0))
	_offer(park, "most_inversions", r, m.inversions)


## At each month end, after the rides have moved this month's riders to last
## month: the busiest ride and the most exciting ride (F7). Ties go to the
## ride that comes first in the ride list.
func end_month(park: Park) -> void:
	var busiest: Ride = null
	var exciting: Ride = null
	for id: int in park.rides.ids:
		var r: Ride = park.rides.ride(id)
		if r == null:
			continue
		if busiest == null or r.riders_last_month > busiest.riders_last_month:
			busiest = r
		if r.excitement >= 0 and (exciting == null or r.excitement > exciting.excitement):
			exciting = r
	if busiest != null:
		_offer(park, "busiest_month", busiest, busiest.riders_last_month)
	if exciting != null:
		_offer(park, "most_exciting", exciting, exciting.excitement)


## Sets the record when value beats the old one by the margin. The first
## record of a kind needs a value above 0.
func _offer(park: Park, kind: String, r: Ride, value: int) -> void:
	var k: int = KINDS.find(kind)
	if k < 0 or value <= 0:
		return
	value = mini(value, MAX_VALUE)
	var month: int = park.clock.month_count()
	var at: int = -1
	for i: int in entries.size():
		if str(entries[i]["kind"]) == kind:
			at = i
			break
	var news_month: int = -1
	if at >= 0:
		var old: Dictionary = entries[at]
		if value < int(old["value"]) + MARGINS[k]:
			return
		news_month = int(old["news"])
	var e: Dictionary = {"kind": kind, "value": value, "ride": r.id, "name": r.name, "month": month, "news": news_month}
	if news_month != month:
		e["news"] = month
		park.events.push("park.record", {"kind": kind, "ride": r.id, "name": r.name, "value": value, "text": news_text(kind, r.name, value), "pos": park.rides.position_of(park, r)})
	if at >= 0:
		entries[at] = e
	else:
		entries.append(e)
		_sort()


func _sort() -> void:
	var sorted: Array[Dictionary] = []
	for kind: String in KINDS:
		for e: Dictionary in entries:
			if str(e["kind"]) == kind:
				sorted.append(e)
	entries = sorted


## The value in words, as the records page and the news show it. Pure.
static func value_text(kind: String, value: int) -> String:
	match kind:
		"fastest":
			var ms: float = float(value) / 100.0
			return "%.1f m/s, %d km/h" % [ms, roundi(ms * 3.6)]
		"biggest_drop", "tallest", "longest":
			return "%d m" % roundi(float(value) / 100.0)
		"most_inversions":
			return "%d upside down" % value
		"most_exciting":
			return "excitement %.2f" % (float(value) / 100.0)
		"busiest_month":
			return "%d riders in a month" % value
	return str(value)


## The news line for a new record (F7). Pure.
static func news_text(kind: String, ride_name: String, value: int) -> String:
	var what: String = ""
	match kind:
		"fastest":
			what = "is the fastest ride in the park"
		"biggest_drop":
			what = "has the biggest drop in the park"
		"tallest":
			what = "is the tallest ride in the park"
		"longest":
			what = "is the longest ride in the park"
		"most_inversions":
			what = "turns riders upside down the most times in the park"
		"most_exciting":
			what = "is the most exciting ride in the park"
		"busiest_month":
			what = "had the busiest month of any ride in the park"
		_:
			return ""
	return "New park record: %s %s at %s." % [ride_name, what, value_text(kind, value)]


## Saved only when there is a record, so a park without one saves as before.
func to_list() -> Array:
	var out: Array = []
	for e: Dictionary in entries:
		out.append({"kind": e["kind"], "value": e["value"], "ride": e["ride"], "name": e["name"], "month": e["month"], "news": e["news"]})
	return out


## Reads the saved list. A bad entry is skipped, a second entry of a kind is
## skipped, so a damaged list still loads the good records.
func from_list(data: Array) -> void:
	entries = []
	for item: Variant in data:
		if entries.size() >= KINDS.size():
			break
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var kind: String = SimRead.text_at(d, "kind", "", 32)
		if KINDS.find(kind) < 0 or not entry(kind).is_empty():
			continue
		var value: int = SimRead.int_at(d, "value", 1, MAX_VALUE, 0)
		var ride_id: int = SimRead.int_at(d, "ride", 1, 2147483647, 0)
		if value <= 0 or ride_id <= 0:
			continue
		var name: String = CommandInput.clean_text(SimRead.text_at(d, "name", "", 1024), MAX_NAME)
		var month: int = SimRead.int_at(d, "month", 0, MAX_VALUE, 0)
		var news: int = SimRead.int_at(d, "news", -1, MAX_VALUE, -1)
		entries.append({"kind": kind, "value": value, "ride": ride_id, "name": name, "month": month, "news": news})
	_sort()
