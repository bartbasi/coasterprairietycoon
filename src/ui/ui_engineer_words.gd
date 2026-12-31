# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEngineerWords
extends RefCounted
## Every word the park engineer's buttons, lines and toasts say. Plain and
## short. No sentence says what its button says.

const ASK: String = "Park engineer"
const ASK_NOTE: String = "Fixes it so it passes."
const LOOKING: String = "The engineer is looking at it."
const MYSELF: String = "Fix it myself"
const MYSELF_NOTE: String = "Opens the builder where it went wrong."
const FIXED: String = "Fixed by the park engineer"
const NO_PLAN_FALLBACK: String = "The engineer found nothing to change."
const WILL: String = "The engineer will:"
## The line under the one tap repair when it is not the engineer's change: what it
## does, so the two paid buttons are not a coin toss.
static func repair_note(label: String) -> String:
	if label.begins_with("Make this climb"):
		return "Only puts the chain on this climb."
	if label.begins_with("Add brakes"):
		return "Only adds the brakes by the station."
	return "Makes this one change only."
## A ride that passed its test but few guests would ride: the same two choices.
const CALM_LEAD: String = "It runs safely, but it is too wild for most guests."
const CALM_NOTE: String = "Calms it so more guests ride it."
const CALM_MYSELF_NOTE: String = "Opens the builder at the roughest piece."
const CALM_MYSELF: String = "Look for the roughest piece and ease it."
const STALE: String = "The track or your money changed. The engineer looks again."


## The engineer's button once the plan is known: "Have the engineer fix it,
## $420". Without money in the park there is no price.
static func fix_label(park: Park, cost: int) -> String:
	# A swap can come out cheaper than it was built: no price then, and the
	# line under the button says what comes back.
	if park != null and park.finance.enabled and cost > 0:
		return "Have the engineer fix it, %s" % UiKit.money(cost)
	return "Have the engineer fix it"


## How the ride will rate after the engineer's change, in one line, from
## plan["after"] ({"excitement", "intensity", "nausea" in hundredths as on the
## pass card, "suits" in percent). {"text", "warn"}; text is "" when the plan has
## no "after". The warning is for a ride the card would call too wild: the
## same limits as the pass card (UiTestCard.nobody_rides' NOBODY_PERCENT and
## its verdict words).
static func after_line(after: Dictionary, def: RideDef = null, now: int = -1, goal: int = 0) -> Dictionary:
	if after.is_empty():
		return {"text": "", "warn": false}
	# A ride that is to be calmed says how many guests it suits now and after.
	if now >= 0 and int(after.get("suits", -1)) >= 0:
		return {"text": "Suits %d%% of guests now, about %d%% after." % [now, int(after["suits"])], "warn": false}
	var excitement: int = int(after.get("excitement", 0))
	var intensity: int = int(after.get("intensity", 0))
	var suits: int = int(after.get("suits", -1))
	var suits_text: String = "Suits about %d%% of guests." % suits if suits >= 0 else ""
	if suits >= 0 and suits < UiTestCard.NOBODY_PERCENT:
		var how: String = "too wild for most guests"
		if intensity > UiTestCard.NO_GUEST:
			how = "too intense for any guest"
		elif intensity > UiTestCard.DAREDEVILS:
			how = "only for daredevils"
		return {"text": ("It will pass, but it is %s. %s" % [how, suits_text]).strip_edges(), "warn": true}
	var against: String = ", the goal needs %.1f" % (float(goal) / 100.0) if goal > excitement else ""
	return {"text": ("Then: Excitement %.1f%s. %s" % [float(excitement) / 100.0, against, suits_text]).strip_edges(), "warn": false}


## The line under the engineer's button when the plan pays out, never with a
## minus sign. "" when it costs something.
static func refund_line(park: Park, cost: int) -> String:
	if park == null or not park.finance.enabled or cost >= 0:
		return ""
	return "You get %s back." % UiKit.money(-cost)


## The line under a grey engineer button when the cash is short.
static func poor(park: Park, cost: int) -> String:
	return "It costs %s. You need %s more." % [UiKit.money(cost), UiKit.money(maxi(cost - park.finance.cash, 0))]


## The toast after the engineer's work: what was done, what it cost.
static func done(park: Park, lines: PackedStringArray, cost: int) -> String:
	var what: String = ""
	if not lines.is_empty():
		what = lines[0].trim_suffix(".") + "."
		# The last line of a long plan says how many more there are.
		var more: int = lines.size() - 1
		var tail: int = more_in(lines[lines.size() - 1])
		if tail > 0 and lines.size() > 1:
			more = lines.size() - 2 + tail
		if more > 0:
			what += " And %d more." % more
		what += " "
	var price: String = ""
	if park != null and park.finance.enabled:
		if cost > 0:
			price = "It cost %s. " % UiKit.money(cost)
		elif cost < 0:
			price = "You got %s back. " % UiKit.money(-cost)
	return "The engineer is done. %s%sTesting again." % [what, price]


## The last line of a plan with more than four changes.
static func more_line(count: int) -> String:
	return "And %d more." % count


## N of a more_line, or 0 for any other line.
static func more_in(line: String) -> int:
	if not line.begins_with("And ") or not line.ends_with(" more."):
		return 0
	return line.trim_prefix("And ").trim_suffix(" more.").to_int()


const UNDO: String = "Undo the fix"
const UNDO_DONE: String = "The track is back as it was. Test it again."
const UNDO_GONE: String = "The fix can't be undone as one step any more."

## What the Undo the fix button does with the money, before the press, read from
## the undo itself. Today it gives back every cent, the fee too, like any undo.
static func undo_note(park: Park, fix: Dictionary) -> String:
	var text: String = "Puts the track back as it was."
	if park == null or not park.finance.enabled:
		return text
	var fee: int = int(fix.get("fee", 0))
	var fee_back: int = int(fix.get("fee_back", 0))
	var parts: int = int(fix.get("parts", 0))
	var back: int = parts + fee_back
	if back > 0:
		text += " You get %s back." % UiKit.money(back)
	elif back < 0:
		text += " It costs %s." % UiKit.money(-back)
	if fee > fee_back:
		text += " The %s fee stays paid." % UiKit.money(fee - fee_back)
	return text


## The reason on the "Fix it myself" toast: the first sentence of the test's
## words, with no advice that the engineer or a button already gives.
static func myself_line(ride: Ride) -> String:
	if ride == null or ride.test_fail.is_empty():
		return "Look for where the train came to grief."
	var first: String = ride.test_fail.get_slice(". ", 0).strip_edges()
	return first if first.ends_with(".") else first + "."
