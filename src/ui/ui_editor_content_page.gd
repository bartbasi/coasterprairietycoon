# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEditorContentPage
extends UiEditorPage
## Step 3 (DESIGN 4.3, UX 11.2): what the player can build. Each ride type,
## stall, scenery item and track feature is Available, Researchable or Not in
## this scenario. A group opens when tapped, so the page stays short. A
## researchable item shows its place in the research order with Earlier and
## Later, which stand in for dragging a handle.

const STATES: Array[Array] = [["available", "Available"], ["research", "Research"], ["none", "Not here"]]

## Groups in order: name, the ids in it.
var groups: Array[Dictionary] = []
var _open: Dictionary[String, bool] = {}
var _boxes: Dictionary[String, VBoxContainer] = {}
var _heads: Dictionary[String, UiButton] = {}


func _init(session: Park = null, tool_host: ToolHost = null) -> void:
	super("Content", session, tool_host)
	column.add_child(UiKit.label("Available: the player can build it from the start. Research: it unlocks through research, in the order shown. Not here: it never appears.", 14.0, UiPal.SOFT))
	_make_groups()
	var all: UiButton = UiKit.button("Everything available", UiButton.Look.NORMAL, &"check", 220.0, 48.0)
	all.pressed.connect(_everything)
	column.add_child(all)
	for g: Dictionary in groups:
		_add_group(g)


## The names a group shows and its ids, from the park's definitions.
func _make_groups() -> void:
	var defs: DefLibrary = park.defs
	var coasters: PackedStringArray = PackedStringArray()
	var rides: PackedStringArray = PackedStringArray()
	var stalls: PackedStringArray = PackedStringArray()
	var scenery: PackedStringArray = PackedStringArray()
	var features: PackedStringArray = PackedStringArray()
	for id: String in ScenarioEditor.content_ids(defs):
		if defs.rides.has(id):
			if defs.rides[id].category == "coaster":
				coasters.append(id)
			else:
				rides.append(id)
		elif defs.stalls.has(id):
			stalls.append(id)
		elif defs.scenery.has(id):
			scenery.append(id)
		else:
			features.append(id)
	groups = [
		{"name": "Coasters", "ids": coasters}, {"name": "Other rides", "ids": rides},
		{"name": "Stalls, shops and facilities", "ids": stalls}, {"name": "Scenery and path items", "ids": scenery},
		{"name": "Track features", "ids": features},
	]


func name_of(id: String) -> String:
	var defs: DefLibrary = park.defs
	if defs.rides.has(id):
		return defs.rides[id].name
	if defs.stalls.has(id):
		return defs.stalls[id].name
	if defs.scenery.has(id):
		return defs.scenery[id].name
	return TrackBuilder.family_name(id)


func _add_group(g: Dictionary) -> void:
	var title: String = str(g["name"])
	var ids: PackedStringArray = g["ids"]
	if ids.is_empty():
		return
	var card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0)
	var box: VBoxContainer = UiKit.vbox(6.0)
	card.add_child(box)
	var head: UiButton = UiKit.button("%s (%d)" % [title, ids.size()], UiButton.Look.NORMAL, &"", 240.0, 56.0)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.pressed.connect(_toggle.bind(title))
	box.add_child(head)
	var rows: VBoxContainer = UiKit.vbox(8.0)
	rows.visible = false
	box.add_child(rows)
	_boxes[title] = rows
	_heads[title] = head
	column.add_child(card)


func _toggle(title: String) -> void:
	var rows: VBoxContainer = _boxes[title]
	_open[title] = not bool(_open.get(title, false))
	rows.visible = _open[title]
	if rows.visible and rows.get_child_count() == 0:
		_fill(title)
	_heads[title].active = rows.visible


func _ids_of(title: String) -> PackedStringArray:
	for g: Dictionary in groups:
		if g["name"] == title:
			return g["ids"]
	return PackedStringArray()


func _fill(title: String) -> void:
	var rows: VBoxContainer = _boxes[title]
	UiKit.clear(rows)
	var bulk: HFlowContainer = HFlowContainer.new()
	bulk.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	bulk.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(8.0)))
	for s: Array in STATES:
		var all: UiButton = UiKit.button("All: %s" % s[1], UiButton.Look.QUIET, &"", 120.0, 48.0)
		all.pressed.connect(_set_all.bind(title, str(s[0])))
		bulk.add_child(all)
	rows.add_child(bulk)
	for id: String in _ids_of(title):
		rows.add_child(_row(id))


func _set_all(title: String, state: String) -> void:
	for id: String in _ids_of(title):
		send(ScenarioEditArea.content(id, state))
	_fill(title)


func _everything() -> void:
	for g: Dictionary in groups:
		for id: String in g["ids"]:
			if park.scenario.draft.content_state(id) != "available":
				send(ScenarioEditArea.content(id, "available"))
		if _boxes.has(str(g["name"])) and _boxes[str(g["name"])].visible:
			_fill(str(g["name"]))


func _row(id: String) -> Control:
	var d: ScenarioDraft = park.scenario.draft
	var state: String = d.content_state(id)
	var box: VBoxContainer = UiKit.vbox(2.0)
	box.add_child(UiKit.label(name_of(id), 14.0, UiPal.INK, true))
	var line: HFlowContainer = HFlowContainer.new()
	line.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	line.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	for s: Array in STATES:
		var chip: UiButton = UiKit.button(str(s[1]), UiButton.Look.CHIP, &"", 88.0, 48.0)
		chip.active = state == s[0]
		chip.pressed.connect(_set_state.bind(id, str(s[0])))
		line.add_child(chip)
	if state == "research":
		var place: int = d.research.find(id)
		var earlier: UiButton = UiKit.button("Earlier", UiButton.Look.NORMAL, &"up", 96.0, 48.0)
		earlier.inline = true
		earlier.disabled = place <= 0
		earlier.reason = "It is first already."
		earlier.pressed.connect(_move.bind(id, -1))
		line.add_child(earlier)
		var later: UiButton = UiKit.button("Later", UiButton.Look.NORMAL, &"down", 96.0, 48.0)
		later.inline = true
		later.disabled = place >= d.research.size() - 1
		later.reason = "It is last already."
		later.pressed.connect(_move.bind(id, 1))
		line.add_child(later)
		line.add_child(UiKit.label("Research number %d" % (place + 1), 13.0, UiPal.SOFT))
	box.add_child(line)
	return box


func _group_of(id: String) -> String:
	for g: Dictionary in groups:
		if (g["ids"] as PackedStringArray).has(id):
			return str(g["name"])
	return ""


func _set_state(id: String, state: String) -> void:
	if send(ScenarioEditArea.content(id, state)):
		_fill(_group_of(id))


func _move(id: String, by: int) -> void:
	var place: int = park.scenario.draft.research.find(id)
	if place < 0:
		return
	if send(ScenarioEditArea.content(id, "research", maxi(0, place + by))):
		_fill(_group_of(id))
