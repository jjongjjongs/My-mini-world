extends SceneTree
## Renders a line-up of avatars: godot --script res://ci/preview_avatars.gd -- <out_dir> [emote]

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var emote: String = args[1] if args.size() > 1 else ""
	var root3d := Node3D.new()
	root.add_child(root3d)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ambient_light_energy = 0.45
	env.environment = e
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-35), 0)
	sun.shadow_enabled = true
	sun.light_energy = 0.85
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	root3d.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(20, 20)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.33, 0.3)
	ground.material_override = gm
	root3d.add_child(ground)
	var looks := [
		{"hair": "short", "top": "tee", "top_color": Avatar.PALETTE[6], "bottom": "pants"},
		{"skin": 0, "hair": "twintails", "hair_color": Avatar.HAIR_COLORS[5], "hat": "flower", "hat_color": Avatar.PALETTE[0], "top": "dress", "top_color": Avatar.PALETTE[3], "eyes": 1},
		{"skin": 3, "hair": "spiky", "hair_color": Avatar.HAIR_COLORS[0], "hat": "cap", "hat_color": Avatar.PALETTE[2], "top": "hoodie", "top_color": Avatar.PALETTE[4], "bottom": "shorts", "bottom_color": Avatar.PALETTE[1]},
		{"skin": 2, "hair": "bun", "hair_color": Avatar.HAIR_COLORS[2], "hat": "cat", "top": "sweater", "top_color": Avatar.PALETTE[5], "bottom": "skirt", "bottom_color": Avatar.PALETTE[7], "eyes": 2},
		{"skin": 1, "hair": "long", "hair_color": Avatar.HAIR_COLORS[0], "hat": "bunny", "hat_color": Avatar.PALETTE[0], "top": "tee", "top_color": Avatar.PALETTE[8], "bottom": "pants", "bottom_color": Avatar.PALETTE[0]},
	]
	var avatars := []
	for k in looks.size():
		var a := Avatar.new()
		root3d.add_child(a)
		a.apply_look(looks[k])
		a.position = Vector3((k - 2) * 0.75, 0, 0)
		a.rotation.y = PI + (k - 2) * 0.15
		if emote != "":
			a.emote = emote if emote != "mix" else Avatar.EMOTES[k]
		avatars.append(a)
	var cam := Camera3D.new()
	root3d.add_child(cam)
	cam.fov = 40
	cam.position = Vector3(0, 0.9, 4.2)
	cam.look_at(Vector3(0, 0.6, 0))
	for k in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/avatars.jpg", 0.9)
	for k in 2:
		var a: Avatar = avatars[k + 1]
		cam.position = a.position + Vector3(0.0, 0.95, 1.4)
		cam.look_at(a.position + Vector3(0, 0.8, 0))
		cam.fov = 30
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out + "/face%d.jpg" % k, 0.9)
	# Side view to check the gait.
	for a in avatars:
		a.speed = 1.4
	cam.position = Vector3(5.0, 0.8, 0)
	cam.fov = 40
	cam.look_at(Vector3(0, 0.6, 0))
	for k in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/walk.jpg", 0.9)
	quit()
