# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiRatingPage
extends UiLiveBox
## The Rating page: the park rating, its seven parts as labeled bars, and the
## awards and warnings held this year. Shown only when the rating is live.

## Awards that have already played their burst of stars on this page.
var _celebrated: Dictionary[String, bool] = {}


func signature() -> String:
	var parts: PackedStringArray = PackedStringArray()
	parts.append(str(park.rating.value))
	for p: int in park.rating.parts:
		parts.append(str(p))
	for a: Dictionary in park.rating.held():
		parts.append(str(a["id"]))
	return "|".join(parts)


func build() -> void:
	var head: VBoxContainer = card_box()
	head.add_child(UiKit.label("Park rating", 16.0, UiPal.INK, true))
	head.add_child(UiKit.label("%d of 1,000" % park.rating.value, 22.0, UiPal.INK, true))
	var overall: UiBar = UiBar.new(18.0)
	overall.value = float(park.rating.value) / 1000.0
	overall.fill = UiPal.GRASS if park.rating.value >= 500 else UiPal.ORANGE
	head.add_child(overall)
	for part: Dictionary in park.rating.breakdown():
		var row: VBoxContainer = UiKit.vbox(2.0)
		var line: HBoxContainer = UiKit.hbox(6.0)
		var name_label: Label = UiKit.label(str(part["name"]), 14.0)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(UiKit.label("%d of %d" % [int(part["points"]), int(part["max"])], 14.0, UiPal.INK, true, false))
		row.add_child(line)
		var bar: UiBar = UiBar.new(12.0)
		bar.value = float(int(part["points"])) / float(maxi(1, int(part["max"])))
		bar.fill = UiPal.GRASS if bar.value >= 0.5 else UiPal.ORANGE
		row.add_child(bar)
		head.add_child(row)
		if str(part["id"]) == "cleanliness":
			var dirt: String = UiSeasonWords.dirt_line(park)
			if not dirt.is_empty():
				row.add_child(UiKit.label(dirt, 13.0, UiPal.SOFT))
	var awards: VBoxContainer = card_box()
	awards.add_child(UiKit.label("Awards and warnings", 16.0, UiPal.INK, true))
	var held: Array[Dictionary] = park.rating.held()
	if held.is_empty():
		awards.add_child(UiKit.label("None yet. They are given at the end of each year.", 13.0, UiPal.SOFT))
	for entry: Dictionary in held:
		var warning: bool = str(entry["kind"]) == "warning"
		var item: HBoxContainer = UiKit.hbox(8.0)
		var icon: UiIconView = UiIconView.new(&"warn" if warning else &"star", 28.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		item.add_child(icon)
		var words_box: VBoxContainer = UiKit.vbox(0.0)
		words_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words_box.add_child(UiKit.label("%s%s" % [str(entry["name"]), " (warning)" if warning and not str(entry["name"]).to_lower().contains("warning") else ""], 14.0, UiPal.INK, true))
		words_box.add_child(UiKit.label(str(entry["rule"]), 13.0, UiPal.SOFT))
		words_box.add_child(UiKit.label(UiSeasonWords.award_effect(park, str(entry["id"])), 13.0, UiPal.SOFT))
		item.add_child(words_box)
		if not warning:
			var burst: UiSparkle = UiSparkle.new(84.0, 40.0)
			var award_id: String = str(entry["id"])
			if _celebrated.has(award_id):
				burst.time_s = UiSparkle.DURATION_S
			_celebrated[award_id] = true
			burst.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			item.add_child(burst)
		awards.add_child(item)
