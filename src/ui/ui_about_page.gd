# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiAboutPage
extends UiPage
## About (playbook 6.3). The brand block comes first, so the name, version,
## credit, copyright line and source link show in the first screenful. Then the
## four sections in the playbook's order, and the feedback block.

signal license_requested(kind: StringName)

var brand_name: Label
var version_label: Label
var made_by_label: Label
var copyright_label: Label
var source_button: UiButton
var company_button: UiButton
var coffee_button: UiButton
var feedback_button: UiButton
var license_buttons: Dictionary[StringName, UiButton] = {}


func _init() -> void:
	super("About")
	var name_text: String = AppInfo.name()
	var brand: VBoxContainer = section("")
	brand_name = UiKit.label(name_text, 34.0, UiPal.INK, true)
	brand.add_child(brand_name)
	if not AppInfo.version().is_empty():
		version_label = UiKit.label("Version %s" % AppInfo.version(), 14.0)
		brand.add_child(version_label)
	made_by_label = UiKit.label(AppInfo.MADE_BY, 14.0)
	brand.add_child(made_by_label)
	copyright_label = UiKit.label(AppInfo.COPYRIGHT, 14.0)
	brand.add_child(copyright_label)
	source_button = UiKit.button("Source code: %s" % Links.SOURCE_SHOWN, UiButton.Look.NORMAL, &"", 120.0, 48.0)
	source_button.align_left = true
	source_button.pressed.connect(Links.open_source)
	brand.add_child(source_button)
	company_button = UiKit.button("freeplayinc.org", UiButton.Look.NORMAL, &"", 120.0, 48.0)
	company_button.align_left = true
	company_button.pressed.connect(Links.open_company)
	brand.add_child(company_button)

	var what: VBoxContainer = section("What it is")
	what.add_child(UiKit.label("%s is a theme park game. You lay out paths, rides and stalls, build roller coasters piece by piece, and run the park's money, guests and staff." % name_text))

	var offline: VBoxContainer = section("Offline, no data")
	offline.add_child(UiKit.label("%s works fully offline. It collects no data, has no ads or accounts and asks for no permissions. Four buttons hand a fixed address to another app on your device: Buy me a coffee, the source code link and freeplayinc.org open a web page in your browser, and Send feedback opens a message in your email app. The app itself sends nothing. The feedback draft includes your device model and system version. You can delete them before you send it." % name_text))

	var support: VBoxContainer = section("Supporting %s" % name_text)
	support.add_child(UiKit.label("%s is free, with no ads and no tracking, and it always will be. If you'd like to support more games like it, you can buy me a coffee. Never expected, always appreciated." % name_text))
	coffee_button = UiKit.button("Buy me a coffee", UiButton.Look.NORMAL, &"cup", 160.0, 48.0)
	coffee_button.pressed.connect(Links.open_coffee)
	support.add_child(coffee_button)

	var licenses: VBoxContainer = section("Licenses")
	licenses.add_child(UiKit.label("%s is free software: you can share and change it under the GNU General Public License, version 3, with additional terms. Any copy keeps the attribution above, and changed versions are marked as changed. %s comes with no warranty." % [name_text, name_text]))
	_license_row(licenses, UiLicenseText.GAME, name_text, "GNU GPL version 3, with additional terms")
	_license_row(licenses, UiLicenseText.ENGINE, "Godot Engine", "MIT license and its parts")
	_license_row(licenses, UiLicenseText.FONT, "Outfit font", "SIL Open Font License 1.1")

	var feedback: VBoxContainer = section("")
	feedback.add_child(UiKit.label("I'd love to hear what you think: what you enjoyed, where you got stuck, and what you'd like to see next."))
	feedback_button = UiKit.button("Send feedback", UiButton.Look.NORMAL, &"", 160.0, 48.0)
	feedback_button.pressed.connect(Links.send_feedback)
	feedback.add_child(feedback_button)


func _license_row(box: VBoxContainer, kind: StringName, title_text: String, detail: String) -> void:
	var row: UiButton = UiKit.button(title_text, UiButton.Look.NORMAL, &"", 200.0, 56.0)
	row.sub_label = detail
	row.custom_minimum_size.y = UiScale.dp(64.0)
	row.pressed.connect(func() -> void: license_requested.emit(kind))
	license_buttons[kind] = row
	box.add_child(row)
