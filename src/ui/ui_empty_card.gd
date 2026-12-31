# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiEmptyCard
extends PanelContainer
## What a list shows when it has nothing of the player's own yet: a picture and
## an invitation. The button that starts the first one is right above it.

var title_label: Label


func _init(kind: StringName = UiEmptyArt.COASTER, title_text: String = "", line: String = "") -> void:
	var style: StyleBoxFlat = UiKit.panel_box(UiPal.PAPER, 12.0, UiPal.EDGE, 16.0, false)
	add_theme_stylebox_override(&"panel", style)
	var box: VBoxContainer = UiKit.vbox(8.0)
	add_child(box)
	var top: HBoxContainer = UiKit.hbox(12.0)
	box.add_child(top)
	top.add_child(UiEmptyArt.new(kind))
	var words: VBoxContainer = UiKit.vbox(4.0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(words)
	title_label = UiKit.label(title_text, 17.0, UiPal.INK, true)
	words.add_child(title_label)
	words.add_child(UiKit.label(line, 14.0, UiPal.SOFT))
