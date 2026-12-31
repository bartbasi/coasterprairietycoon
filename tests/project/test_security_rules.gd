# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## The security baseline from CLAUDE.md, checked on every script: no network
## code, no loader that can create objects from file data, and only one file
## that hands an address to the device. This is the code half of the privacy
## audit in brief section 11. The manifest half needs an APK: the checklist is
## in docs/reviews/privacy-2026-12-07.md until the platform-dev scripts it.

## Words that must never appear in a script. Matched as whole words.
const FORBIDDEN: PackedStringArray = [
	"HTTPRequest", "HTTPClient", "StreamPeerTCP", "StreamPeerTLS", "TCPServer",
	"PacketPeerUDP", "UDPServer", "PacketPeerDTLS", "DTLSServer",
	"WebSocketPeer", "WebSocketMultiplayerPeer", "WebRTCPeerConnection",
	"WebRTCMultiplayerPeer", "WebRTCDataChannel", "ENetConnection",
	"StreamPeerUDS", "UDSServer", "StreamPeerSocket", "SocketServer", "open_with_program",
	"StreamPeerExtension", "PacketPeerExtension", "MultiplayerAPIExtension",
	"GDExtensionManager", "JavaClass", "JavaObject",
	"ENetMultiplayerPeer", "ENetPacketPeer", "MultiplayerPeer", "JavaScriptBridge",
	"str_to_var", "bytes_to_var", "bytes_to_var_with_objects", "get_var",
	"ConfigFile", "dict_to_inst", "base64_to_variant", "UPNP", "UPNPDevice",
	"resolve_hostname", "resolve_hostname_addresses", "resolve_hostname_queue_item",
	"JavaClassWrapper", "JNISingleton", "decode_var", "to_native", "Expression",
	"source_code", "load_resource_pack", "shell_show_in_file_manager",
	"request_permission", "request_permissions",
]
## Calls the game itself must never make. Tests, tools and prototypes may load
## scenes and run Godot, so these are checked only in the game's own folders.
const GAME_FORBIDDEN: PackedStringArray = [
	"ResourceLoader", "OS\\.execute", "OS\\.execute_with_pipe", "OS\\.create_process",
	"OS\\.create_instance", "Engine\\.get_singleton", "ClassDB\\.instantiate",
	"ClassDB\\.class_call_static", "OS\\.get_unique_id",
]
## Folders the game must never reach into. They are left out of every export.
const NOT_GAME: PackedStringArray = ["res://prototypes", "res://tools", "res://tests"]
## The game's own folders.
const GAME_DIRS: PackedStringArray = ["res://src/", "res://scenes/", "res://data/"]
## Files scanned: scripts, shaders, and scenes and resources, which can hold scripts.
const SCANNED: PackedStringArray = ["gd", "gdshader", "tscn", "tres"]
## The only file allowed to load a game script by path while the game runs. It holds a
## constant table of res://src/ paths and nothing else (src/app/lazy.gd).
const LAZY_FILE: String = "res://src/app/lazy.gd"
## The only file allowed to call OS.shell_open.
const LINKS_FILE: String = "res://src/app/links.gd"
## Skipped at the repo root only, so a folder with one of these names deeper
## in the tree is still scanned.
const SKIPPED_ROOT_DIRS: PackedStringArray = [".godot", ".git", ".claude", "android", "build", "docs"]
## This folder names the forbidden words on purpose.
const OWN_DIR: String = "res://tests/project"


func test_no_network_code_or_unsafe_loaders() -> void:
	# "(?:Extension)?" also catches the engine's extension variants of a class.
	var regex: RegEx = RegEx.create_from_string("\\b((?:" + "|".join(FORBIDDEN) + ")(?:Extension)?)\\b")
	assert_not_null(regex.search("var p: MultiplayerPeerExtension"), "extension variants are caught")
	for path: String in _scripts():
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			var found: RegExMatch = regex.search(lines[i])
			if found != null:
				fail("%s:%d uses %s" % [path, i + 1, found.get_string(1)])


func test_the_game_never_loads_resources_or_runs_programs() -> void:
	# A bare load( call, but not preload(), which only takes paths written in the
	# code, and not a method of our own such as SaveStore.load_park.
	var regex: RegEx = RegEx.create_from_string(
		"(\\b(?:" + "|".join(GAME_FORBIDDEN) + ")\\b|(?<![\\w.])load\\s*\\()")
	var checked: int = 0
	for path: String in _scripts():
		var in_game: bool = false
		for game_dir: String in GAME_DIRS:
			if path.begins_with(game_dir):
				in_game = true
		if not in_game or path == LAZY_FILE:
			continue
		checked += 1
		var lines: PackedStringArray = FileAccess.get_file_as_string(path).split("\n")
		for i: int in lines.size():
			# A line that is only a comment cannot load anything.
			if lines[i].strip_edges().begins_with("#"):
				continue
			var found: RegExMatch = regex.search(lines[i])
			if found != null:
				fail("%s:%d uses %s" % [path, i + 1, found.get_string(1)])
			for folder: String in NOT_GAME:
				if lines[i].contains(folder):
					fail("%s:%d reaches into %s" % [path, i + 1, folder])
	assert_true(checked > 0, "the game's own files were scanned")


func test_the_lazy_file_loads_only_its_constant_table() -> void:
	# src/app/lazy.gd is the one file that may load a game script by path. Its table must
	# hold constant res://src/ script paths only, written once, and every load must take a
	# path from that table, never a string made at run time.
	var source: String = FileAccess.get_file_as_string(LAZY_FILE)
	assert_true(source.length() > 0, "lazy.gd can be read")
	var table_line: RegEx = RegEx.create_from_string("^\\t&\"[a-z_0-9]+\": \"res://src/[a-z0-9_/]+\\.gd\",$")
	for line: String in source.split("\n"):
		if line.strip_edges().begins_with("#"):
			continue
		if line.contains("res://") and table_line.search(line) == null:
			fail("lazy.gd has a res:// text outside the table: %s" % line.strip_edges())
		if line.contains("ResourceLoader.load"):
			var from_table: bool = line.contains("PATHS[key]") or line.contains("(path,") or line.contains("(path)")
			assert_true(from_table, "a load in lazy.gd takes its path from the table: %s" % line.strip_edges())
		if line.contains("var path") and not line.contains("PATHS[key]"):
			fail("lazy.gd makes a path that is not from the table: %s" % line.strip_edges())
	assert_true(Lazy.PATHS.size() > 0, "the table is not empty")
	for key: StringName in Lazy.PATHS:
		var path: String = Lazy.PATHS[key]
		assert_true(path.begins_with("res://src/") and path.ends_with(".gd"), "%s is a game script path" % key)
		assert_false(path.contains(".."), "%s has no parent folder step" % key)
		assert_true(FileAccess.file_exists(path), "%s exists" % path)
	# Every key used anywhere is in the table.
	var use: RegEx = RegEx.create_from_string("Lazy\\.(?:script|request|is_loaded|has_failed)\\(&\"([a-z_0-9]+)\"\\)")
	for path: String in _scripts():
		if path.get_extension() != "gd" or path == LAZY_FILE or path.begins_with("res://tests/"):
			continue
		for found: RegExMatch in use.search_all(FileAccess.get_file_as_string(path)):
			assert_true(Lazy.PATHS.has(StringName(found.get_string(1))), "%s asks Lazy for a key that is not in the table: %s" % [path, found.get_string(1)])


func test_no_scene_or_resource_holds_a_script() -> void:
	# A script written inside a scene or resource would dodge the checks above.
	for path: String in _scripts():
		if path.get_extension() != "tscn" and path.get_extension() != "tres":
			continue
		if FileAccess.get_file_as_string(path).contains("type=\"GDScript\""):
			fail("%s holds a script; put it in a .gd file" % path)


func test_only_the_links_file_opens_addresses() -> void:
	for path: String in _scripts():
		if path == LINKS_FILE:
			continue
		if FileAccess.get_file_as_string(path).contains("shell_open"):
			fail("%s calls shell_open; only %s may" % [path, LINKS_FILE])


func test_links_opens_only_its_own_addresses() -> void:
	var opened: Array[String] = []
	Links.opener = func(url: String) -> void: opened.append(url)
	Links.open("https://example.com/")
	Links.open(Links.COFFEE_URL + "?x=1")
	assert_eq(opened.size(), 0, "a foreign or altered address is refused")
	Links.open_coffee()
	Links.open_source()
	Links.open_company()
	Links.send_feedback()
	assert_eq(opened.size(), 4)
	assert_eq(opened[0], "https://buymeacoffee.com/playinc")
	assert_true(opened[3].begins_with("mailto:bartbasi@gmail.com?subject="), "feedback goes to the fixed address")
	assert_eq(Links.SOURCE_URL, "https://" + Links.SOURCE_SHOWN, "the shown source address is the opened one")


func test_a_hostile_device_name_cannot_change_the_feedback_draft() -> void:
	var url: String = Links.feedback_url("1", "x&cc=a@b.c?to=z#frag\r\nBcc: d@e.f")
	assert_true(url.begins_with("mailto:bartbasi@gmail.com?subject="), "still the fixed address")
	assert_eq(url.count("?"), 1, "one query mark")
	assert_eq(url.count("&"), 1, "one separator, before the body")
	assert_eq(url.count("@"), 1, "one address")
	assert_false(url.contains("\r") or url.contains("\n") or url.contains("#"), "no raw line break or fragment")


func _scripts() -> PackedStringArray:
	var files: PackedStringArray = PackedStringArray()
	_collect("res://", files)
	return files


func _collect(dir_path: String, out: PackedStringArray) -> void:
	for sub_dir: String in DirAccess.get_directories_at(dir_path):
		var sub_path: String = dir_path.path_join(sub_dir)
		if (dir_path == "res://" and SKIPPED_ROOT_DIRS.has(sub_dir)) or sub_path == OWN_DIR:
			continue
		_collect(sub_path, out)
	for file_name: String in DirAccess.get_files_at(dir_path):
		if SCANNED.has(file_name.get_extension()):
			out.append(dir_path.path_join(file_name))
