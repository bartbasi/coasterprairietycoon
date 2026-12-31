# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorStartTab
extends RefCounted
## The "Start" tab of a ride or stall panel, shown only while a scenario is
## being made (step 2): how it starts when a player opens the park. A ride
## starts open, closed, broken down or not tested yet (tracked rides), at an
## age and a condition, and at its own price or a share of the fair price. A
## stall has the price only. The commands are the editor's; the panel runs them.

const AGES: PackedInt32Array = [0, 6, 12, 24, 36, 60, 120, 240, 600, 1200]
const CONDITIONS: PackedInt32Array = [0, 10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
const PRICES: PackedInt32Array = [0, 25, 50, 75, 100, 125, 150, 200, 300, 500]
## Guests in the park when it opens, and the share of them that start lost.
const GUEST_COUNTS: PackedInt32Array = [0, 10, 25, 50, 100, 200, 400, 800, 1200, 2000]
const LOST_SHARES: PackedInt32Array = [0, 10, 25, 50, 75, 100]
const STATES: Array[Array] = [["open", "Open"], ["closed", "Closed"], ["broken", "Broken down"], ["untested", "Not tested yet"]]


static func wanted(park: Park) -> bool:
	return park != null and ScenarioEditor.is_session(park)


static func age_words(months: int) -> String:
	if months <= 0:
		return "New"
	if months < 12:
		return "%d months" % months
	var years: int = months / 12
	return "%d year%s" % [years, "" if years == 1 else "s"]


static func price_words(percent: int) -> String:
	return "Its own price" if percent <= 0 else "%d%% of fair" % percent


static func build_ride(panel: UiInfoPanel, page: VBoxContainer, ride: Ride) -> void:
	var s: Dictionary = panel.park.scenario.draft.ride_settings(ride.id)
	page.add_child(UiKit.label("How this ride is when the park opens.", 13.0, UiPal.SOFT))
	var options: Array = []
	for st: Array in STATES:
		if st[0] == "untested" and ride.track == null:
			continue
		options.append({"id": st[0], "name": st[1]})
	UiEditorPage.labelled(page, "State", "", UiEditorPage.chips(options, str(s["state"]), func(id: String) -> void:
		panel.run(ScenarioEditArea.ride(ride.id, "state", id))))
	UiEditorPage.labelled(page, "Age", "", UiEditorPage.ladder(AGES, int(s["age_months"]), age_words, func(v: int) -> void:
		panel.run(ScenarioEditArea.ride(ride.id, "age_months", v))))
	UiEditorPage.labelled(page, "Condition", "100% is as good as new.", UiEditorPage.ladder(CONDITIONS, int(s["condition"]), func(v: int) -> String: return "%d%%" % v, func(v: int) -> void:
		panel.run(ScenarioEditArea.ride(ride.id, "condition", v))))
	UiEditorPage.labelled(page, "Starting price", "A share of what guests think is fair, or the price set on the Operation page.", UiEditorPage.ladder(PRICES, int(s["price_factor"]), price_words, func(v: int) -> void:
		panel.run(ScenarioEditArea.ride(ride.id, "price_factor", v))))


static func build_stall(panel: UiInfoPanel, page: VBoxContainer, stall_id: int) -> void:
	page.add_child(UiKit.label("How this stall is when the park opens.", 13.0, UiPal.SOFT))
	UiEditorPage.labelled(page, "Starting price", "", UiEditorPage.ladder(PRICES, panel.park.scenario.draft.stall_factor(stall_id), price_words, func(v: int) -> void:
		panel.run(ScenarioEditArea.stall(stall_id, v))))


static func guests_words(count: int) -> String:
	if count <= 0:
		return "No guests"
	return "1 guest" if count == 1 else "%d guests" % count


static func lost_words(percent: int) -> String:
	return "None start lost" if percent <= 0 else "%d%% start lost" % percent


## The guests at the start block of the Park start sheet: a count and the share
## that start lost. Each change sends one command (ScenarioEditArea.guests) through
## send, which runs it and returns true when it worked. The seed stays as it
## is. The share is off while there are no guests.
static func build_guests(box: VBoxContainer, park: Park, send: Callable) -> void:
	box.add_child(UiKit.label("Guests at the start", 15.0, UiPal.INK, true))
	box.add_child(UiKit.label("How many guests are in the park when it opens. Lost guests start without knowing the way.", 13.0, UiPal.SOFT))
	var draft: ScenarioDraft = park.scenario.draft
	var lost: UiStepper = UiEditorPage.ladder(LOST_SHARES, draft.guest_lost, lost_words, func(share: int) -> void:
		var now: ScenarioDraft = park.scenario.draft
		send.call(ScenarioEditArea.guests(now.guest_count, share, now.guest_seed)))
	var count: UiStepper = UiEditorPage.ladder(GUEST_COUNTS, draft.guest_count, guests_words, func(total: int) -> void:
		var now: ScenarioDraft = park.scenario.draft
		send.call(ScenarioEditArea.guests(total, now.guest_lost, now.guest_seed))
		lost.set_enabled(park.scenario.draft.guest_count > 0))
	lost.set_enabled(draft.guest_count > 0)
	box.add_child(count)
	box.add_child(lost)
