# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Proves the music steps back under the win fanfare while it really plays: a steady tone plays on
## the park music bus through the real director, and the bus level is read before, during and after the fanfare.
##   bash scripts/cpu.sh 115 --path . --script res://tests/audio/report_duck.gd


func _initialize() -> void:
	_run()


## The bus meter falls slowly, so wait for it to settle and then take the last readings.
func _level_db(bus: int) -> float:
	var last: PackedFloat64Array = PackedFloat64Array()
	for k: int in 40:
		await process_frame
		OS.delay_msec(20)
		last.append(AudioServer.get_bus_peak_volume_left_db(bus, 0))
	var sum: float = 0.0
	for k: int in range(30, 40):
		sum += last[k]
	return sum / 10.0


func _run() -> void:
	var d: AudioDirector = AudioDirector.new()
	d.auto_build = false
	root.add_child(d)
	await process_frame
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	var data: PackedByteArray = PackedByteArray()
	data.resize(22050 * 2 * 2)
	for i: int in 22050 * 2:
		data.encode_s16(i * 2, int(sin(TAU * 440.0 * float(i) / 22050.0) * 12000.0))
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = 22050 * 2
	d._music.stream = wav
	d._music.play()
	var bus: int = AudioServer.get_bus_index(AudioDirector.PARK_MUSIC_BUS)
	print("music playing: ", d._music.playing)
	for i: int in 60:
		d._run_music(0.1)
	var before: float = await _level_db(bus)
	d._fanfare(true)
	print("duck set to ", d._fanfare_duck)
	d._run_music(0.01)
	var during: float = await _level_db(bus)
	for i: int in 50:
		d._run_music(0.1)
	var after: float = await _level_db(bus)
	print("player volume now %.1f dB, playing %s" % [d._music.volume_db, d._music.playing])
	print("DUCK park music bus: before %.1f dB, during the fanfare %.1f dB (step back %.1f dB), after %.1f dB" % [before, during, before - during, after])
	d._music.stop()
	root.remove_child(d)
	d.free()
	quit(0)
