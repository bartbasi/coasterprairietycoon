# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
class_name SoundCache
extends RefCounted
## Keeps finished sounds on the device, so only the first launch has to make them.
## One file per sound: a short header, then the raw 16 bit samples.
##
## The header is: "CSND", the version, the sample rate, a flag byte (1 for a loop), the byte count and a
## SHA-256 of the samples. A file is read as plain bytes. Anything wrong with it (short, long, foreign,
## another version, a bad sum) is refused and the sound is made again. Nothing in it can create an object.
##
## Change VERSION whenever a recipe changes, or its sound would stay old on devices that have a cache.

const VERSION: int = 18
const MAGIC: PackedByteArray = [0x43, 0x53, 0x4E, 0x44]
const HEADER_BYTES: int = 4 + 4 + 4 + 1 + 4 + 32
## Far ceilings: the longest sound is a tune of about 4 MB.
const MAX_DATA_BYTES: int = 16 * 1024 * 1024
const MIN_RATE: int = 4000
const MAX_RATE: int = 48000
## The whole cache stays under this. When a write takes it over, the oldest files go first.
const MAX_TOTAL_BYTES: int = 60 * 1024 * 1024
const GAME_DIR: String = "user://cache/audio"
const DEV_DIR: String = "user://dev/cache/audio"

## Tests set this to a folder of their own so a player's cache is never touched.
static var dir_override: String = ""


## Where the cache lives. The exported game has its own folder, a run from the editor, a test or a tool has another.
static func default_dir() -> String:
	if not dir_override.is_empty():
		return dir_override
	return GAME_DIR if OS.has_feature("template") else DEV_DIR


static func _path(dir: String, name: String) -> String:
	return dir.path_join(name + ".snd")


## Reads a sound. Returns null when there is no file or the file cannot be trusted.
static func load_sound(dir: String, name: String) -> AudioStreamWAV:
	if dir.is_empty() or not name.is_valid_filename():
		return null
	var path: String = _path(dir, name)
	if not FileAccess.file_exists(path):
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var size: int = file.get_length()
	if size <= HEADER_BYTES or size > HEADER_BYTES + MAX_DATA_BYTES:
		return null
	var bytes: PackedByteArray = file.get_buffer(size)
	file.close()
	if bytes.size() != size or bytes.slice(0, 4) != MAGIC:
		return null
	if int(bytes.decode_u32(4)) != VERSION:
		return null
	var rate: int = int(bytes.decode_u32(8))
	var flags: int = bytes[12]
	var count: int = int(bytes.decode_u32(13))
	if rate < MIN_RATE or rate > MAX_RATE or flags > 1:
		return null
	if count < 2 or count % 2 != 0 or count != size - HEADER_BYTES:
		return null
	var data: PackedByteArray = bytes.slice(HEADER_BYTES)
	if bytes.slice(17, 49) != _sum(bytes.slice(0, 17), data):
		return null
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = false
	wav.mix_rate = rate
	wav.data = data
	if flags == 1:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count / 2
	return wav


## Writes a sound, through a temp file and a rename. Returns false when it could not.
static func save_sound(dir: String, name: String, wav: AudioStreamWAV) -> bool:
	if dir.is_empty() or not name.is_valid_filename() or wav == null:
		return false
	var data: PackedByteArray = wav.data
	if data.size() < 2 or data.size() > MAX_DATA_BYTES or data.size() % 2 != 0:
		return false
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var head: PackedByteArray = PackedByteArray()
	head.resize(HEADER_BYTES)
	for i: int in 4:
		head[i] = MAGIC[i]
	head.encode_u32(4, VERSION)
	head.encode_u32(8, wav.mix_rate)
	head[12] = 1 if wav.loop_mode != AudioStreamWAV.LOOP_DISABLED else 0
	head.encode_u32(13, data.size())
	var sum: PackedByteArray = _sum(head.slice(0, 17), data)
	for i: int in 32:
		head[17 + i] = sum[i]
	var path: String = _path(dir, name)
	var temp: String = "%s.%d.tmp" % [path, OS.get_process_id()]
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_buffer(head)
	file.store_buffer(data)
	file.flush()
	var ok: bool = file.get_error() == OK
	file.close()
	if ok and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	if ok:
		ok = DirAccess.rename_absolute(temp, path) == OK
	if not ok and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)
	return ok


## Removes the oldest files until the folder holds at most max_bytes. Returns how many files went.
static func trim(dir: String, max_bytes: int = MAX_TOTAL_BYTES) -> int:
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return 0
	var names: PackedStringArray = PackedStringArray()
	var times: Array[int] = []
	var sizes: Array[int] = []
	var total: int = 0
	for file_name: String in DirAccess.get_files_at(dir):
		if not file_name.ends_with(".snd"):
			continue
		var path: String = dir.path_join(file_name)
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var size: int = f.get_length()
		f.close()
		names.append(file_name)
		times.append(FileAccess.get_modified_time(path))
		sizes.append(size)
		total += size
	var gone: int = 0
	while total > max_bytes and not names.is_empty():
		var oldest: int = 0
		for i: int in range(1, names.size()):
			if times[i] < times[oldest] or (times[i] == times[oldest] and names[i] < names[oldest]):
				oldest = i
		DirAccess.remove_absolute(dir.path_join(names[oldest]))
		total -= sizes[oldest]
		names.remove_at(oldest)
		times.remove_at(oldest)
		sizes.remove_at(oldest)
		gone += 1
	return gone


## Removes every cached sound in a folder. For tests and for a reset.
static func clear(dir: String) -> void:
	if dir.is_empty() or not DirAccess.dir_exists_absolute(dir):
		return
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.ends_with(".snd") or file_name.ends_with(".tmp"):
			DirAccess.remove_absolute(dir.path_join(file_name))


## SHA-256 over the first 17 header bytes and the samples, so a changed rate or flag is caught too.
static func _sum(head: PackedByteArray, data: PackedByteArray) -> PackedByteArray:
	var ctx: HashingContext = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(head)
	ctx.update(data)
	return ctx.finish()
