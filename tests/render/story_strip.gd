# Coaster Prairie Tycoon. Copyright 2026 Play, Inc.
# Free software under the GNU GPL v3 with additional terms: see LICENSE and NOTICE.
extends SceneTree
## One strip per story scene: its moving part at four moments of its
## motion, seen from inside the scene near the car. Needs a window:
##     bash scripts/gpu.sh 300 --path . --resolution 1280x800 -s res://tests/render/story_strip.gd -- out=<png>

const StoryScenes = preload("res://src/models/trains/story_scenes.gd")
const STORY_SHADER: Shader = preload("res://shaders/story_scene.gdshader")
const CELL: Vector2i = Vector2i(480, 300)
## Where to look in each scene, and the moments to show as fractions of
## the motion's period (seconds).
const LOOK: Dictionary = {
	"dragon": Vector3(1.3, 0.6, -0.2),
	"moon": StoryScenes.MOON_AT,
	"tea": Vector3(-1.3, 0.75, -0.05),
	"boat": Vector3(1.42, 0.7, 0.35),
	"lanterns": Vector3(0.0, 2.75, -0.3),
}
const PERIOD: Dictionary = {"breathe": 4.0, "swing": 12.0, "pour": 4.5, "rock": 4.8, "sway": 7.85}
const MOMENTS: Dictionary = {
	"pour": [0.0, 0.06, 0.2, 0.42],
}

var out: String = "user://story_strip.png"


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	_run.call_deferred()


func _run() -> void:
	var cam: Camera3D = Camera3D.new()
	cam.fov = 58.0
	cam.near = 0.05
	root.add_child(cam)
	cam.make_current()
	var env: WorldEnvironment = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.05, 0.05, 0.12)
	root.add_child(env)
	var sheet: Image = Image.create(CELL.x * 4, CELL.y * StoryScenes.ORDER.size(), false, Image.FORMAT_RGB8)
	var row: int = 0
	for name: String in StoryScenes.ORDER:
		var parts: Dictionary = StoryScenes.build(name)
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = STORY_SHADER
		var lamps: PackedVector4Array = PackedVector4Array()
		var cols: PackedVector4Array = PackedVector4Array()
		var l: Vector4 = parts["lamp"]
		var c: Color = parts["lamp_col"]
		lamps.append(l)
		cols.append(Vector4(c.r, c.g, c.b, c.a))
		for i: int in 4:
			lamps.append(Vector4.ZERO)
			cols.append(Vector4.ZERO)
		mat.set_shader_parameter("lamp_at", lamps)
		mat.set_shader_parameter("lamp_col", cols)
		var scene: Node3D = Node3D.new()
		root.add_child(scene)
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = (parts["still"] as MeshKit).build(false)
		body.material_override = mat
		scene.add_child(body)
		var movers: Array[Array] = []
		for m: Dictionary in parts["movers"]:
			var mi: MeshInstance3D = MeshInstance3D.new()
			mi.mesh = (m["kit"] as MeshKit).build(false)
			mi.material_override = mat
			scene.add_child(mi)
			movers.append([mi, m["at"] as Transform3D, str(m["kind"])])
		var target: Vector3 = LOOK[name]
		cam.look_at_from_position(Vector3(0.0, 1.75, 1.7), target, Vector3.UP)
		for k: int in 4:
			for mv: Array in movers:
				var kind: String = mv[2]
				var frac: Array = MOMENTS.get(kind, [0.0, 0.25, 0.5, 0.75])
				var t: float = float(frac[k]) * float(PERIOD.get(kind, 4.0))
				(mv[0] as MeshInstance3D).transform = (mv[1] as Transform3D) * StoryScenes.motion(kind, t, 1.0)
			for f: int in 3:
				await process_frame
			await RenderingServer.frame_post_draw
			var img: Image = root.get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(k * CELL.x, row * CELL.y))
		scene.queue_free()
		row += 1
		print("STRIP %s done" % name)
	sheet.save_png(out)
	print("STRIP saved %s" % out)
	quit(0)
