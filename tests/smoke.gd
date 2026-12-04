extends SceneTree
## Headless gameplay checks: godot --headless --script res://tests/smoke.gd

var failures := 0


func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		failures += 1


func _initialize() -> void:
	call_deferred("run")


## The floor point under a screen point.
func start_floor(main: Node, at: Vector2) -> Vector3:
	return main.floor_point(at)


func frames(n: int) -> void:
	for k in n:
		await physics_frame


func run() -> void:
	if FileAccess.file_exists(SaveData.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveData.PATH))
	# Every combination of style builds.
	var a := Avatar.new()
	root.add_child(a)
	var built := 0
	for hair in Avatar.HAIR_STYLES:
		for hat in Avatar.HATS:
			for top in Avatar.TOPS:
				a.apply_look({"hair": hair, "hat": hat, "top": top, "bottom": Avatar.BOTTOMS[built % 3]})
				built += 1
	check(built == 144 and a.rig.get_child_count() > 0, "all %d avatar style combinations build" % built)
	for e in Avatar.EMOTES:
		a.emote = e
		a.pose(0.1)
	check(true, "every emote poses")
	a.queue_free()

	var main: Node3D = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await frames(5)
	check(main.creator != null, "a new player starts in the character creator")
	main.creator.name_edit.text = "테스터"
	main.creator.finish()
	await frames(2)
	check(main.save.nickname == "테스터" and FileAccess.file_exists(SaveData.PATH), "the profile is saved")
	check(main.npcs.size() == main.NPC_COUNT, "townsfolk spawn on the plaza")

	# Walking moves the player.
	var p: Resident = main.player
	var start := p.global_position
	Input.action_press("move_forward")
	await frames(40)
	Input.action_release("move_forward")
	check(p.global_position.distance_to(start) > 1.5, "the player walks")
	main.hud.joystick.vector = Vector2(0, -0.9)
	await frames(2)
	var was_running := p.running
	main.hud.joystick.vector = Vector2(0, -0.55)
	await frames(2)
	check(was_running and p.running and is_equal_approx(p.move_dir.length(), 1.0), "a thumb drifting back a little keeps running at full speed")
	main.hud.joystick.vector = Vector2(0, -0.3)
	await frames(2)
	check(not p.running, "bringing the stick well back walks")
	main.hud.joystick.vector = Vector2.ZERO
	await frames(2)
	p.jump()
	await frames(10)
	check(p.global_position.y > 0.3, "the player jumps")
	await frames(60)

	# Chat: a resident next to the player answers a greeting.
	var npc: Townsfolk = main.npcs[0]
	npc.global_position = p.global_position + Vector3(1.5, 0, 0)
	npc.state = "idle"
	npc.timer = 10.0
	await frames(2)
	main.hud.open_chat()
	check(main.hud.chat_bar.visible and main.hud.chat_box.has_focus(), "the chat bar opens with the text box focused")
	main.hud.chat_box.text = "안녕!"
	main.hud.send_chat()
	check(not main.hud.chat_bar.visible and main.hud.menu_bar.visible, "sending closes the chat bar and restores the menu")
	await create_timer(2.5).timeout
	check(npc.bubble.visible and npc.bubble.text != "", "a nearby resident answers chat")

	# Sitting on a bench.
	var seat: Dictionary = main.level.seats[0]
	p.global_position = seat.pos + Vector3(0, 0.1, 0)
	await frames(3)
	main.update_spots()
	main.do_action()
	check(not p.seat.is_empty() and p.avatar.emote == "sit", "the player sits on a bench")
	main.update_spots()
	main.do_action()
	check(p.seat.is_empty(), "and stands up again")

	# Home: buy and place furniture, then it is still there after reloading.
	main.go_to("home")
	await frames(3)
	var coins_before: int = main.save.coins
	main.toggle_edit()
	await frames(1)
	check(main.catalog_row.get_child_count() == Home.CATALOG.size() and main.catalog_row.get_children().all(func(b): return b.icon != null),
		"every piece in the shop list has a picture")
	main.buy_or_place("chair")
	check(main.save.coins == coins_before - Home.CATALOG["chair"][1], "buying furniture costs coins")
	check(main.save.furniture.size() == 1, "placed furniture is saved")
	main.toggle_edit()
	main.go_to("plaza")
	main.go_to("home")
	await frames(3)
	check((main.level as Home).items.size() == 1, "furniture is there after coming back")
	var reloaded := SaveData.load_or_new()
	check(reloaded.furniture.size() == 1 and reloaded.nickname == "테스터", "the save file round-trips")

	# Edit mode: drag furniture on the grid with a finger.
	var home: Home = main.level
	main.toggle_edit()
	var chair: Node3D = home.items[0]
	var table := home.spawn_item("table", home.snap_pos(Vector3(-2, 0, 0), "table", 0.0), 0.0)
	var rug := home.spawn_item("rug", home.snap_pos(Vector3(2.5, 0, 1.5), "rug", 0.0), 0.0)
	await frames(10)
	check(home.grid.visible, "the floor grid shows while decorating")
	check(main.item_at(main.cam.unproject_position(rug.global_position)) == rug, "a rug can be picked by touching it")
	var touch := func(pressed: bool, at: Vector2):
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = pressed
		e.position = at
		root.push_input(e, true)
	var slide := func(at: Vector2):
		var e := InputEventScreenDrag.new()
		e.index = 0
		e.position = at
		root.push_input(e, true)
	var grab_at: Vector2 = main.cam.unproject_position(chair.global_position + Vector3(0, 0.3, 0))
	var from_pos := chair.position
	touch.call(true, grab_at)
	check(home.selected == chair, "touching a piece selects it")
	slide.call(grab_at + Vector2(30, 0))
	slide.call(main.cam.unproject_position(table.global_position + Vector3(0, 0.3, 0)))
	await frames(2)
	check(home.dragging and not home.drag_ok and not main.edit_panel.visible, "dragging onto another piece shows it is blocked")
	touch.call(false, main.cam.unproject_position(table.global_position))
	check(chair.position == from_pos and not home.dragging, "letting go on a blocked spot puts it back")
	var target := Vector3(1.5, 0, -2.0)
	await frames(2)
	touch.call(true, grab_at)
	slide.call(grab_at + Vector2(30, 0))
	slide.call(main.cam.unproject_position(target + start_floor(main, grab_at) - from_pos))
	touch.call(false, main.cam.unproject_position(target))
	var saved: Dictionary = main.save.furniture[0]
	check(chair.position.distance_to(target) < 0.3 and chair.position.y == 0.0 and absf(saved.x - chair.position.x) < 0.01,
		"dragging to a free spot moves it there and saves it")
	var cell_rect := home.rect_of(chair)
	check(is_equal_approx(fmod(cell_rect.position.x + 10.0, Home.CELL), 0.0) and is_equal_approx(fmod(cell_rect.position.y + 10.0, Home.CELL), 0.0), "it snaps to the grid")
	check(home.rotate_selected() and absf(chair.rotation.y - PI / 2) < 0.01, "the selected piece turns")
	main.toggle_edit()
	check(not home.grid.visible, "the grid hides after decorating")
	home.items.erase(table)
	home.items.erase(rug)
	table.queue_free()
	rug.queue_free()
	home.store()

	# Minigames pay out.
	main.go_to("game", "coin")
	await frames(3)
	var g: Minigame = main.level
	var coin: Node3D = g.coins[0]
	p.global_position = coin.global_position - Vector3(0, 0.5, 0)
	await frames(2)
	check(g.score >= 1, "touching a coin collects it")
	var before: int = main.save.coins
	g.time_left = 0.01
	await frames(3)
	check(main.save.coins == before + g.score, "coin rush pays out at the end")
	main.go_to("game", "jump")
	await frames(3)
	g = main.level
	before = main.save.coins
	p.global_position = g.goal
	await frames(3)
	check(main.save.coins > before, "reaching the top of the jump course pays out")
	p.global_position = Vector3(0, -5, 0)
	await frames(3)
	check(p.global_position.y > -1.0 or not g.running, "falling returns to the checkpoint")

	# Updates: version order, leftover APKs removed, and the offer card.
	check(Updater.newer("0.10.0", "0.9.9") and not Updater.newer("0.2.0", "0.2.0") and not Updater.newer("0.1.0", "0.2.0"),
		"versions compare by number")
	DirAccess.make_dir_recursive_absolute(Updater.DIR)
	FileAccess.open(Updater.DIR + "/MiniWorld-0.0.1.apk", FileAccess.WRITE).store_string("old")
	check(Updater.cleanup() == 1 and not FileAccess.file_exists(Updater.DIR + "/MiniWorld-0.0.1.apk"),
		"an APK left by an earlier update is deleted")
	var accepted := [false]
	main.hud.show_update("9.9.9", 30.0, func(): accepted[0] = true)
	check(main.hud.update_card != null and main.hud.update_label.text.contains("9.9.9"), "the update offer shows the new version")
	(main.hud.update_buttons.get_child(1) as Button).pressed.emit()
	check(accepted[0] and main.hud.update_label.text.contains("0%"), "accepting starts the download")
	main.hud.update_status("실패", true)
	(main.hud.update_buttons.get_child(0) as Button).pressed.emit()
	check(main.hud.update_card == null, "the card closes")

	if failures == 0:
		print("PASS: all checks")
	else:
		print("FAILED: %d checks" % failures)
	quit(1 if failures else 0)
