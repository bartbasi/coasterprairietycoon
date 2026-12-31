# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name UiLicenseText
extends RefCounted
## The texts About shows: the game's NOTICE and the GPL, the engine's license
## and notices, and the font license. Files are read from the app. The engine
## texts come from the engine. Each text is reflowed for a phone (hard line
## breaks removed, no word changed) and cut into pieces, so a long text opens
## at once and scrolls smoothly. A piece is {"text": String, "head": bool}.

const MISSING: String = "This text could not be read in this copy of %s. Installing the app again should bring it back."
const NOTICE_PATH: String = "res://NOTICE"
const LICENSE_PATH: String = "res://LICENSE"
const FONT_LICENSE_PATH: String = "res://src/theme/fonts/OFL.txt"
const MAX_PIECE_CHARS: int = 1800

const GAME: StringName = &"game"
const ENGINE: StringName = &"engine"
const FONT: StringName = &"font"


static func build(kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match kind:
		GAME:
			_file(out, "%s notice" % AppInfo.name(), NOTICE_PATH)
			_file(out, "GNU General Public License, version 3", LICENSE_PATH)
		FONT:
			_file(out, "Outfit font", FONT_LICENSE_PATH)
		ENGINE:
			_add(out, "Godot Engine", reflow(Engine.get_license_text()))
			_add(out, "Parts of the engine", PackedStringArray(["The engine includes these parts. Each one lists its files, its copyright holders and its license. The license texts follow."]))
			for entry: Dictionary in Engine.get_copyright_info():
				_add_part(out, entry)
			var licenses: Dictionary = Engine.get_license_info()
			for license_name: Variant in licenses:
				_add(out, "License: %s" % str(license_name), reflow(str(licenses[license_name])))
			_android(out)
	return out


## Blank lines end a paragraph. Hard line breaks inside one become a space.
static func reflow(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var current: PackedStringArray = PackedStringArray()
	var normal: String = text.replace("\r\n", "\n").replace("\r", "\n")
	for raw: String in normal.split("\n"):
		var line: String = raw.strip_edges()
		if line.is_empty():
			if not current.is_empty():
				out.append(" ".join(current))
				current = PackedStringArray()
		else:
			current.append(line)
	if not current.is_empty():
		out.append(" ".join(current))
	return out


## Groups paragraphs into pieces of at most `max_chars`. A longer paragraph is cut at a space.
static func pieces(paragraphs: PackedStringArray, max_chars: int = MAX_PIECE_CHARS) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var group: String = ""
	for paragraph: String in paragraphs:
		var rest: String = paragraph
		while rest.length() > max_chars:
			var cut: int = rest.rfind(" ", max_chars)
			if cut <= 0:
				cut = max_chars
			if not group.is_empty():
				out.append(group)
				group = ""
			out.append(rest.substr(0, cut))
			rest = rest.substr(cut).strip_edges(true, false)
		if group.is_empty():
			group = rest
		elif group.length() + 2 + rest.length() <= max_chars:
			group += "\n\n" + rest
		else:
			out.append(group)
			group = rest
	if not group.is_empty():
		out.append(group)
	return out


static func read_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var text: String = FileAccess.get_file_as_string(path)
	if FileAccess.get_open_error() != OK:
		return ""
	return text


static func _file(out: Array[Dictionary], heading: String, path: String) -> void:
	var text: String = read_file(path)
	_add(out, heading, reflow(text) if not text.is_empty() else PackedStringArray([MISSING % AppInfo.name()]))


static func _add(out: Array[Dictionary], heading: String, paragraphs: PackedStringArray) -> void:
	out.append({"text": heading, "head": true})
	for piece: String in pieces(paragraphs):
		out.append({"text": piece, "head": false})


static func _add_part(out: Array[Dictionary], entry: Dictionary) -> void:
	var lines: PackedStringArray = PackedStringArray()
	var parts: Array = entry.get("parts", [])
	for part: Dictionary in parts:
		lines.append("Files: " + ", ".join(PackedStringArray(part.get("files", []))))
		for holder: String in PackedStringArray(part.get("copyright", [])):
			lines.append("Copyright " + holder)
		lines.append("License: " + str(part.get("license", "")))
		lines.append("")
	out.append({"text": str(entry.get("name", "")), "head": true})
	for piece: String in pieces(PackedStringArray(["\n".join(lines).strip_edges()])):
		out.append({"text": piece, "head": false})


## The Android libraries the export adds, named in NOTICE.
static func _android(out: Array[Dictionary]) -> void:
	var found: PackedStringArray = PackedStringArray()
	for paragraph: String in reflow(read_file(NOTICE_PATH)):
		if paragraph.begins_with("On Android"):
			found.append(paragraph)
	if found.is_empty():
		found.append(MISSING % AppInfo.name())
	else:
		found.append("The Apache License, version 2.0 is in the list above, under Apache-2.0.")
	_add(out, "Android libraries", found)
