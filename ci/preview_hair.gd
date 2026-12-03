extends SceneTree
## Head close-ups of every hair style: godot --script res://ci/preview_hair.gd -- <out_dir>

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var root3d := Node3D.new()
	root.add_child(root3d)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(1.0, 0.92, 0.94)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.8, 0.92)
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	root3d.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-35), deg_to_rad(-25), 0)
	sun.light_energy = 0.8
	root3d.add_child(sun)
	var colors := [1, 0, 2, 5, 4, 3]
	for k in Avatar.HAIR_STYLES.size():
		var a := Avatar.new()
		root3d.add_child(a)
		a.apply_look({"hair": Avatar.HAIR_STYLES[k], "hair_color": Avatar.HAIR_COLORS[colors[k]], "skin": k % 4,
			"eyes": k % 4, "top_color": Avatar.PALETTE[(k * 5) % 12]})
		a.position = Vector3((k % 3 - 1) * 0.85, -0.85 * (k / 3), 0)
		a.rotation.y = PI + (0.0 if k % 2 == 0 else 0.5)
	var cam := Camera3D.new()
	root3d.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.75
	cam.position = Vector3(0, 0.45, 5.0)
	for k in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/hair_front.jpg", 0.9)
	for n in root3d.get_children():
		if n is Avatar:
			n.rotation.y += 2.4
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/hair_back.jpg", 0.9)
	for n in root3d.get_children():
		if n is Avatar:
			n.rotation.y = PI / 2
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/hair_side.jpg", 0.9)
	quit()
