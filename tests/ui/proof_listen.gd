# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## Not a test. Proves the Listen button of the Program and Music card with the
## real audio director: a tune starts, the park music steps back, and the
## listen stops when the page closes.
##   bash scripts/gpu.sh 115 --path . --script res://tests/ui/proof_listen.gd

const Fx: GDScript = preload("res://tests/track/track_fixtures.gd")


class Holder extends Control:
	var audio: AudioDirector


func _initialize() -> void:
	_run()


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _run() -> void:
	var holder: Holder = Holder.new()
	holder.audio = AudioDirector.new()
	root.add_child(holder)
	root.add_child(holder.audio)
	await _frames(30)
	var park: Park = Fx.park(64)
	var made: CommandResult = park.execute(RideArea.ride_place("carousel", 20, 20, 0))
	var ride: Ride = park.rides.ride(int(made.data.get("id", 0)))
	var style: UiRideStyle = UiRideStyle.new(ride, ride.def, Callable(), park)
	holder.add_child(style)
	await _frames(10)
	var d: AudioDirector = holder.audio
	var before: float = d._music.volume_db
	style.listen_to(2)
	var started: int = d.auditioning()
	var waited: int = 0
	while not d._audition_player.playing and waited < 900:
		await process_frame
		waited += 1
	await _frames(90)
	var during: float = d._music.volume_db
	print("PROOF started tune index ", started, ", player playing ", d._audition_player.playing, " after ", waited, " frames")
	print("PROOF park music %.1f dB before, %.1f dB during the listen" % [before, during])
	holder.remove_child(style)
	style.free()
	await _frames(5)
	print("PROOF after the page closed: auditioning ", d.auditioning(), ", player playing ", d._audition_player.playing)
	var ok: bool = started == 2 and during < before and d.auditioning() == -1 and not d._audition_player.playing
	print("PROOF ", "ok" if ok else "FAILED")
	quit(0 if ok else 1)
