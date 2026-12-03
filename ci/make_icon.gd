extends SceneTree
## Renders the app icon (a resident's smiling face) to res://art/icon.png:
## godot --path . --resolution 512x512 --script res://ci/make_icon.gd

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var root3d := Node3D.new()
	root.add_child(root3d)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.84, 0.98)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.85, 0.95)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-30), deg_to_rad(-20), 0)
	sun.light_energy = 0.8
	root3d.add_child(sun)
	# A soft green hill behind the head.
	var hill := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 1.6
	hm.height = 3.2
	hill.mesh = hm
	hill.material_override = Avatar.mat(Color(0.55, 0.85, 0.55))
	hill.position = Vector3(0, -1.05, -1.2)
	root3d.add_child(hill)
	var a := Avatar.new()
	root3d.add_child(a)
	a.apply_look({"skin": 1, "eyes": 0, "hair": "bob", "hair_color": Avatar.HAIR_COLORS[2], "hat": "cat",
		"top": "hoodie", "top_color": Avatar.PALETTE[3]})
	a.rotation.y = PI
	var cam := Camera3D.new()
	root3d.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.88
	cam.position = Vector3(0, 0.84, 3.0)
	for k in 12:
		await process_frame
	a.set_process(false)
	a.blink = 3.0
	a.pose(0.0)
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	img.save_png("res://art/icon.png")
	quit()
