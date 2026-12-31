# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiReadyCards
extends RefCounted
## The ready made coasters in the Build menu (UX 4.2): whole coasters from the
## built-in designs, each on a big card with a picture, its name, one plain
## line (calm, medium or wild, and how many guests it suits), its size and its
## price, and one big button, Place. The first few sit at the top of the
## Coasters chip under "Ready to ride", with a way to see all of them. The
## full list has a card for everything, and what this park can't build yet
## comes last with the reason in words.

## Cards in the strip at the top of the Coasters chip.
const STRIP: int = 4
## Narrowest a big card goes, in dp. A short screen uses wide cards instead.
const CARD_MIN_DP: float = 190.0
const WIDE_MIN_DP: float = 340.0
const GAP_DP: float = 10.0
## What the cards do, said once under the heading.
const HOW: String = "Tap Place, move it if you like, then tap Place again. The game joins it to the paths, tests it and opens it. You can change any of them later."
## The picture on a card, in dp. Its shape is the one of the 3D picture.
const PICTURE_W_DP: float = 160.0
const PICTURE_H_DP: float = 110.0


## The rows of the ready made coasters (built-in designs) of a list of design
## rows, as UiDesignWords.ready_sorted puts them.
static func ready_rows(rows: Array[Dictionary]) -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	for row: Dictionary in rows:
		if bool(row.get("built_in", false)):
			own.append(row)
	return UiDesignWords.ready_sorted(own)


## The rows of the player's own designs.
static func own_rows(rows: Array[Dictionary]) -> Array[Dictionary]:
	var own: Array[Dictionary] = []
	for row: Dictionary in rows:
		if not bool(row.get("built_in", false)):
			own.append(row)
	return own


## The rows this park can build now.
static func buildable(rows: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Dictionary in rows:
		if str(row.get("why", "")).is_empty():
			out.append(row)
	return out


## How many ready made coasters of each ride type this park can build, by
## the type's id.
static func counts(rows: Array[Dictionary]) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for row: Dictionary in rows:
		if bool(row.get("built_in", false)) and str(row.get("why", "")).is_empty():
			var id: String = (row["design"] as TrackDesign).ride
			out[id] = int(out.get(id, 0)) + 1
	return out


## How many columns of big cards fit in avail_px.
static func columns(avail_px: float, wide: bool) -> int:
	var each: float = UiScale.dp(WIDE_MIN_DP if wide else CARD_MIN_DP) * maxf(1.0, UiScale.text_scale * 0.9)
	var gap: float = UiScale.dp(GAP_DP)
	return clampi(int(floorf((avail_px + gap) / (each + gap))), 1, 4)


## The strip at the top of the Coasters chip: a heading, one hint line, the
## first cards and a button for the whole list. Null when this park can build
## none. place is called with the row's slot, see_all with no argument.
## With defer, only the first card is made now and the others are put in
## later as {"grid", "row", "wide"}, for the caller to add a few a frame (a card
## is a heavy one to make and to lay out).
static func strip(rows: Array[Dictionary], total: int, avail_px: float, wide: bool, place: Callable, see_all: Callable, later: Array[Dictionary] = [], defer: bool = false) -> VBoxContainer:
	var can: Array[Dictionary] = buildable(rows)
	if can.is_empty():
		return null
	var box: VBoxContainer = UiKit.vbox(6.0)
	box.name = &"ReadyStrip"
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head: VBoxContainer = UiKit.vbox(0.0)
	head.add_child(UiKit.label("Ready to ride", 16.0, UiPal.INK, true))
	head.add_child(UiKit.label(HOW, 12.0, UiPal.SOFT))
	box.add_child(head)
	var grid: GridContainer = grid_of(columns(avail_px, wide))
	var made: int = 0
	for row: Dictionary in strip_picks(can):
		if defer and made >= 1:
			later.append({"grid": grid, "row": row, "wide": wide})
		else:
			grid.add_child(card(row, place, wide))
		made += 1
	box.add_child(grid)
	var all: UiButton = UiKit.button("See all %d ready made coasters" % total, UiButton.Look.NORMAL, &"coaster", 160.0, 48.0)
	all.name = &"SeeAllReady"
	# The row's whole width, and tall enough for two lines at a large text size.
	all.size_flags_horizontal = Control.SIZE_FILL
	all.custom_minimum_size.y = maxf(all.custom_minimum_size.y, UiFont.bold().get_height(UiScale.sp(14.0)) * 2.0 + UiScale.dp(22.0))
	all.pressed.connect(func() -> void: see_all.call())
	box.add_child(all)
	return box


## The cards of the strip: the two cheapest calm ones, the cheapest medium and
## the cheapest wild one this park can build and pay for. Where a kind is
## missing, the next cheapest of the rest fill up. When none can be paid for
## now, the cheapest of all. rows are the buildable ones, as ready_rows sorts them.
static func strip_picks(can: Array[Dictionary]) -> Array[Dictionary]:
	var pool: Array[Dictionary] = []
	for row: Dictionary in can:
		if bool(row.get("afford", true)):
			pool.append(row)
	if pool.is_empty():
		pool = can.duplicate()
	pool.sort_custom(_cheaper)
	var picks: Array[Dictionary] = []
	# Coasters that count for the goal lead the strip.
	for row: Dictionary in pool:
		if bool(row.get("goal", false)) and picks.size() < STRIP:
			picks.append(row)
	if picks.size() >= STRIP:
		return picks
	for kind: Array in [["Calm", 2], ["Medium", 1], ["Wild", 1]]:
		var taken: int = 0
		for row: Dictionary in pool:
			if taken < int(kind[1]) and str(row.get("heat", "")) == str(kind[0]) and not picks.has(row) and picks.size() < STRIP:
				picks.append(row)
				taken += 1
	var rest: Array[Dictionary] = []
	for row: Dictionary in pool:
		if not picks.has(row):
			rest.append(row)
	while picks.size() < STRIP and not rest.is_empty():
		picks.append(rest.pop_front())
	return picks


static func _cheaper(a: Dictionary, b: Dictionary) -> bool:
	var ca: int = (a["design"] as TrackDesign).flat_cost
	var cb: int = (b["design"] as TrackDesign).flat_cost
	return ca < cb if ca != cb else str(a["slot"]) < str(b["slot"])


static func grid_of(count: int) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = count
	grid.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(GAP_DP)))
	grid.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(GAP_DP)))
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return grid


## One card. wide puts the picture on the left and the words on the right (a
## short screen); else the picture is on top. A row this park can't build has
## its button off and the reason in words under the line.
static func card(row: Dictionary, place: Callable, wide: bool = false) -> PanelContainer:
	var design: TrackDesign = row["design"]
	var why: String = str(row["why"])
	var box_card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 16.0, false)
	box_card.set_meta(&"slot", str(row["slot"]))
	box_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box_card.tooltip_text = "%s. %s" % [design.name, UiDesignWords.ratings(design)]
	var frame: BoxContainer = UiKit.hbox(10.0) if wide else UiKit.vbox(6.0)
	box_card.add_child(frame)
	var picture: UiDesignPicture = UiDesignPicture.new(design, PICTURE_W_DP, PICTURE_H_DP)
	picture.size_flags_horizontal = Control.SIZE_FILL if wide else Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if bool(row.get("goal", false)):
		picture.add_child(UiKit.goal_tag())
	frame.add_child(picture)
	var text: VBoxContainer = UiKit.vbox(2.0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(text)
	var title: Label = UiKit.label(design.name, 16.0, UiPal.INK, true)
	title.name = &"ReadyName"
	text.add_child(title)
	# The type and the excitement are one line of words, so the card is no taller
	# where they fit, and they wrap where they do not.
	var shine: String = UiDesignWords.excitement_short(design)
	var kind: Label = UiKit.label("%s. %s" % [str(row["type"]), shine] if not shine.is_empty() else str(row["type"]), 12.0, UiPal.INK)
	kind.name = &"ReadyType"
	text.add_child(kind)
	var heat: String = str(row.get("heat", UiDesignWords.heat(design)))
	var line: HBoxContainer = UiKit.hbox(4.0)
	line.name = &"HeatMark"
	if UiCoasterCards.HEAT_ICONS.has(heat):
		line.add_child(UiIconView.new(UiCoasterCards.HEAT_ICONS[heat], 18.0))
	var said: Label = UiKit.label(UiDesignWords.ready_line(design), 13.0, UiPal.INK, true)
	said.name = &"ReadyLine"
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(said)
	text.add_child(line)
	var facts: Label = UiKit.label("%s. %s." % [DesignTool.tiles_words(design.box.size.x, design.box.size.y), UiDesignWords.price_short(design)], 12.0, UiPal.SOFT)
	facts.name = &"ReadyFacts"
	text.add_child(facts)
	if not why.is_empty():
		var reason: HBoxContainer = UiKit.hbox(4.0)
		reason.add_child(UiIconView.new(&"lock", 18.0))
		var words: Label = UiKit.label(why, 12.0, UiPal.INK, true)
		words.name = &"ReadyWhy"
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason.add_child(words)
		text.add_child(reason)
	var go: UiButton = UiKit.button("Place", UiButton.Look.PRIMARY, &"", 120.0, 56.0)
	go.name = &"ReadyPlace"
	go.font_sp = 16.0
	go.size_flags_vertical = Control.SIZE_SHRINK_END
	if not why.is_empty():
		go.label = "Not yet"
		go.look = UiButton.Look.NORMAL
		go.icon = &"lock"
		go.inline = true
		go.disabled = true
		go.reason = why
	var slot: String = str(row["slot"])
	go.pressed.connect(func() -> void: place.call(slot))
	var spacer: Control = UiKit.grow()
	text.add_child(spacer)
	text.add_child(go)
	# At large text the card is tall and the list opens on its top: the button
	# goes under the name, so it is on screen without scrolling.
	if UiScale.text_scale > 1.3:
		text.move_child(go, 1)
	return box_card
