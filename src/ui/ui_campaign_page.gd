# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiCampaignPage
extends UiPage
## The campaign (UX 10.3): the parks won so far, then the four groups. A group
## that is not open shows a lock and the rule in words, and its cards are off.
## Tapping an open card says so through `scenario_chosen`; the shell opens the
## details sheet.

signal scenario_chosen(scenario_id: String)

## Narrowest a card gets, in dp at 100% text. Bigger text makes cards wider.
const CARD_DP: float = 320.0

var book: UiCampaignBook
## Scenario id to its card.
var cards: Dictionary[String, UiScenarioCard] = {}
## One grid for each group, in order.
var grids: Array[GridContainer] = []
var summary_label: Label


## saved: the SaveStore.list_parks() entries, to mark parks with a saved game.
func _init(campaign: UiCampaignBook = null, saved: Array[Dictionary] = []) -> void:
	super("Campaign")
	max_width_dp = 1100.0
	book = campaign
	if book == null:
		return
	var with_save: Dictionary[String, bool] = {}
	for entry: Dictionary in saved:
		with_save[str(entry.get("scenario", ""))] = true
	var total: int = book.entries.size()
	var won: int = book.won_total()
	var top: PanelContainer = UiKit.card(UiPal.PAPER, 12.0)
	var top_row: VBoxContainer = UiKit.vbox(6.0)
	top.add_child(top_row)
	summary_label = UiKit.heading("%d of %d parks won" % [won, total])
	top_row.add_child(summary_label)
	var bar: UiBar = UiBar.new(14.0)
	bar.value = float(won) / maxf(1.0, float(total))
	bar.fill = UiPal.GREEN
	top_row.add_child(bar)
	var rule: String = "Win %d parks in a group to open the next one." % UiCampaignBook.OPEN_AFTER
	if CampaignProgress.open_all:
		rule = "Test build: every park is open. You can turn this off in Settings."
	top_row.add_child(UiKit.label(rule, 14.0, UiPal.SOFT))
	column.add_child(top)
	for group: int in UiCampaignBook.GROUPS.size():
		_add_group(group, with_save)


func _add_group(group: int, with_save: Dictionary[String, bool]) -> void:
	var open: bool = book.is_group_open(group)
	var ids: PackedStringArray = book.ids_in_group(group)
	if ids.is_empty():
		return
	var head: HBoxContainer = UiKit.hbox(10.0)
	head.add_child(UiIconView.new(&"star" if open else &"lock", 32.0))
	var words: VBoxContainer = UiKit.vbox(2.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(words)
	var title: Label = UiKit.label("%s. %s" % [str(UiCampaignBook.GROUPS[group]["letter"]), UiCampaignBook.group_name(group)], 18.0, UiPal.INK, true)
	title.set_meta(&"group", group)
	words.add_child(title)
	if open:
		words.add_child(UiKit.label("%d of %d won" % [book.won_in_group(group), ids.size()], 14.0, UiPal.SOFT))
	else:
		words.add_child(UiKit.label("Locked. %s %s" % [book.unlock_text(group), book.unlock_progress(group)], 14.0, UiPal.INK, true))
	column.add_child(head)
	var grid: GridContainer = GridContainer.new()
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(10.0)))
	grid.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(10.0)))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(grid)
	grids.append(grid)
	for id: String in ids:
		var item: Dictionary = card_info(id, open, with_save.has(id))
		var card: UiScenarioCard = UiScenarioCard.new(item, book.entry(id)["def"])
		var chosen_id: String = id
		card.chosen.connect(func() -> void: scenario_chosen.emit(chosen_id))
		cards[id] = card
		grid.add_child(card)


## What a card shows for one park.
func card_info(id: String, group_open: bool, has_save: bool) -> Dictionary:
	var item: Dictionary = book.entry(id)
	var def: ScenarioDef = item["def"]
	var record: Dictionary = book.progress.entry(id)
	var state: String = "open"
	if not group_open:
		state = "locked"
	elif bool(record.get("won", false)):
		state = "won"
	var goals: String = ""
	var best: int = int(record.get("milestones", 0))
	if best > 0 and not def.milestones.is_empty():
		goals = "%d of %d goals" % [mini(best, def.milestones.size()), def.milestones.size()]
	return {
		"id": id, "number": int(item["number"]), "name": def.name, "difficulty": def.difficulty,
		"goal": UiCampaignBook.goal_short(def), "new_text": book.new_text(id), "state": state,
		"won_text": UiCampaignBook.won_text(record) if state == "won" else "", "goals": goals,
		"saved": has_save, "lock_text": book.unlock_text(int(item["group"])),
	}


## How many cards fit across: each wants CARD_DP, and more with bigger text.
static func columns_for(avail_dp: float, text_scale: float) -> int:
	var wide: float = CARD_DP * (1.0 + (text_scale - 1.0) * 0.6)
	return clampi(floori(avail_dp / wide), 1, 4)


func _fit() -> void:
	super()
	if not is_inside_tree():
		return
	var safe: Rect2 = UiScale.safe_rect(get_viewport())
	var avail: float = minf(safe.size.x - UiScale.dp(16.0), UiScale.dp(max_width_dp))
	var count: int = columns_for(avail / UiScale.k, UiScale.text_scale)
	for grid: GridContainer in grids:
		grid.columns = count


## The tutorial card, first on the page.
signal tutorial_chosen

var tutorial_button: UiButton


## Puts the tutorial first on the page. done: the player finished it before.
func add_tutorial_card(done: bool) -> void:
	tutorial_button = UiKit.button("Tutorial: First Gates", UiButton.Look.PRIMARY if not done else UiButton.Look.NORMAL, &"book", 240.0, 88.0)
	if done:
		tutorial_button.tone = &"white"
	tutorial_button.font_sp = 17.0
	tutorial_button.stacked = true
	tutorial_button.sub_label = "Done. Play it again any time." if done else "Learn the basics one step at a time. Start here."
	tutorial_button.custom_minimum_size.y = UiScale.dp(88.0)
	tutorial_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tutorial_button.pressed.connect(func() -> void: tutorial_chosen.emit())
	column.add_child(tutorial_button)
	column.move_child(tutorial_button, 0)
