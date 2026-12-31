# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Writes three short listening files for the owner, each with a text file of the times:
##   ride_tunes.wav  the six ride tunes, 14 seconds of each, then the seam of each loop
##   families.wav    the nine new ride families, two passes of each, as the park plays them
##   effects.wav     scenery sounds, track effects, rider voices, and the mister
## It also measures every sound: peak, clipped samples, the jump at the loop seam, loudness, and prints a table.
##   bash scripts/cpu.sh 600 --path . --script res://tests/audio/make_listening.gd -- out=<folder>

const OUT_RATE: int = 22050
const CLIP: float = 0.99


func _initialize() -> void:
	var dir: String = OS.get_environment("TEMP").path_join("coaster_listening")
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("out="):
			dir = arg.substr(4)
	DirAccess.make_dir_recursive_absolute(dir)
	_tunes(dir)
	_families(dir)
	_effects(dir)
	quit(0)


func _tunes(dir: String) -> void:
	var mix: PackedFloat32Array = PackedFloat32Array()
	var notes: PackedStringArray = PackedStringArray()
	var t0: int = Time.get_ticks_usec()
	var rows: PackedStringArray = PackedStringArray()
	for i: int in RideMusic.count():
		var tune: PackedFloat32Array = RideMusic.make(i)
		rows.append(_measure(RideMusic.NAMES[i], tune, RideMusic.RATE, true))
		var up: PackedFloat32Array = _up(tune, RideMusic.RATE)
		notes.append("%6.1f s  %d. %s (%.0f s loop, first 14 s)" % [float(mix.size()) / OUT_RATE, i + 1, RideMusic.NAMES[i], float(tune.size()) / RideMusic.RATE])
		mix.append_array(up.slice(0, mini(up.size(), 14 * OUT_RATE)))
		mix.append_array(_silence(0.8))
	notes.append("%6.1f s  THE LOOP SEAMS. The last 2 s of each tune then its first 2 s, so the join is heard." % [float(mix.size()) / OUT_RATE])
	for i: int in RideMusic.count():
		var up: PackedFloat32Array = _up(RideMusic.make(i), RideMusic.RATE)
		mix.append_array(up.slice(up.size() - 2 * OUT_RATE, up.size()))
		mix.append_array(up.slice(0, 2 * OUT_RATE))
		mix.append_array(_silence(0.5))
	print("six tunes made in %.0f ms" % (float(Time.get_ticks_usec() - t0) / 1000.0))
	_write(dir, "ride_tunes", mix, notes, rows)


func _families(dir: String) -> void:
	var mix: PackedFloat32Array = PackedFloat32Array()
	var notes: PackedStringArray = PackedStringArray()
	var rows: PackedStringArray = PackedStringArray()
	for name: String in FamilySounds.NAMES:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 99
		var buf: PackedFloat32Array = FamilySounds.make(name, rng)
		rows.append(_measure(name, buf, FamilySounds.RATE, true))
		# As the park plays it: half the rate, two passes.
		var half: PackedFloat32Array = SoundBank._halve(buf)
		var pass_two: PackedFloat32Array = _up(half, FamilySounds.RATE / 2)
		notes.append("%6.1f s  %s (two passes of the loop)" % [float(mix.size()) / OUT_RATE, name])
		mix.append_array(pass_two)
		mix.append_array(pass_two)
		mix.append_array(_silence(0.6))
	_write(dir, "families", mix, notes, rows)


func _effects(dir: String) -> void:
	var mix: PackedFloat32Array = PackedFloat32Array()
	var notes: PackedStringArray = PackedStringArray()
	var rows: PackedStringArray = PackedStringArray()
	var items: Array[Array] = [
		["rooster", "A rooster at dawn"], ["moo", "A moo, hay cart tapped"], ["clock_chime", "The clock tower chimes"],
		["fountain_burst", "A tapped fountain bursts"], ["sail_whirl", "Windmill sails spin"], ["leaf_fall", "Leaves from a tapped tree"],
		["hedge_rustle", "Hedge animal rustles"], ["fun_boing", "A statue hops"], ["foghorn", "Lighthouse horn"],
		["fx_jets", "Track effect: water jets"], ["fx_fog", "Track effect: fog"], ["fx_confetti", "Track effect: confetti"],
		["fx_rings", "Track effect: light rings"], ["fx_horn", "Sound box: horn"], ["fx_whoosh", "Sound box: whoosh"],
		["fx_roar", "Sound box: roar"], ["fx_chimes", "Sound box: chimes"],
	]
	for item: Array in items:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 24601
		var name: String = item[0]
		var buf: PackedFloat32Array = SoundRecipes.make(name, rng) if SoundRecipes.names().has(name) else FairSounds.make(name, rng)
		rows.append(_measure(name, buf, 22050, false))
		notes.append("%6.1f s  %s" % [float(mix.size()) / OUT_RATE, item[1]])
		mix.append_array(buf)
		mix.append_array(_silence(1.0))
	var hiss: PackedFloat32Array = FairSounds.make("mister_hiss", RandomNumberGenerator.new())
	rows.append(_measure("mister_hiss", hiss, 22050, true))
	notes.append("%6.1f s  The mister's hiss, at the soft level it has in the park" % [float(mix.size()) / OUT_RATE])
	for k: int in 3:
		for i: int in hiss.size():
			mix.append(hiss[i] * 0.4)
	_write(dir, "effects", mix, notes, rows)


## One line of numbers for a sound. A seam jump much bigger than the neighbour steps would click.
func _measure(name: String, buf: PackedFloat32Array, rate: int, loop: bool) -> String:
	var peak: float = Synth.peak(buf)
	var clipped: int = 0
	var step_max: float = 0.0
	for i: int in buf.size():
		if absf(buf[i]) >= CLIP:
			clipped += 1
		if i > 0:
			step_max = maxf(step_max, absf(buf[i] - buf[i - 1]))
	var seam: float = absf(buf[0] - buf[buf.size() - 1])
	var seam_text: String = "%.3f (largest step inside %.3f)" % [seam, step_max] if loop else "one shot"
	return "%-16s %6.1f s  peak %.2f  clipped %d  rms %.3f  gated %.3f  seam %s%s" % [name, float(buf.size()) / float(rate), peak, clipped, Synth.rms(buf), Synth.gated_rms(buf, rate), seam_text, "  SEAM CLICK" if loop and seam > maxf(0.05, step_max * 1.5) else ""]


func _write(dir: String, base: String, mix: PackedFloat32Array, notes: PackedStringArray, rows: PackedStringArray) -> void:
	var peak: float = Synth.peak(mix)
	var clipped_before: int = 0
	for i: int in mix.size():
		if absf(mix[i]) >= CLIP:
			clipped_before += 1
	if peak > 0.9:
		for i: int in mix.size():
			mix[i] *= 0.9 / peak
	Synth.save_wav_file(mix, OUT_RATE, dir.path_join(base + ".wav"))
	var text: String = "\n".join(notes) + "\n\nMEASUREMENTS (before the file was scaled)\n" + "\n".join(rows) + "\nfile length %.1f s, peak %.2f, samples at or above %.2f: %d\n" % [float(mix.size()) / OUT_RATE, peak, CLIP, clipped_before]
	var f: FileAccess = FileAccess.open(dir.path_join(base + ".txt"), FileAccess.WRITE)
	if f != null:
		f.store_string(text)
		f.close()
	print("== ", base)
	print(text)


func _silence(seconds: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(seconds * OUT_RATE))
	return out


## Linear resample to the file's rate.
func _up(buf: PackedFloat32Array, rate: int) -> PackedFloat32Array:
	var n: int = int(float(buf.size()) * float(OUT_RATE) / float(rate))
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	for i: int in n:
		var pos: float = float(i) * float(rate) / float(OUT_RATE)
		var j: int = int(pos)
		out[i] = lerpf(buf[j], buf[mini(j + 1, buf.size() - 1)], pos - float(j))
	return out
