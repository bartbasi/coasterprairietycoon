# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/base_test.gd"
## Keeps SoundCache.VERSION honest. A sound kept on a phone is only replaced when the version changes,
## so a changed recipe with the same version would play the old sound for ever. This test hashes the
## files that make the sounds and fails when they changed and the version did not move with them.

const FILES: PackedStringArray = [
	"res://src/audio/sound_recipes.gd",
	"res://src/audio/fair_sounds.gd",
	"res://src/audio/synth.gd",
	"res://src/audio/sound_bank.gd",
	"res://src/audio/tunes.gd",
	"res://src/audio/show_music.gd",
	"res://src/audio/show_scores.gd",
	"res://src/audio/ride_music.gd",
	"res://src/audio/family_sounds.gd",
]
## The version these files were last checked with, and their hash.
const PINNED_VERSION: int = 18
const PINNED_HASH: String = "101865f2eaea8de9"


static func digest() -> String:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for path: String in FILES:
		var text: String = FileAccess.get_file_as_string(path).replace("\r\n", "\n")
		ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode().substr(0, 16)


func test_the_cache_version_moves_when_a_recipe_changes() -> void:
	var now: String = digest()
	print("audio: recipe files hash %s, cache version %d" % [now, SoundCache.VERSION])
	assert_eq(SoundCache.VERSION, PINNED_VERSION, "SoundCache.VERSION is %d but PINNED_VERSION in tests/audio/test_audio_version.gd is %d. Change them together." % [SoundCache.VERSION, PINNED_VERSION])
	if now != PINNED_HASH:
		fail("The sound recipe files changed since the cache version was last set. Raise SoundCache.VERSION in src/audio/sound_cache.gd, then set PINNED_VERSION to it and PINNED_HASH to \"%s\" in tests/audio/test_audio_version.gd. Without that, phones that already have the old sounds keep them." % now)
