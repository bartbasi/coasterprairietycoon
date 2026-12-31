# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiInfoPage
extends UiPage
## Info (playbook 6.2): one short guide, opened only when tapped, always at
## the top. The wording is docs/design/HOW_TO_PLAY.md, copied here because
## docs/ is not exported. Every section starts folded and only one is open
## at a time, so a long guide stays short. The four "Stuck?" questions come
## first, because that is why most players open it.

const SECTIONS: Array[Dictionary] = [
	{"title": "Stuck? Nobody rides my ride", "icon": "help", "text": [
		"Tap the ride. Its panel says why guests ride it or skip it, in their own words, with a fix where there is one.",
		"\"No way in\" or \"no way out\": the queue or the exit path does not reach a path. Tap \"Connect for me\" in the ride panel and the game lays one.",
		"\"Its path doesn't reach the park gate\": join that path to the paths guests walk on.",
		"A coaster has to pass a test before guests get on. Tap Test.",
		"\"Too expensive for 6 in 10\": lower the price. The panel suggests one.",
		"\"Too intense\" or \"would make them feel sick\": most guests want something gentler. Build a calmer ride too, or tone this one down.",
		"\"Few guests know it\": guests only see rides near them. Put rides by busy paths, or build an information kiosk, which sells park maps."]},
	{"title": "Stuck? Guests are unhappy", "icon": "help", "text": [
		"Tap a guest to read their thoughts. The guest list shows what most guests think.",
		"Hungry or thirsty: build food and drink stalls where guests walk.",
		"They need restrooms, and benches when they walk far.",
		"Litter and full bins upset them. Put bins by the stalls and hire a handyman.",
		"Crowded paths: widen the busy spots or give guests a second way round.",
		"Long waits: build more rides. A queue screen helps guests wait longer.",
		"Rain sends guests off open-air rides. Covered rides still fill, and the information kiosk sells umbrellas."]},
	{"title": "Stuck? I lose money", "icon": "help", "text": [
		"Tap your cash to see where money comes from and where it goes, month by month.",
		"Rides, stalls and staff cost money every month. Close or remove what earns little.",
		"Research costs money each month too. Lower it on the Research page when cash is short.",
		"A ride or item priced too high sells less. A ride priced at nothing earns nothing, unless guests pay at the gate.",
		"Short of cash? Take a loan on the Finance page, and pay it back when the park earns.",
		"More guests bring more money. A new ride draws extra guests for its first few months."]},
	{"title": "Stuck? My coaster won't close", "icon": "help", "text": [
		"Build a few pieces, then tap Finish it for me, the wide button above the arrows. The game shows the simplest way home. {finish_others}",
		"\"No way back yet\": turn toward the station first, then try again.",
		"An orange warning while you place the station means the track could never come back in there. It says what is in the way. Clear it, or move the station.",
		"The train stops on the first climb: put a chain lift on that hill.",
		"A failed test says what went wrong and what to change. Or pick Park engineer, who fixes the track for a small fee."]},
	{"title": "Moving around", "icon": "locate", "text": [
		"Drag with one finger to move. Pinch to zoom. Twist two fingers to turn the view.",
		"With a mouse: drag with the right button, use the wheel to zoom. Comma and period turn the view.",
		"Pause, 1x, 2x and 4x are at the top. You can build while paused.",
		"The Views button holds Look inside, Underground and the overlays."]},
	{"title": "Your first ride", "icon": "carousel", "text": [
		"Open Build and pick a ride. Place it beside a path.",
		"Place its entrance and exit, or tap \"Connect for me\" in the ride panel to have the queue and exit path laid for you.",
		"To draw a queue yourself, drag from the entrance to a path. A shaky finger still makes a straight line.",
		"Open the ride. Guests walk in, pay when they board, and ride."]},
	{"title": "Staff", "icon": "staff", "text": [
		"Handymen sweep, empty bins, mow grass and water flower beds.",
		"Mechanics inspect rides and fix breakdowns. Rides that break with no mechanic stay broken.",
		"Entertainers cheer guests up and help them wait in queues.",
		"Security guards stop vandals from breaking benches and lamps."]},
	{"title": "Build a coaster", "icon": "coaster", "text": [
		"Short of time? Open Build, Coasters, and tap Place on a card under Ready to ride. Tap Place again. The game joins it to the paths, tests it and opens it. Place and edit lets you change the track first.",
		"Or build your own. Pick a coaster in Build. \"Good first coasters\" are the easy ones.",
		"Place the station, then add pieces one at a time. Start with a chain lift up a hill, then a drop.",
		"Tap a curve button again to change its size. Tap Steep again for vertical, where the coaster allows it.",
		"Lean the turns, and use large curves where the train is fast.",
		"When you want the coaster finished, tap Finish it for me. {finish_pick}",
		"Run a test. It shows excitement, intensity and nausea, and tips on what to change.",
		"To change the track later, tap Edit track on the ride's panel. That works on ready made coasters too. It needs a new test after."]},
	{"title": "Paths and queues", "icon": "path", "text": [
		"Drag to lay a path. A tap lays one tile.",
		"Ground, Level, Up and Down set how the path climbs. Level makes bridges over low ground.",
		"Tap the style chip to pick one of 12 path looks. Long press a path to pick its look.",
		"Benches, bins and lamps go on the side of the path where your finger starts."]},
	{"title": "Walls, doors and roofs", "icon": "walls", "text": [
		"Pick a wall in Scenery and drag along the edges of the tiles. Tap an edge again to build the next level up, up to 4.",
		"Drag along walls that stand already to add a whole new storey.",
		"Walls never cut a path. Where a path goes through, use a door.",
		"Tap a wall with a door or window of the same set chosen, and it swaps in place.",
		"The fronts with the doors and windows face out. Turn flips a row.",
		"Drag a rectangle of roof over a house. A roof needs walls on both sides, at most 12 tiles apart.",
		"Look inside drops the walls and hides the roofs, so you can see in."]},
	{"title": "Colors", "icon": "colors", "text": [
		"Tap a ride, stall or wall, open its Look tab and tap Colors.",
		"Pick a part, then a color. Every color has a name and a brightness mark.",
		"Done keeps the colors. Cancel brings back the old ones.",
		"\"Use for all\" paints every one of that kind in your park."]},
	{"title": "Gardens and scenery", "icon": "garden", "text": [
		"Scenery near a ride makes it more exciting. Guests like a pretty park.",
		"Flower beds need water. A handyman waters beds within one tile of a path. Without water they wilt after about 12 days.",
		"Fill an area with one theme and the rides there count as themed."]},
	{"title": "Your goal", "icon": "flag", "text": [
		"The goal and the next step are at the top of the screen.",
		"The next step line says the most useful thing to do now. Tap its button to do it.",
		"Milestones are small steps. The goal has a deadline."]},
	{"title": "Tips", "icon": "star", "text": [
		"Keep paths short and simple. Guests can get lost in big squares of path.",
		"Put stalls where guests walk past them.",
		"Use 4x when you are waiting for money."]},
]

## Which section is open, -1 for none.
var open_index: int = -1
var _bodies: Array[VBoxContainer] = []
var _marks: Array[UiIconView] = []
var _heads: Array[PanelContainer] = []


func _init() -> void:
	super("Info")
	var intro: VBoxContainer = section("How to play")
	intro.add_child(UiKit.label("You run a theme park. Build rides, feed your guests, keep the park clean, and build coasters."))
	intro.add_child(UiKit.label("Tap a heading to open it.", 13.0, UiPal.SOFT))
	for i: int in SECTIONS.size():
		_add_section(i, SECTIONS[i])


## One folded section: a heading that is one big button, and the lines under it.
func _add_section(index: int, entry: Dictionary) -> void:
	var box: VBoxContainer = section("")
	var head: PanelContainer = PanelContainer.new()
	head.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var tap: UiButton = UiKit.button("", UiButton.Look.QUIET, &"", 48.0, 56.0)
	tap.name = &"Heading%d" % index
	tap.tooltip_text = str(entry["title"])
	tap.pressed.connect(toggle.bind(index))
	head.add_child(tap)
	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for edge: String in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, roundi(UiScale.dp(6.0)))
	head.add_child(margin)
	var row: HBoxContainer = UiKit.hbox(10.0)
	margin.add_child(row)
	var icon: UiIconView = UiIconView.new(StringName(entry["icon"]), 32.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var title: Label = UiKit.heading(str(entry["title"]))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	# A plus when folded and a minus when open, so the state is not a color.
	var mark: UiIconView = UiIconView.new(&"plus", 24.0)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mark)
	box.add_child(head)
	var lines: VBoxContainer = UiKit.vbox(8.0)
	lines.visible = false
	var styles: Array[int] = ToolText.finish_styles()
	for paragraph: String in entry["text"]:
		lines.add_child(UiKit.label(paragraph.replace("{finish_others}", ToolText.finish_others_words(styles)).replace("{finish_pick}", ToolText.finish_pick_words(styles))))
	box.add_child(lines)
	_bodies.append(lines)
	_marks.append(mark)
	_heads.append(head)


## Opens a section and folds the others. A tap on the open one folds it.
func toggle(index: int) -> void:
	open_index = -1 if open_index == index else index
	for i: int in _bodies.size():
		var open: bool = i == open_index
		_bodies[i].visible = open
		_marks[i].icon = &"minus" if open else &"plus"
	if open_index >= 0:
		_show_head.call_deferred(_heads[open_index])


func _show_head(head: Control) -> void:
	if is_instance_valid(head) and head.is_inside_tree():
		scroller.ensure_control_visible(head)
