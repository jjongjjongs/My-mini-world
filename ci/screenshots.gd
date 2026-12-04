extends SceneTree
## Renders screenshots of each place: godot --script res://ci/screenshots.gd -- <out_dir>

var out := ""


func _initialize() -> void:
	call_deferred("run")


func shot(name: String) -> void:
	for k in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out + "/" + name + ".jpg", 0.88)


func run() -> void:
	out = OS.get_cmdline_user_args()[0]
	var s := SaveData.new()
	s.nickname = "하루"
	s.look = {"skin": 1, "hair": "twintails", "hair_color": Avatar.HAIR_COLORS[1], "hat": "flower", "hat_color": Avatar.PALETTE[0],
		"top": "hoodie", "top_color": Avatar.PALETTE[3], "bottom": "skirt", "bottom_color": Avatar.PALETTE[7], "eyes": 1}
	s.coins = 500
	s.furniture = [{"id": "bed", "x": -3.5, "z": -2.5, "rot": 0.0}, {"id": "rug", "x": 0.0, "z": 0.0, "rot": 0.0},
		{"id": "sofa", "x": 0.5, "z": -3.3, "rot": 0.0}, {"id": "table", "x": 0.5, "z": -1.8, "rot": 0.0},
		{"id": "plant", "x": 4.3, "z": -3.3, "rot": 0.0}, {"id": "shelf", "x": -1.6, "z": -3.7, "rot": 0.0},
		{"id": "tv", "x": 3.0, "z": 0.5, "rot": -PI / 2}, {"id": "bear", "x": -4.3, "z": 0.5, "rot": 0.0},
		{"id": "lamp", "x": -2.2, "z": -3.5, "rot": 0.0}, {"id": "bowl", "x": 4.2, "z": 3.0, "rot": 0.0}]
	s.save()
	var main: Node3D = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.hud.joystick.visible = true
	for k in 90:
		await process_frame
	main.player.global_position = Vector3(1.5, 0.1, 6.5)
	main.player.yaw = PI * 0.85
	main.cam_yaw = PI * 0.15
	main.cam_pitch = -0.28
	main.cam_dist = 5.5
	main.send_chat("안녕! 다들 뭐해?")
	for k in 60:
		await process_frame
	main.cam_dist = 11.0
	main.cam_pitch = -0.5
	main.cam_yaw = PI * 0.9
	main.player.global_position = Vector3(4, 0.1, -6)
	for k in 30:
		await process_frame
	await shot("plaza")
	# Fishing from the bridge over the lake.
	var v: Village = main.level
	main.player.global_position = v.lake_c + Vector3(0, 1.4, 0)
	for k in 10:
		await process_frame
	main.update_spots()
	main.do_action()
	main.fishing.timer = 999.0
	for k in 40:
		await process_frame
	await shot("lake")
	main.fishing.stop()
	# Wading off the beach.
	var out := Vector3(cos(1.45), 0, sin(1.45))
	main.player.global_position = out * (Village.R + 9.0) + Vector3(0, 0.5, 0)
	main.player.yaw = atan2(out.x, out.z)
	main.cam_yaw = main.player.yaw
	main.cam_pitch = -0.3
	main.cam_dist = 6.0
	main.cam_yaw = atan2(-out.x, -out.z)
	Input.action_press("move_forward")
	for k in 20:
		await process_frame
	Input.action_release("move_forward")
	main.cam_yaw += PI - 0.5
	for k in 20:
		await process_frame
	await shot("beach")
	# Inside the cafe, holding a drink.
	main.go_to("shop", "0")
	main.player.global_position = Vector3(-0.4, 0.2, 0.8)
	main.player.yaw = PI - 0.4
	main.player.hold("drink")
	for k in 40:
		await process_frame
	await shot("cafe")
	main.player.drop_held()
	main.go_to("home")
	for k in 20:
		await process_frame
	main.cam_yaw = 0.3
	main.cam_pitch = -0.7
	main.cam_dist = 8.5
	await shot("home")
	main.toggle_edit()
	(main.level as Home).select((main.level as Home).items[2])
	for k in 10:
		await process_frame
	await shot("home_edit")
	main.toggle_edit()
	main.go_to("game", "coin")
	main.cam_yaw = 0.0
	for k in 40:
		await process_frame
	await shot("coin")
	main.go_to("game", "jump")
	main.cam_yaw = 0.4
	main.cam_pitch = -0.2
	main.cam_dist = 8.0
	main.player.global_position = Vector3(0, 6.5, 6)
	for k in 40:
		await process_frame
	await shot("jump")
	main.go_to("plaza")
	main.open_creator(false)
	for k in 20:
		await process_frame
	await shot("creator")
	quit()
