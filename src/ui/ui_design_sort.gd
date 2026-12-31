# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiDesignSort
extends HFlowContainer
## The word "Sort" and one chip for each order of a list of saved designs
## (UiDesignWords.SORTS). The designer's list and the Build menu's Designs list
## both use it, so they share one choice while the app runs.

signal picked(id: String)

## The order last chosen, kept while the app runs.
static var remembered: String = "type"

var mode: String = "type"
var chips: Dictionary[String, UiButton] = {}


func _init() -> void:
	mode = remembered
	add_theme_constant_override(&"h_separation", roundi(UiScale.dp(8.0)))
	add_theme_constant_override(&"v_separation", roundi(UiScale.dp(4.0)))
	var word: Label = UiKit.label("Sort", 14.0, UiPal.SOFT, true, false)
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(word)
	for pair: Array in UiDesignWords.SORTS:
		var id: String = str(pair[0])
		var chip: UiButton = UiKit.button(str(pair[1]), UiButton.Look.CHIP, &"", 110.0, 48.0)
		chip.active = id == mode
		chip.pressed.connect(choose.bind(id))
		chips[id] = chip
		add_child(chip)


func choose(id: String) -> void:
	if not chips.has(id):
		return
	mode = id
	remembered = id
	for key: String in chips:
		chips[key].active = key == id
	picked.emit(id)
