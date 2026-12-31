# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRideReasons
extends RefCounted
## The "why guests ride it or skip it" lines of the ride panel, in guest words
## with the cure where there is one. The facts come from counting every guest
## (GuestStore.why_not_start and why_not_add), which is costly, so it is counted
## in slices of 40 guests a call and the finished answer is shown. It is counted
## again when the answer is a few seconds old. While the first count runs the
## line says "Asking the guests". A guest store without the slice calls is
## asked in one go, at most every two seconds. At most three lines.
##
## A line may carry "price": the price in cents that cures it. The ride panel
## then offers a button that sets it.
##
## A test or another source may set `source` to a Callable(park: Park, ride:
## Ride) that returns an Array of Dictionary, each {"text": String, "good":
## bool}. It then replaces the guests' answer.

## How long an answer is kept, in milliseconds. Counting in slices renews
## after RENEW_MS, counting whole after KEEP_MS.
const KEEP_MS: int = 2000
const RENEW_MS: int = 4000
## A count starts again when the number of guests changed by more than this.
const RESTART_AFTER: int = 4
## Guests counted in one slice.
const SLICE: int = 40
const MAX_LINES: int = 3
## The step of the ticket price buttons, in cents.
const PRICE_STEP: int = 10

static var source: Callable = Callable()
## ride key -> {"at": msec, "lines": Array[Dictionary]}.
static var _kept: Dictionary = {}


## The reasons for one ride, in the order to show. Empty when there are none.
static func lines(park: Park, ride: Ride) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if park == null or ride == null:
		return out
	if source.is_valid():
		var raw: Variant = source.call(park, ride)
		if raw is Array:
			for item: Variant in raw as Array:
				if item is Dictionary and not str((item as Dictionary).get("text", "")).is_empty():
					out.append({"text": str((item as Dictionary)["text"]), "good": bool((item as Dictionary).get("good", false)), "price": int((item as Dictionary).get("price", -1))})
		return out
	var key: String = "%d:%d" % [park.get_instance_id(), ride.id]
	var now: int = Time.get_ticks_msec()
	var held: Dictionary = _kept.get(key, {})
	if park.guests.has_method("why_not_add"):
		return _sliced(park, ride, key, now, held)
	if not held.is_empty() and now - int(held["at"]) < KEEP_MS:
		out.assign(held["lines"])
		return out
	out = words(park, ride, park.guests.why_not(park, ride.id))
	_kept[key] = {"at": now, "lines": out.duplicate()}
	if _kept.size() > 64:
		_kept.clear()
	return out


## True while the guests of this ride are being counted.
static func counting(park: Park, ride: Ride) -> bool:
	if park == null or ride == null:
		return false
	var held: Dictionary = _kept.get("%d:%d" % [park.get_instance_id(), ride.id], {})
	return held.has("job")


## One slice of the count, then what there is to show: the last whole answer,
## or the quiet "Asking the guests" while the first one is not done.
static func _sliced(park: Park, ride: Ride, key: String, now: int, held: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	# A closed ride or an untested one has a plain answer: no count is needed.
	var begin: Dictionary = park.guests.call("why_not_start", park, ride.id)
	if not bool(begin.get("open", false)) or not bool(begin.get("tested", false)):
		_kept.erase(key)
		out.assign(words(park, ride, begin))
		return out
	if not held.has("job") and (held.is_empty() or now - int(held["at"]) >= RENEW_MS):
		var fresh: Dictionary = {"at": int(held.get("at", 0)), "lines": held.get("lines", []),
			"job": park.guests.call("why_not_start", park, ride.id), "from": 0, "n": park.guests.ids.size()}
		_kept[key] = fresh
		held = fresh
		if _kept.size() > 64:
			_kept.clear()
			_kept[key] = fresh
	# Guests leaving shift the slices: a count that began with a different number of guests starts again.
	if held.has("job") and absi(park.guests.ids.size() - int(held.get("n", 0))) > RESTART_AFTER:
		held["job"] = park.guests.call("why_not_start", park, ride.id)
		held["from"] = 0
		held["n"] = park.guests.ids.size()
	if held.has("job"):
		var total: int = park.guests.ids.size()
		var to: int = mini(int(held["from"]) + SLICE, total)
		park.guests.call("why_not_add", park, ride.id, held["job"], int(held["from"]), to)
		held["from"] = to
		if to >= total:
			held["lines"] = words(park, ride, held["job"])
			held["at"] = now
			held.erase("job")
			held.erase("from")
			held.erase("n")
	if held.has("lines") and not (held["lines"] as Array).is_empty() or held.has("at") and int(held["at"]) > 0:
		out.assign(held["lines"])
		return out
	if held.has("job"):
		out.append({"text": "Asking the guests", "good": false, "quiet": true})
	return out


## Forgets the kept answer for a ride, for example after its price changed.
static func forget(park: Park, ride: Ride) -> void:
	if park != null and ride != null:
		_kept.erase("%d:%d" % [park.get_instance_id(), ride.id])


## The price a player could set to win the guests back: the fair price rounded
## down to the step of the price buttons (10 cents). 0 when there is none: no
## fair price above zero, the ride is not dearer than that, or admission is by
## the gate.
static func cure_price(park: Park, ride: Ride) -> int:
	if park.finance.admission == "entrance":
		return 0
	var cure: int = park.rides.fair_price(park, ride) / PRICE_STEP * PRICE_STEP
	if cure <= 0 or cure >= ride.price:
		return 0
	return cure


## The lines for a why_not() answer. Pure: the same answer, the same lines.
static func words(park: Park, ride: Ride, why: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not bool(why.get("open", false)):
		out.append({"text": "It is closed, so nobody rides it.", "good": false})
		return out
	var total: int = int(why.get("total", 0))
	if total <= 0:
		return out
	if not bool(why.get("tested", true)):
		out.append({"text": "Not tested yet. Guests wait for a test.", "good": false})
		return out
	var found: Array[Dictionary] = []
	var tenths: Callable = func(key: String) -> int: return roundi(10.0 * float(int(why.get(key, 0))) / float(total))
	var dear: int = tenths.call("too_dear")
	if dear > 0:
		var cure: int = cure_price(park, ride)
		var line: Dictionary = {"n": dear, "text": "Too expensive for %d in 10.%s" % [dear, " Try %s." % UiKit.price(cure) if cure > 0 else ""], "good": false}
		if cure > 0:
			line["price"] = cure
		found.append(line)
	var intense: int = tenths.call("too_intense")
	if intense > 0:
		found.append({"n": intense, "text": "Too intense for %d in 10. Gentler rides suit them." % intense, "good": false})
	var sick: int = tenths.call("too_sickening")
	if sick > 0:
		found.append({"n": sick, "text": "Would make %d in 10 feel sick." % sick, "good": false})
	var lost: int = tenths.call("no_way")
	if lost > 0:
		found.append({"n": lost, "text": "%d in 10 cannot find a path to it. Join its queue to a path." % lost, "good": false})
	var unknown: int = tenths.call("unknown")
	if unknown > 0:
		found.append({"n": unknown, "text": "%d in 10 do not know it is here. A map from an info kiosk helps." % unknown, "good": false})
	var afraid: int = tenths.call("afraid")
	if afraid > 0:
		found.append({"n": afraid, "text": "%d in 10 are afraid since the crash." % afraid, "good": false})
	var wet: int = tenths.call("rain")
	if wet > 0:
		found.append({"n": wet, "text": "%d in 10 skip it in the rain." % wet, "good": false})
	# The biggest problems first, then the good news.
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["n"]) > int(b["n"]))
	var fits: int = tenths.call("fits")
	var room: int = MAX_LINES - (1 if fits > 0 else 0)
	for i: int in mini(room, found.size()):
		var kept: Dictionary = {"text": str(found[i]["text"]), "good": false}
		if found[i].has("price"):
			kept["price"] = int(found[i]["price"])
		out.append(kept)
	if fits > 0:
		out.append({"text": "%d in 10 would happily ride it." % fits, "good": true})
	return out
