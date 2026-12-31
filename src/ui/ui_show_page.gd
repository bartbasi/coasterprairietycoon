# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiShowPage
extends UiLiveBox
## The Fireworks page of the Park screen: the shows the park keeps, with when
## each runs and what it costs, and a way into the editor. It only reads the
## park. The editor does the work.

## Open the editor on a slot. 0 starts a new show.
signal edit_requested(slot: int)
## The player has no launch pad and asked to place one.
signal pad_requested


func signature() -> String:
	var fw: Fireworks = park.day_night.fireworks
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(Fireworks.pad_ids(park).size()))
	parts.append(str(park.finance.cash >= 0))
	for s: int in fw.slots():
		var show: Fireworks.Show = fw.show_at(s)
		parts.append("%d:%s:%d:%d:%d" % [s, show.name, show.schedule, show.cues.size(), fw.run_cost_of(park, show)])
	return "|".join(parts)


func build() -> void:
	var fw: Fireworks = park.day_night.fireworks
	var pads: int = Fireworks.pad_ids(park).size()
	var head: VBoxContainer = card_box()
	head.add_child(UiNightArt.new(fw.slots().size() * 3 + pads, 0.0, 88.0, 5))
	head.add_child(UiKit.label("Fireworks", 16.0, UiPal.INK, true))
	head.add_child(UiKit.label("A show is music and a list of fireworks. It runs after dark on the nights you pick. Guests love to watch.", 13.0, UiPal.SOFT))
	head.add_child(UiKit.pair("Launch pads", str(pads)))
	head.add_child(UiKit.pair("Shows", "%d of %d" % [fw.slots().size(), Fireworks.MAX_SHOWS]))
	if pads == 0:
		var row: HBoxContainer = UiKit.hbox(6.0)
		row.add_child(UiIconView.new(&"warn", 22.0))
		var text: Label = UiKit.label("The park has no launch pad. Shows stay quiet until one is placed.", 14.0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)
		head.add_child(row)
		if UiShowWords.can_place_pad(park):
			var go: UiButton = UiKit.primary("Go and place one", &"fireworks")
			go.pressed.connect(func() -> void: pad_requested.emit())
			head.add_child(go)
	for s: int in fw.slots():
		var show: Fireworks.Show = fw.show_at(s)
		var box: VBoxContainer = card_box()
		var edit: UiButton = UiKit.button(show.name, UiButton.Look.NORMAL, &"", 200.0, 56.0)
		edit.stacked = true
		edit.lead_dp = 96.0 + 8.0
		edit.sub_label = "%s. %d fireworks." % [Fireworks.SCHEDULE_NAMES[show.schedule], show.cues.size()]
		edit.align_left = true
		edit.fit_text = false
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		edit.custom_minimum_size.y = UiScale.dp(72.0)
		edit.pressed.connect(func() -> void: edit_requested.emit(s))
		box.add_child(UiKit.picture_card(edit, [UiNightArt.new(s + 1, 96.0, 64.0, clampi(show.cues.size() / 12 + 2, 2, 5))]))
		if park.finance.enabled:
			box.add_child(UiKit.pair("Each run costs", UiKit.money(fw.run_cost_of(park, show))))
	var add: UiButton = UiKit.primary("New show", &"plus")
	if fw.free_slot() == 0:
		add.disabled = true
		add.reason = "You can keep %d shows. Delete one first." % Fireworks.MAX_SHOWS
		add.badge = &"no"
	elif pads == 0:
		add.disabled = true
		add.reason = "Place a launch pad first."
		add.badge = &"no"
	add.pressed.connect(func() -> void: edit_requested.emit(0))
	add_child(add)
