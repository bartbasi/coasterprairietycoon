# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends "res://tests/render/rides_capture.gd"
## The tracked rides at play zoom: the same pictures as rides_capture, but the
## park camera rig is set to zoom=N dp (the little vehicles draw bigger the
## further out it is). From the repo root:
##   bash scripts/gpu.sh 600 --path . --resolution 1280x800 -s res://tests/content/vehicle_sheet.gd -- only=go_karts shots=close size=30 zoom=24


func _look(cam: Camera3D, b: Basis, at: Vector3, size: float) -> void:
	view.camera().set_zoom(float(args.get("zoom", "24")))
	await super._look(cam, b, at, size)
