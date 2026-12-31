# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEndBanner
extends PanelContainer
## A gold ribbon for the top of the win card: a star, "Goal reached" and a
## short burst of stars (UiSparkle, which stands still with reduce motion on).
## It is made for a win only. For a miss the card stays plain and calm.

var sparkle: UiSparkle
var title_label: Label


func _init(headline: String = "Goal reached") -> void:
	var box: StyleBoxFlat = UiKit.panel_box(UiPal.GOLD, 8.0, Color(0, 0, 0, 0), 14.0, false)
	add_theme_stylebox_override(&"panel", box)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row: HBoxContainer = UiKit.hbox(10.0)
	add_child(row)
	var star: UiIconView = UiIconView.new(&"star", 40.0, UiPal.INK)
	star.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(star)
	title_label = UiKit.label(headline, 20.0, UiPal.INK, true, false)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title_label)
	sparkle = UiSparkle.new(120.0, 48.0)
	sparkle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sparkle)
