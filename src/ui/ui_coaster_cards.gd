# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCoasterCards
extends RefCounted
## The pick a coaster list (UX 4.2): one card for each coaster type with a
## picture, a line of character, the usual ratings in words, the price per
## meter and the height limit, in groups that put good first choices on top.
## A locked type says what unlocks it. Entries come from UiCatalog.

## Narrowest a card goes, in dp, before the list drops to one column.
const CARD_MIN_DP: float = 340.0
const COLUMN_GAP_DP: float = 10.0


## The cards of a list that still wait their turn. The sheet builds a few a
## frame (a card is about 15 nodes, and 38 of them in one frame is a stall), the
## ones on screen first. Each job is {"id": the type's id or "", "card": bool,
## "do": Callable}. A heading is a job without a card, so it comes with its first card.
class Plan:
	extends RefCounted
	## Cards built at once when the list is filled: about what is on screen, or
	## -1 for two rows. 0 when something above them fills the screen.
	var first: int = -1
	var jobs: Array[Dictionary] = []
	## Called when a fill adds jobs, so the sheet starts building them.
	var wake: Callable = Callable()

	## Parts made for a job that has not run: freed when the jobs are dropped.
	var owned: Array[Node] = []

	func waiting() -> bool:
		return not jobs.is_empty()

	## Drops the jobs that never ran, and frees what was made for them. Nothing
	## made for a job that was dropped stays behind.
	func drop() -> void:
		jobs.clear()
		for node: Node in owned:
			if is_instance_valid(node) and node.get_parent() == null:
				node.free()
		owned.clear()

	## Runs jobs until count cards are in. A heading in front goes with them.
	func run_cards(count: int) -> void:
		var made: int = 0
		while not jobs.is_empty() and made < count:
			var job: Dictionary = jobs.pop_front()
			(job["do"] as Callable).call()
			if bool(job["card"]):
				made += 1

	## Runs jobs for about budget_us microseconds, at least one card and at
	## most most cards.
	func run_timed(budget_us: int, most: int) -> void:
		var begin: int = Time.get_ticks_usec()
		var made: int = 0
		while not jobs.is_empty() and made < most:
			var job: Dictionary = jobs.pop_front()
			(job["do"] as Callable).call()
			if bool(job["card"]):
				made += 1
				if Time.get_ticks_usec() - begin >= budget_us:
					break

	## Runs the jobs up to and with the card of this type. False when none is waiting.
	func run_until(id: String) -> bool:
		var found: bool = false
		for job: Dictionary in jobs:
			if str(job["id"]) == id and bool(job["card"]):
				found = true
				break
		if not found:
			return false
		while not jobs.is_empty():
			var job2: Dictionary = jobs.pop_front()
			(job2["do"] as Callable).call()
			if str(job2["id"]) == id and bool(job2["card"]):
				break
		return true

	func run_all() -> void:
		while not jobs.is_empty():
			var job: Dictionary = jobs.pop_front()
			(job["do"] as Callable).call()


## The list as one column of headed groups. avail_px is the room in pixels.
## picked is called with the entry when its New track button is tapped.
## extra is a card for the empty place beside a lone coaster (or null).
## top goes above everything (the ready made coasters), with a heading of the
## own over the types. ready counts the ready made coasters of each type, by
## the type's id: a type with some has a second button, Ready made (n), which
## calls open_ready with the type's id.
static func build(entries: Array[Dictionary], avail_px: float, picked: Callable, extra: Control = null, top: Control = null, ready: Dictionary[String, int] = {}, open_ready: Callable = Callable(), plan: Plan = null) -> VBoxContainer:
	var outer: VBoxContainer = UiKit.vbox(10.0)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var body: VBoxContainer = UiKit.vbox(10.0)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The ready made coasters above fill the screen: the cards come a frame later.
	if plan != null:
		plan.first = 0 if top != null else -1
	if top != null:
		outer.add_child(top)
		var own: VBoxContainer = UiKit.vbox(0.0)
		own.name = &"BuildYourOwn"
		own.add_child(UiKit.label("Build your own", 16.0, UiPal.INK, true))
		own.add_child(UiKit.label("Pick a coaster type, then lay the track piece by piece.", 12.0, UiPal.SOFT))
		outer.add_child(own)
	if entries.size() > SEARCH_ABOVE:
		outer.add_child(_tools(entries, avail_px, picked, extra, body, ready, open_ready, plan))
	outer.add_child(body)
	fill(body, entries, avail_px, picked, extra, false, ready, open_ready, plan)
	return outer


## With more types than this the list has a search box and the Calm, Medium
## and Wild filter, the same words the ride list uses.
const SEARCH_ABOVE: int = 12
const HEATS: PackedStringArray = ["All", "Calm", "Medium", "Wild"]
## The sign each heat wears on a card: a word and a picture, not only a color.
const HEAT_ICONS: Dictionary[String, StringName] = {"Calm": &"gentle", "Medium": &"thrill", "Wild": &"storm"}


## The entries a search and a heat keep. words is lower case, heat "" for all.
static func filtered(entries: Array[Dictionary], words: String, heat: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in entries:
		if not heat.is_empty() and str(entry.get("heat", "")) != heat:
			continue
		if not words.is_empty() and not (str(entry["name"]).to_lower().contains(words) or str(entry.get("character", "")).to_lower().contains(words) or str(entry.get("blurb", "")).to_lower().contains(words)):
			continue
		out.append(entry)
	return out


## The search box and the heat chips. A change fills the list again.
static func _tools(entries: Array[Dictionary], avail_px: float, picked: Callable, extra: Control, body: VBoxContainer, ready: Dictionary[String, int] = {}, open_ready: Callable = Callable(), plan: Plan = null) -> ScrollContainer:
	var state: Dictionary = {"words": "", "heat": ""}
	var scroll: ScrollContainer = UiKit.scroll(true)
	scroll.name = &"CoasterTools"
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row: HBoxContainer = UiKit.hbox(6.0)
	scroll.add_child(row)
	var search: LineEdit = LineEdit.new()
	search.name = &"Search"
	search.placeholder_text = "Search coasters"
	search.clear_button_enabled = true
	search.max_length = 40
	search.custom_minimum_size = Vector2(UiScale.dp(200.0), UiScale.dp(48.0))
	search.add_theme_font_size_override(&"font_size", UiScale.sp(15.0))
	search.add_theme_font_override(&"font", UiFont.regular())
	search.add_theme_color_override(&"font_color", UiPal.INK)
	search.add_theme_color_override(&"font_placeholder_color", UiPal.SOFT)
	search.add_theme_color_override(&"caret_color", UiPal.INK)
	search.add_theme_stylebox_override(&"normal", UiKit.panel_box(Color.WHITE, 8.0, UiPal.EDGE, 12.0, false))
	search.add_theme_stylebox_override(&"focus", UiKit.panel_box(Color.WHITE, 8.0, UiPal.INK, 12.0, false))
	row.add_child(search)
	var chips: Array[UiButton] = []
	var refill: Callable = func() -> void:
		if plan != null:
			plan.first = -1
		for chip: UiButton in chips:
			chip.active = chip.label == "All" and str(state["heat"]).is_empty() or chip.label == str(state["heat"])
		fill(body, filtered(entries, str(state["words"]), str(state["heat"])), avail_px, picked, extra, str(state["words"]) != "" or str(state["heat"]) != "", ready, open_ready, plan)
	search.text_changed.connect(func(text: String) -> void:
		state["words"] = text.strip_edges().to_lower()
		refill.call())
	for words: String in HEATS:
		var chip: UiButton = UiKit.button(words, UiButton.Look.CHIP, &"", 64.0, 48.0)
		chip.inline = true
		chip.tooltip_text = "Show all rides" if words == "All" else "Show %s rides" % words.to_lower()
		chip.pressed.connect(func() -> void:
			state["heat"] = "" if words == "All" else words
			refill.call())
		chips.append(chip)
		row.add_child(chip)
	chips[0].active = true
	return scroll


## Fills body with the groups, or says nothing matches. With a plan the first
## few cards come now and the rest wait in the plan; without one every card
## comes now.
static func fill(body: VBoxContainer, entries: Array[Dictionary], avail_px: float, picked: Callable, extra: Control = null, narrowed: bool = false, ready: Dictionary[String, int] = {}, open_ready: Callable = Callable(), plan: Plan = null) -> void:
	UiKit.clear(body)
	var jobs: Array[Dictionary] = []
	if plan != null:
		plan.drop()
	if entries.is_empty():
		body.add_child(UiKit.label("Nothing matches that." if narrowed else "Nothing to build here yet.", 14.0, UiPal.SOFT))
		return
	var column: VBoxContainer = body
	var wide: float = UiScale.dp(CARD_MIN_DP) * maxf(1.0, UiScale.text_scale * 0.9)
	var gap: float = UiScale.dp(COLUMN_GAP_DP)
	var columns: int = clampi(int(floorf((avail_px + gap) / (wide + gap))), 1, 3)
	for group: int in UiCoasterInfo.GROUPS.size() + 1:
		var members: Array[Dictionary] = []
		for entry: Dictionary in entries:
			if int(entry.get("cgroup", 0)) == group:
				members.append(entry)
		if members.is_empty():
			continue
		# Types that can be built now come before locked ones.
		members.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return not bool(a.get("locked", false)) and bool(b.get("locked", false)))
		# The heading and its grid are made, and added, by the group's first job: a
		# job that never runs (another chip, a search, the sheet closed) leaves
		# nothing made behind. The grid is kept in held for the card jobs.
		var held: Dictionary = {"grid": null}
		jobs.append({"id": "", "card": false, "do": func() -> void:
			var head: VBoxContainer = UiKit.vbox(0.0)
			head.add_child(UiKit.label(UiCoasterInfo.GROUPS[group] if group < UiCoasterInfo.GROUPS.size() else "More coasters", 16.0, UiPal.INK, true))
			if group < UiCoasterInfo.GROUP_NOTES.size():
				head.add_child(UiKit.label(UiCoasterInfo.GROUP_NOTES[group], 12.0, UiPal.SOFT))
			var grid: GridContainer = GridContainer.new()
			grid.columns = columns
			grid.add_theme_constant_override(&"h_separation", roundi(gap))
			grid.add_theme_constant_override(&"v_separation", roundi(gap))
			grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			held["grid"] = grid
			column.add_child(head)
			column.add_child(grid)})
		for entry: Dictionary in members:
			jobs.append({"id": str(entry["id"]), "card": true, "do": func() -> void:
				var grid2: GridContainer = held["grid"] as GridContainer
				if grid2 != null and is_instance_valid(grid2):
					grid2.add_child(card(entry, picked, int(ready.get(str(entry["id"]), 0)), open_ready))})
		if extra != null and entries.size() == 1 and not narrowed:
			if plan != null:
				plan.owned.append(extra)
			jobs.append({"id": "", "card": false, "do": func() -> void:
				var grid3: GridContainer = held["grid"] as GridContainer
				if grid3 != null and is_instance_valid(grid3):
					grid3.add_child(extra)})
	if plan == null:
		for job: Dictionary in jobs:
			(job["do"] as Callable).call()
		return
	if plan.first < 0:
		plan.first = maxi(2, columns)
	plan.jobs = jobs
	plan.run_cards(plan.first)
	if plan.waiting() and plan.wake.is_valid():
		plan.wake.call()


## The card beside a lone coaster: the player's saved designs this park can
## build, with a button to the Designs page. Only made when there are some.
static func designs_card(count: int, open: Callable) -> PanelContainer:
	var box_card: PanelContainer = UiKit.card(UiPal.PAPER_DIM, 8.0, UiPal.EDGE, 18.0)
	box_card.name = &"DesignsCard"
	box_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var text: VBoxContainer = UiKit.vbox(4.0)
	box_card.add_child(text)
	var head: HBoxContainer = UiKit.hbox(6.0)
	head.add_child(UiIconView.new(&"book", 24.0))
	head.add_child(UiKit.label("Your saved designs", 15.0, UiPal.INK, true))
	text.add_child(head)
	text.add_child(UiKit.label("%s you can build in this park. Place a whole coaster at once." % ("1 design" if count == 1 else "%d designs" % count), 13.0, UiPal.INK))
	var go: UiButton = UiKit.button("See designs", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	go.font_sp = 14.0
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	go.pressed.connect(func() -> void: open.call())
	text.add_child(go)
	return box_card


static func card(entry: Dictionary, picked: Callable, ready_count: int = 0, open_ready: Callable = Callable()) -> PanelContainer:
	var locked: bool = bool(entry.get("locked", false))
	var box_card: PanelContainer = UiKit.card(UiPal.PAPER, 8.0, UiPal.EDGE, 18.0)
	box_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box_card.set_meta(&"coaster_id", str(entry["id"]))
	var row: HBoxContainer = UiKit.hbox(8.0)
	box_card.add_child(row)
	var picture: UiThumbView = UiThumbView.new(entry, 124.0)
	# The picture is asked for when the card scrolls near the view.
	picture.lazy = true
	picture.custom_minimum_size.x = UiScale.dp(140.0)
	if bool(entry.get("new", false)):
		var tag: PanelContainer = UiKit.new_tag()
		tag.position = Vector2(UiScale.dp(6.0), UiScale.dp(6.0))
		picture.add_child(tag)
	picture.size_flags_horizontal = Control.SIZE_FILL
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var text: VBoxContainer = UiKit.vbox(2.0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var name_text: String = str(entry["name"])
	text.add_child(UiKit.label(name_text, 15.0, UiPal.INK, true))
	var heat: String = str(entry.get("heat", ""))
	if HEAT_ICONS.has(heat):
		var mark: HBoxContainer = UiKit.hbox(4.0)
		mark.name = &"HeatMark"
		mark.add_child(UiIconView.new(HEAT_ICONS[heat], 18.0))
		mark.add_child(UiKit.label(heat, 12.0, UiPal.INK, true))
		text.add_child(mark)
	text.add_child(UiKit.label(str(entry.get("character", "")), 13.0, UiPal.INK))
	var ratings: String = str(entry.get("ratings", ""))
	if not ratings.is_empty():
		text.add_child(UiKit.label(ratings, 12.0, UiPal.SOFT))
	text.add_child(UiKit.label(str(entry.get("facts", "")), 12.0, UiPal.SOFT))
	if locked:
		var lock_row: HBoxContainer = UiKit.hbox(4.0)
		lock_row.add_child(UiIconView.new(&"lock", 18.0))
		lock_row.add_child(UiKit.label(str(entry.get("unlock", "Needs research.")), 12.0, UiPal.INK, true))
		text.add_child(lock_row)
	var go: UiButton = UiKit.button("New track", UiButton.Look.PRIMARY, &"", 120.0, 48.0)
	go.font_sp = 14.0
	go.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if locked:
		go.label = "Locked"
		go.icon = &"lock"
		go.inline = true
		go.look = UiButton.Look.NORMAL
		go.disabled = true
		go.reason = str(entry.get("unlock", "Needs research."))
		go.badge = &"lock"
	go.pressed.connect(func() -> void:
		UiCatalog.mark_seen(str(entry["id"]))
		picked.call(entry))
	# Two buttons side by side, or one over the other when the card is narrow.
	var buttons: HFlowContainer = HFlowContainer.new()
	buttons.name = &"CardButtons"
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	buttons.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	buttons.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	buttons.add_child(go)
	if ready_count > 0 and not locked and open_ready.is_valid():
		var made: UiButton = UiKit.button("Ready made (%d)" % ready_count, UiButton.Look.NORMAL, &"", 120.0, 48.0)
		made.name = &"ReadyMade"
		made.font_sp = 14.0
		made.tooltip_text = "Whole %s coasters, ready to place." % str(entry["name"]).to_lower()
		var ride_id: String = str(entry["id"])
		made.pressed.connect(func() -> void: open_ready.call(ride_id))
		buttons.add_child(made)
	text.add_child(buttons)
	# At large text the card is tall and the list opens on its top: the buttons
	# go right under the name, so they are on screen without scrolling.
	if UiScale.text_scale > 1.3:
		text.move_child(buttons, 1)
	return box_card
