# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiVipPage
extends UiLiveBox
## The VIP page of the Park screen (DESIGN 21): when the visit starts, the
## wishes in plain words with a mark for each (open is a ring, met a tick, failed
## a cross, and the word says it too), a button to find the VIP, and the result
## of the last visit. It only reads the park.

## Find the VIP in the park view. The guest id is sent.
signal find_requested(guest_id: int)


func _info() -> Dictionary:
	return park.vip.info()


func signature() -> String:
	var info: Dictionary = _info()
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(info["phase"]))
	parts.append(str(info["arrive_tick"]))
	parts.append(str(info["guest"]))
	parts.append(str(info["last_result"]))
	parts.append(str(info["praised"]))
	# The "in N days" line changes once a day.
	parts.append(UiShowWords.days_until(park, int(info["arrive_tick"])))
	for d: Variant in info["demands"]:
		parts.append(str((d as Dictionary).get("state", "")))
	return "|".join(parts)


func build() -> void:
	var info: Dictionary = _info()
	var phase: String = str(info["phase"])
	var hero: PanelContainer = UiKit.card(UiPal.GOLD if phase != "none" else UiPal.PAPER, 12.0)
	add_child(hero)
	var hero_row: HBoxContainer = UiKit.hbox(12.0)
	hero.add_child(hero_row)
	# On the gold card the crown is drawn in ink so it shows against it.
	var crown: UiIconView = UiIconView.new(&"vip", 56.0, UiPal.INK if phase != "none" else Color(0, 0, 0, 0))
	crown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_row.add_child(crown)
	var head: VBoxContainer = UiKit.vbox(2.0)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hero_row.add_child(head)
	var ink: Color = UiPal.INK
	match phase:
		"coming":
			head.add_child(UiKit.label("A VIP is coming", 20.0, ink, true))
			head.add_child(UiKit.label("%s, %s." % [UiShowWords.date_of(park, int(info["arrive_tick"])), UiShowWords.days_until(park, int(info["arrive_tick"]))], 14.0, ink))
			head.add_child(UiKit.label("Get ready. Meet the wishes while the VIP is here.", 13.0, ink))
		"visiting":
			head.add_child(UiKit.label("The VIP is here", 20.0, ink, true))
			head.add_child(UiKit.label("Meet the wishes below while they walk the park.", 13.0, ink))
		_:
			head.add_child(UiKit.label("VIP visit", 20.0, ink, true))
			head.add_child(UiKit.label("No VIP is coming. One may be announced two days before it visits.", 14.0, UiPal.SOFT))
	var demands: Array = info["demands"]
	if not demands.is_empty():
		var wishes: VBoxContainer = card_box()
		wishes.add_child(UiKit.label("Wishes", 16.0, UiPal.INK, true))
		var met: int = 0
		for entry: Variant in demands:
			var d: Dictionary = entry
			var state: Dictionary = UiShowWords.wish_state(str(d.get("state", "open")))
			if str(d.get("state", "")) == "met":
				met += 1
			var row: HBoxContainer = UiKit.hbox(8.0)
			var mark: VBoxContainer = UiKit.vbox(0.0)
			mark.custom_minimum_size.x = UiScale.dp(56.0)
			var icon: UiIconView = UiIconView.new(state["icon"], 26.0)
			icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			mark.add_child(icon)
			var word: Label = UiKit.label(str(state["word"]), 12.0, UiPal.INK, true, false)
			word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.add_child(word)
			row.add_child(mark)
			var text: Label = UiKit.label(UiShowWords.wish_text(park, d), 14.0)
			text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(text)
			wishes.add_child(row)
		if phase == "visiting":
			wishes.add_child(UiKit.label("%d of %d met so far." % [met, demands.size()], 13.0, UiPal.SOFT))
	if phase != "none":
		var guest_id: int = int(info["guest"])
		var find: UiButton = UiKit.primary("Find the VIP", &"locate")
		if phase != "visiting" or park.guests.guest(guest_id) == null:
			find.disabled = true
			find.reason = "The VIP has not come yet." if phase == "coming" else "The VIP cannot be found."
			find.badge = &"no"
		find.pressed.connect(func() -> void: find_requested.emit(guest_id))
		add_child(find)
	var last: String = str(info["last_result"])
	if not last.is_empty():
		var box: VBoxContainer = card_box()
		box.add_child(UiKit.label("Last visit", 16.0, UiPal.INK, true))
		box.add_child(UiKit.label(UiShowWords.result_text(last, 0, 0), 14.0))
		if int(info["praised"]) > 0:
			box.add_child(UiKit.pair("VIPs that praised the park", str(int(info["praised"]))))
