# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiShowSettings
extends UiModal
## The card behind the show chip: the shows the park keeps (up to 5), the music
## of the show, when it runs, what a run costs, Fill for me and Delete. In
## "new" mode it is the start of a new show: pick the music, then Start empty
## or Fill for me. It reads the park and sends requests; the editor sends the
## commands.
##
## Requests: "switch" slot, "track" id, "schedule" index, "new" {"track",
## "fill"}, "fill", "delete" slot.

signal request(what: String, value: Variant)

var park: Park
var slot: int = 0
## "edit" for the show in slot, "new" for the start of a new one.
var mode: String = "edit"
var new_track: String = ""


func _init(shown_park: Park = null, shown_slot: int = 0, first_mode: String = "edit") -> void:
	super(580.0)
	fill_height_dp = 0.0
	park = shown_park
	slot = shown_slot
	mode = first_mode if shown_slot != 0 or first_mode == "new" else "new"
	var ids: PackedStringArray = park.defs.show_track_ids() if park != null else PackedStringArray()
	new_track = ids[0] if not ids.is_empty() else ""
	rebuild()


## Builds the card again from the park. Safe to call from a request handler.
func rebuild() -> void:
	if park == null:
		return
	UiKit.clear(body)
	if mode == "new":
		_build_new()
	else:
		_build_edit()


func _fw() -> Fireworks:
	return park.day_night.fireworks


# The start of a new show ---------------------------------------------------------

func _build_new() -> void:
	add_title("New show")
	body.add_child(UiKit.label("Pick the music. The show lasts as long as the music, and you can change the music later.", 14.0, UiPal.SOFT))
	_music_list(true)
	var row: HBoxContainer = UiKit.hbox(8.0)
	var empty: UiButton = UiKit.button("Start empty", UiButton.Look.NORMAL, &"plus", 120.0, 56.0)
	empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty.pressed.connect(func() -> void: request.emit("new", {"track": new_track, "fill": false}))
	row.add_child(empty)
	var fill: UiButton = UiKit.primary("Fill for me", &"star")
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if UiShowWords.cash_limit(park) == 0:
		fill.disabled = true
		fill.reason = "The park has no cash for even one firework."
	fill.pressed.connect(func() -> void: request.emit("new", {"track": new_track, "fill": true}))
	row.add_child(fill)
	body.add_child(row)
	body.add_child(UiKit.label("Fill for me puts fireworks on the beats, from the launch pads you have, and stays inside the cash you have. You can change every one.", 13.0, UiPal.SOFT))


# A show ---------------------------------------------------------------------------

func _build_edit() -> void:
	var fw: Fireworks = _fw()
	var show: Fireworks.Show = fw.show_at(slot)
	add_title("Fireworks shows")
	var slots: PackedInt32Array = fw.slots()
	body.add_child(UiKit.label("Your shows (%d of %d)" % [slots.size(), Fireworks.MAX_SHOWS], 14.0, UiPal.SOFT))
	var flow: HFlowContainer = _flow()
	for s: int in slots:
		var chip: UiButton = UiKit.button(fw.show_at(s).name, UiButton.Look.CHIP, &"fireworks", 96.0, 48.0)
		chip.inline = true
		chip.active = s == slot
		chip.pressed.connect(func() -> void: request.emit("switch", s))
		flow.add_child(chip)
	var add: UiButton = UiKit.button("New show", UiButton.Look.CHIP, &"plus", 96.0, 48.0)
	add.inline = true
	if fw.free_slot() == 0:
		add.disabled = true
		add.reason = "You can keep %d shows. Delete one first." % Fireworks.MAX_SHOWS
		add.badge = &"no"
	add.pressed.connect(func() -> void:
		mode = "new"
		rebuild())
	flow.add_child(add)
	body.add_child(flow)
	if show == null:
		return
	body.add_child(UiKit.divider())
	body.add_child(UiKit.heading("Music"))
	_music_list(false)
	body.add_child(UiKit.heading("When it runs"))
	var when: HFlowContainer = _flow()
	for i: int in Fireworks.SCHEDULE_NAMES.size():
		var chip2: UiButton = UiKit.button(Fireworks.SCHEDULE_NAMES[i], UiButton.Look.CHIP, &"", 96.0, 48.0)
		chip2.active = i == show.schedule
		chip2.pressed.connect(func() -> void: request.emit("schedule", i))
		when.add_child(chip2)
	body.add_child(when)
	body.add_child(UiKit.label(UiShowWords.schedule_line(show.schedule), 14.0))
	body.add_child(UiKit.label("A show starts 15 s after dark and always ends before dawn. If two shows are due the same night, the lower numbered one runs.", 13.0, UiPal.SOFT))
	body.add_child(UiKit.divider())
	var cost: int = fw.run_cost_of(park, show)
	body.add_child(UiKit.pair("Fireworks in the show", "%d of %d" % [show.cues.size(), Fireworks.MAX_CUES]))
	body.add_child(UiKit.pair("Each run costs", UiKit.money(cost)))
	if park.finance.enabled:
		var short: bool = show.schedule != 0 and cost > park.finance.cash
		body.add_child(UiKit.pair("The park has", UiKit.money(park.finance.cash), UiPal.RED if short else UiPal.INK))
		if short:
			var warn: HBoxContainer = UiKit.hbox(6.0)
			warn.add_child(UiIconView.new(&"warn", 22.0))
			warn.add_child(UiKit.label("Not enough cash for a run. The show waits until there is.", 13.0, UiPal.RED))
			body.add_child(warn)
	var row: HBoxContainer = UiKit.hbox(8.0)
	var fill: UiButton = UiKit.primary("Fill for me", &"star")
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill.pressed.connect(func() -> void: request.emit("fill", null))
	row.add_child(fill)
	var remove: UiButton = UiKit.button("Delete show", UiButton.Look.DANGER, &"trash", 120.0, 56.0)
	remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove.pressed.connect(func() -> void: request.emit("delete", slot))
	row.add_child(remove)
	body.add_child(row)


## The music tracks as a list of cards. Tapping one picks it (new show) or
## changes the show's music (edit).
func _music_list(for_new: bool) -> void:
	var current: String = new_track
	if not for_new:
		var show: Fireworks.Show = _fw().show_at(slot)
		current = show.track if show != null else ""
	for id: String in park.defs.show_track_ids():
		var track: ShowTrackDef = park.defs.show_track(id)
		var card: UiButton = UiKit.button(track.name, UiButton.Look.NORMAL, &"", 200.0, 56.0)
		card.stacked = true
		card.sub_label = UiShowWords.track_line(track)
		card.font_sp = 15.0
		card.fit_text = false
		card.align_left = true
		card.active = id == current
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(func() -> void:
			if for_new:
				new_track = id
				rebuild()
			else:
				request.emit("track", id))
		body.add_child(card)


func _flow() -> HFlowContainer:
	var flow: HFlowContainer = HFlowContainer.new()
	flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flow.add_theme_constant_override(&"h_separation", roundi(UiScale.dp(6.0)))
	flow.add_theme_constant_override(&"v_separation", roundi(UiScale.dp(6.0)))
	return flow
