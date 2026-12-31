# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
@warning_ignore_start("integer_division")
class_name UiGuestPanel
extends UiInfoPanel
## The guest panel (UX 8.4): what the guest is doing, needs as labeled bars,
## the last thoughts, money and the visit.

const NEEDS: Array[Array] = [
	["Hunger", "hunger", false], ["Thirst", "thirst", false], ["Restroom", "restroom", false],
	["Nausea", "nausea", false], ["Energy", "energy", true],
]

var _guest: Guest
var _doing: Label
var _mood: Dictionary
var _need_rows: Dictionary[String, Dictionary] = {}
var _thought_box: VBoxContainer
## "?" until the list is drawn once, so an empty list gets its line too.
var _thought_key: String = "?"
var _cash: Label
var _spent: Label
var _rides: Label
var _time: Label
var _items: Label
## The rides ridden, what they like, the voucher and a VIP's wishes. Drawn
## again only when the words change.
var _visit_box: VBoxContainer
var _visit_key: String = "?"
var _gone_note: Label
## The group line, a button: a tap goes to the next member. Hidden for a
## guest alone.
var group_button: UiButton
var _next_member: int = 0


func _init(guest_id: int = 0, shown_park: Park = null, tool_host: ToolHost = null) -> void:
	super("guest", guest_id, shown_park, tool_host, &"guests")
	_guest = park.guests.guest(guest_id) if park != null else null
	if _guest == null:
		return
	var overview: VBoxContainer = add_tab("Overview")
	_doing = UiKit.heading("")
	overview.add_child(_doing)
	add_follow(overview)
	_mood = bar_row(overview, "Mood")
	_gone_note = UiKit.label("", 13.0, UiPal.RED)
	overview.add_child(_gone_note)
	group_button = UiKit.button("", UiButton.Look.QUIET, &"guests", 200.0, 48.0)
	group_button.inline = true
	group_button.align_left = true
	group_button.visible = false
	group_button.pressed.connect(func() -> void:
		if _next_member != 0:
			request.emit("guest", _next_member))
	overview.add_child(group_button)
	overview.add_child(UiKit.divider())
	_thought_box = UiKit.vbox(6.0)
	overview.add_child(UiKit.label("Thinking", 14.0, UiPal.SOFT))
	overview.add_child(_thought_box)
	var needs: VBoxContainer = add_tab("Needs")
	for entry: Array in NEEDS:
		_need_rows[str(entry[1])] = bar_row(needs, str(entry[0]))
	needs.add_child(UiKit.label("A full bar is bad, except for energy.", 12.0, UiPal.SOFT))
	var visit: VBoxContainer = add_tab("Visit")
	_cash = value_row(visit, "Cash")
	_spent = value_row(visit, "Spent")
	_rides = value_row(visit, "Rides ridden")
	_time = value_row(visit, "In the park")
	_items = UiKit.label("", 13.0)
	visit.add_child(UiKit.label("Carrying", 14.0, UiPal.SOFT))
	visit.add_child(_items)
	_visit_box = UiKit.vbox(6.0)
	visit.add_child(_visit_box)
	refresh()


func gone() -> bool:
	return park == null or park.guests.guest(object_id) == null or not _guest.inside


func position_in_world() -> Vector3:
	return _guest.position_at(park.clock.tick) if _guest != null else Vector3.ZERO


func _doing_text(g: Guest) -> String:
	var target: String = ""
	if g.goal == Guest.Goal.RIDE:
		var r: Ride = park.rides.ride(g.goal_id)
		target = r.name if r != null else ""
	elif g.goal == Guest.Goal.STALL:
		var s: Stall = park.stalls.stall(g.goal_id)
		target = s.name if s != null else ""
	match g.state:
		Guest.State.ARRIVING, Guest.State.AT_GATE:
			return "Arriving"
		Guest.State.WANDERING:
			return "Looking around"
		Guest.State.WALKING:
			match g.goal:
				Guest.Goal.RIDE:
					return "Heading to %s" % target if not target.is_empty() else "Heading to a ride"
				Guest.Goal.STALL:
					return "Heading to %s" % target if not target.is_empty() else "Heading to a stall"
				Guest.Goal.BENCH:
					return "Looking for a seat"
				Guest.Goal.EXIT:
					return "Heading for the exit"
				Guest.Goal.FOUNTAIN:
					# It drinks while it stands at the fountain's tile.
					if g.route.is_empty() and g.node == g.goal_id / 4:
						return "Having a drink of water"
					return "Heading for a drink of water"
			return "Walking"
		Guest.State.QUEUING:
			return "In the line for %s" % target if not target.is_empty() else "In a line"
		Guest.State.RIDING:
			var ride: Ride = park.rides.ride(g.last_ride)
			return "On %s" % ride.name if ride != null else "On a ride"
		Guest.State.USING:
			return "At %s" % target if not target.is_empty() else "At a stall"
		Guest.State.SITTING:
			if _at_table(g):
				return "Eating at a table" if g.holding != "" else "Sitting at a table"
			return "Resting on a bench"
		Guest.State.SICK:
			return "Feeling sick"
		Guest.State.LEAVING:
			return "Leaving the park"
	return ""


## True when the guest sits at a table (a path item with the role "table").
func _at_table(g: Guest) -> bool:
	if g.goal != Guest.Goal.BENCH:
		return false
	var n: PathNode = park.world.paths.node(g.goal_id / 4)
	if n == null or n.items[g.goal_id % 4] == "":
		return false
	var def: SceneryDef = park.defs.scenery_item(n.items[g.goal_id % 4])
	return def != null and def.role == "table"


func refresh() -> void:
	if _guest == null:
		return
	if gone():
		_gone_note.text = "This guest has left the park."
		_gone_note.visible = true
		return
	var g: Guest = _guest
	title_label.text = g.name
	_doing.text = _doing_text(g)
	var happy: int = g.happiness
	(_mood["bar"] as UiBar).value = clampf(float(happy) / 1000000.0, 0.0, 1.0)
	(_mood["text"] as Label).text = _mood_word(happy)
	_gone_note.visible = false
	_show_group()
	for entry: Array in NEEDS:
		var key: String = str(entry[1])
		var value: int = int(g.get(key))
		var row: Dictionary = _need_rows[key]
		(row["bar"] as UiBar).value = clampf(float(value) / 1000000.0, 0.0, 1.0)
		(row["text"] as Label).text = UiText.need_word(key, value)
	_cash.text = UiKit.money(g.cash)
	_spent.text = UiKit.money(g.spent)
	var total: int = 0
	for count: int in g.rides_ridden.values():
		total += count
	_rides.text = str(total)
	_time.text = UiKit.duration((park.clock.tick - g.arrived_tick) / SimClock.TICKS_PER_SECOND)
	var held: PackedStringArray = g.items.duplicate()
	if not g.holding.is_empty():
		held.append(g.holding)
	_items.text = ", ".join(held) if not held.is_empty() else "Nothing"
	_show_visit(g)
	var key_text: String = ""
	for t: Dictionary in g.thoughts:
		key_text += "%s:%d;" % [str(t.get("id", "")), int(t.get("subject", 0))]
	if key_text != _thought_key:
		_thought_key = key_text
		UiKit.clear(_thought_box)
		if g.thoughts.is_empty():
			_thought_box.add_child(UiKit.label("Nothing on their mind right now.", 13.0, UiPal.SOFT))
		for t: Dictionary in g.thoughts:
			var id: String = str(t.get("id", ""))
			var mood: int = UiThoughtMood.of(id)
			var row2: HBoxContainer = UiKit.hbox(6.0)
			row2.add_child(UiIconView.new(UiThoughtMood.icon(mood), 22.0))
			row2.add_child(UiKit.label(park.guests.thought_text(park, t, g.id), 13.0))
			_thought_box.add_child(row2)


## What the Visit tab says below the numbers. Built again only when it changes.
func _show_visit(g: Guest) -> void:
	var ridden: Array[Array] = ridden_rows(park, g)
	var wishes: Array[Dictionary] = vip_wishes(park, g)
	var key: String = "%s|%s|%s|%s" % [str(ridden), likes_words(g), voucher_words(park, g), str(wishes)]
	if key == _visit_key:
		return
	_visit_key = key
	UiKit.clear(_visit_box)
	_visit_box.add_child(UiKit.divider())
	_visit_box.add_child(UiKit.label("Rides ridden", 14.0, UiPal.SOFT))
	if ridden.is_empty():
		_visit_box.add_child(UiKit.label("None yet.", 13.0))
	for row_data: Array in ridden:
		var row: HBoxContainer = UiKit.hbox(8.0)
		var name_label: Label = UiKit.label(str(row_data[0]), 13.0)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		row.add_child(UiKit.label("x%d" % int(row_data[1]), 13.0, UiPal.INK, true, false))
		_visit_box.add_child(row)
	_visit_box.add_child(UiKit.divider())
	_visit_box.add_child(UiKit.label("Likes", 14.0, UiPal.SOFT))
	_visit_box.add_child(UiKit.label(likes_words(g), 13.0))
	_visit_box.add_child(UiKit.label("Voucher", 14.0, UiPal.SOFT))
	_visit_box.add_child(UiKit.label(voucher_words(park, g), 13.0))
	if not wishes.is_empty():
		_visit_box.add_child(UiKit.divider())
		_visit_box.add_child(UiKit.label("The VIP's wishes", 14.0, UiPal.SOFT))
		for d: Dictionary in wishes:
			var state: Dictionary = UiShowWords.wish_state(str(d.get("state", "open")))
			var wish_row: HBoxContainer = UiKit.hbox(6.0)
			wish_row.add_child(UiIconView.new(state["icon"], 22.0))
			var wish: Label = UiKit.label("%s %s" % [UiShowWords.wish_text(park, d), str(state["word"])], 13.0)
			wish.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wish_row.add_child(wish)
			_visit_box.add_child(wish_row)


## The rides this guest rode, the most ridden first, as [name, count]. At most
## six, then one row that says how many more.
static func ridden_rows(park: Park, g: Guest) -> Array[Array]:
	var ids: Array[int] = []
	for id: int in g.rides_ridden.keys():
		ids.append(id)
	ids.sort_custom(func(a: int, b: int) -> bool:
		if g.rides_ridden[a] != g.rides_ridden[b]:
			return g.rides_ridden[a] > g.rides_ridden[b]
		return a < b)
	var out: Array[Array] = []
	for id: int in ids:
		if out.size() >= 6:
			break
		var ride: Ride = park.rides.ride(id)
		out.append([ride.name if ride != null else "A ride that is gone", g.rides_ridden[id]])
	if ids.size() > 6:
		var rest: int = 0
		for id: int in ids.slice(6):
			rest += g.rides_ridden[id]
		out.append(["%d more rides" % (ids.size() - 6), rest])
	return out


## How wild a ride this guest likes, and how well they take spinning.
static func likes_words(g: Guest) -> String:
	var thrill: PackedStringArray = ["low", "low to medium", "medium to high", "high"]
	var spin: PackedStringArray = ["Gets sick easily.", "Can take some spinning.", "Can take a lot of spinning.", "Hardly ever gets sick."]
	return "Likes %s intensity. %s" % [thrill[clampi(g.thrill_class, 0, 3)], spin[clampi(g.nausea_class, 0, 3)]]


## The voucher in words, "None" when the guest has none.
static func voucher_words(park: Park, g: Guest) -> String:
	if g.voucher == "":
		return "None."
	if g.voucher.begins_with("entry:"):
		return "Free entry."
	var ride_id: int = Marketing.voucher_ride(g.voucher)
	if ride_id != 0:
		var ride: Ride = park.rides.ride(ride_id)
		return "One free ride on %s." % ride.name if ride != null else "One free ride."
	var item: String = Marketing.voucher_item(g.voucher)
	if item != "":
		var def: StallDef = park.defs.stall(item) if park.defs != null else null
		return "A free %s." % (def.item_name if def != null and def.item_name != "" else "snack")
	return "None."


## The wishes of the VIP, when this guest is the VIP in the park now.
static func vip_wishes(park: Park, g: Guest) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if g.vip == 0 or park.vip.guest_id != g.id:
		return out
	for d: Dictionary in park.vip.demands:
		out.append(d)
	return out


## "With a family of 4", "With 2 friends", "With a partner", and "Waiting for
## the others" while the group is apart.
static func group_words(info: Dictionary) -> String:
	if info.is_empty():
		return ""
	var others: PackedInt32Array = info.get("others", PackedInt32Array())
	var line: String = ""
	match str(info.get("kind", "")):
		"family":
			line = "With a family of %d" % (others.size() + 1)
		"couple":
			line = "With a partner"
		_:
			line = "With %d friend%s" % [others.size(), "" if others.size() == 1 else "s"]
	if bool(info.get("waiting", false)):
		line += ". Waiting for the others"
	return line + "."


## The member after this one, in id order, wrapping round. 0 for a guest alone.
static func next_member(own_id: int, info: Dictionary) -> int:
	var all: Array[int] = [own_id]
	for id: int in info.get("others", PackedInt32Array()):
		all.append(id)
	all.sort()
	if all.size() < 2:
		return 0
	return all[(all.find(own_id) + 1) % all.size()]


func _show_group() -> void:
	var info: Dictionary = park.guests.group_info(object_id)
	group_button.visible = not info.is_empty()
	if info.is_empty():
		_next_member = 0
		return
	group_button.label = group_words(info)
	_next_member = next_member(object_id, info)


func _mood_word(happy: int) -> String:
	if happy >= 800000:
		return "Delighted"
	if happy >= 600000:
		return "Happy"
	if happy >= 400000:
		return "Fine"
	if happy >= 200000:
		return "Unhappy"
	return "Miserable"
