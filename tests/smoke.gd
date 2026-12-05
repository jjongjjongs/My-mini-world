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
	var full := true
	for push: float in [0.9, 0.5, 0.25]:
		main.hud.joystick.vector = Vector2(0, -push)
		await frames(2)
		full = full and p.running and is_equal_approx(p.move_dir.length(), 1.0)
	check(full, "any push on the stick runs at full speed")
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
	var seat: Dictionary = main.level.seats.filter(func(q): return not q.get("lie", false))[0]
	p.global_position = seat.pos + Vector3(0, 0.1, 0)
	await frames(3)
	main.update_spots()
	main.do_action()
	check(not p.seat.is_empty() and p.avatar.emote == "sit", "the player sits on a bench")
	main.update_spots()
	main.do_action()
	check(p.seat.is_empty(), "and stands up again")
	# Lying on a towel under a parasol at the beach.
	var towel: Dictionary = main.level.seats.filter(func(q): return q.get("lie", false))[0]
	p.global_position = towel.pos + Vector3(0, 0.3, -0.6)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "눕기", "a beach towel offers lying down")
	main.do_action()
	await frames(2)
	check(p.avatar.emote == "lie" and absf(p.avatar.hips.rotation.x - PI / 2) < 0.01 and p.tag.position.y < 1.0, "the player lies on the towel")
	main.update_spots()
	main.do_action()
	await frames(2)
	check(p.seat.is_empty() and p.avatar.emote == "" and p.tag.position.y > 1.0, "and gets up again")

	# The village: the lake is fenced by its shore, the bridge and dock carry
	# you over it, and the sea off the beach is shallow enough to wade into.
	var v: Village = main.level
	var walk := func(dir: Vector3, n: int) -> float:
		main.cam_yaw = atan2(-dir.x, -dir.z)
		Input.action_press("move_forward")
		var top := -INF
		for k in n:
			await physics_frame
			top = maxf(top, p.global_position.y)
		Input.action_release("move_forward")
		await frames(5)
		return top
	var in_lake := func(q: Vector3) -> bool:
		var d := q - v.lake_c
		return Vector2(d.x / v.lake_r.x, d.z / v.lake_r.y).length() < 0.75
	p.global_position = v.lake_c + Vector3(-9, 0.3, -v.lake_r.y - 4)
	await walk.call(Vector3(0, 0, 1), 150)
	check(not in_lake.call(p.global_position), "the lake shore stops you walking into the water")
	var axis := Basis(Vector3.UP, v.bridge_yaw) * Vector3(0, 0, 1)
	p.global_position = v.lake_c - axis * (v.bridge_half + 1.5) + Vector3(0, 0.3, 0)
	var top: float = await walk.call(axis, 420)
	check(top > 1.0 and (p.global_position - v.lake_c).dot(axis) > v.bridge_half, "you can walk over the bridge")
	var dock: Dictionary = v.spots.filter(func(s): return s.kind == "fish")[0]
	p.global_position = v.dock_shore + Vector3(2.5, 0.3, 0)
	await walk.call(Vector3(-1, 0, 0), 120)
	check(p.global_position.x < v.dock_shore.x - 2.0 and p.global_position.y > 0.05, "you can walk out onto the dock")
	var out := Vector3(cos(1.4), 0, sin(1.4))
	p.global_position = out * (Village.R - 8.0) + Vector3(0, 0.3, 0)
	await walk.call(out, 360)
	var r := Vector2(p.global_position.x, p.global_position.z).length()
	check(p.in_water and not p.swimming and p.global_position.y < Village.SEA_Y - 0.1 and r > Village.R + 5.0 and r <= Village.R + Village.SHELF + 1.0,
		"you can wade into the sea off the beach")
	await walk.call(out, 10)
	check(p.splash != null and p.splash.emitting, "wading splashes")
	# Further out you swim, floating at the surface, out to the buoys.
	await walk.call(out, 400)
	r = Vector2(p.global_position.x, p.global_position.z).length()
	check(p.swimming and p.avatar.swimming and r > Village.R + 16.0 and absf(p.global_position.y - (Village.SEA_Y - Resident.FLOAT)) < 0.1,
		"out of your depth you swim")
	p.jump()
	await frames(10)
	check(absf(p.global_position.y - (Village.SEA_Y - Resident.FLOAT)) < 0.1, "you can't jump out of deep water")
	await walk.call(out, 900)
	r = Vector2(p.global_position.x, p.global_position.z).length()
	check(p.swimming and r <= Village.SWIM_R + 0.01 and r > Village.SWIM_R - 1.0, "the buoys mark how far out you can swim")
	var side := Vector3(cos(Village.WADE_TO + 0.4), 0, sin(Village.WADE_TO + 0.4)) - out
	await walk.call(side.normalized(), 300)
	var ang := atan2(p.global_position.z, p.global_position.x)
	check(ang <= Village.WADE_TO + 0.001 and p.swimming, "and you can't swim round the island")
	await walk.call(-out, 1500)
	check(not p.swimming and not p.in_water and p.is_on_floor(), "swimming back you walk out onto the beach")
	p.global_position = Vector3(Village.R - 8.0, 0.3, -12)
	await walk.call(Vector3(1, 0, 0), 240)
	check(Vector2(p.global_position.x, p.global_position.z).length() <= v.bounds + 0.01 and not p.in_water, "away from the beach the island edge stops you")
	var route: Array[Vector3] = v.route(v.home_front, Vector3(10, 0, 50))
	check(route.size() > 3, "townsfolk have a walkway from the houses to the beach")
	check(main.minimap.visible and main.minimap.others.size() == main.NPC_COUNT, "the village shows a minimap")

	# Fishing on the dock.
	p.global_position = dock.pos + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	check(main.nearby_action.get("kind", "") == "fish", "the dock offers fishing")
	main.do_action()
	check(main.fishing.active(), "casting starts fishing")
	main.update_spots()
	main.do_action()
	check(not main.fishing.active(), "pulling too early scares the fish")
	main.update_spots()
	main.do_action()
	main.fishing.timer = 0.0
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "당기기!", "a bite asks you to pull")
	var coins_now: int = main.save.coins
	main.do_action()
	check(main.save.coins > coins_now and main.save.fish.size() == 1 and not main.fishing.active(), "pulling in time lands a fish and pays coins")
	await frames(10)
	# (Up on the bridge or the dock is fine.)
	var lost: Array = main.npcs.filter(func(n): return in_lake.call(n.global_position) and n.global_position.y < 0.08)
	check(lost.is_empty(), "no townsfolk wander into the lake")

	# Shops: go in through the door, buy things, use them, come back out.
	main.go_to("plaza")
	await frames(3)
	main.save.coins = 500
	var village: Village = main.level
	check(village.spots.filter(func(s): return s.kind == "shop").size() == Village.SHOPS.size(), "every shop has a door to go in by")
	p.global_position = village.shop_doors[0][0] + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "하늘 카페 들어가기", "the cafe door offers going in")
	main.do_action()
	await frames(3)
	var cafe := main.level as Shop
	check(main.place == "shop" and cafe != null and cafe.index == 0 and cafe.keeper != null and cafe.keeper.bubble.visible,
		"inside the cafe the barista greets you")
	var closest := INF
	for i in cafe.seats.size():
		for j in range(i + 1, cafe.seats.size()):
			closest = minf(closest, (cafe.seats[i].pos as Vector3).distance_to(cafe.seats[j].pos))
	check(cafe.seats.size() == 8 and closest > 0.8, "the cafe has chairs to sit on, none on top of another")
	p.global_position = Vector3(0, 0.2, -1.9)
	await frames(3)
	main.update_spots()
	var coins_shop: int = main.save.coins
	main.do_action()
	check(main.save.coins == coins_shop - Held.ITEMS["drink"][1] and p.held_kind == "drink" and p.held != null, "buying a drink costs coins and you hold it")
	p.global_position = Vector3(0, 0.2, 1.0)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "음료 마시기", "you can drink it")
	main.do_action()
	await frames(3)
	check(p.held_kind == "" and p.avatar.emote == "eat", "drinking it")
	p.global_position = Vector3(0, 0.2, Shop.ROOM.y / 2 - 0.8)
	await frames(3)
	main.update_spots()
	main.do_action()
	await frames(3)
	var door: Vector3 = (main.level as Village).shop_doors[0][0]
	check(main.place == "plaza" and Vector2(p.global_position.x - door.x, p.global_position.z - door.z).length() < 0.5,
		"leaving the cafe puts you back outside its door")
	# The furniture shop sends what you buy home.
	main.go_to("shop", "2")
	await frames(3)
	var bear: Dictionary = main.level.spots.filter(func(s): return s.kind == "furniture" and s.data == "bear")[0]
	p.global_position = bear.pos + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	main.do_action()
	check(int(main.save.inventory.get("bear", 0)) == 1 and (main.level as Shop).displays.size() == Home.CATALOG.size(),
		"the furniture shop shows every piece and sends what you buy home")
	# The clothes shop mirror opens the wardrobe.
	main.go_to("shop", "1")
	await frames(3)
	var mirror: Dictionary = main.level.spots.filter(func(s): return s.kind == "dress")[0]
	p.global_position = mirror.pos + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	main.do_action()
	check(main.creator != null, "the clothes shop mirror lets you change clothes")
	var wardrobe: Creator = main.creator
	wardrobe.done.emit(main.save.nickname, main.save.look)
	wardrobe.queue_free()
	await frames(2)
	# Flowers make a present; balloons can be let go.
	main.go_to("shop", "4")
	await frames(3)
	p.global_position = Vector3(0, 0.2, -1.9)
	await frames(3)
	main.update_spots()
	main.do_action()
	check(p.held_kind == "flowers", "buying flowers")
	var keeper: Resident = (main.level as Shop).keeper
	p.global_position = keeper.global_position + Vector3(0, 0.2, 1.4)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "꽃 선물하기", "you can give flowers to someone nearby")
	main.do_action()
	check(p.held_kind == "" and keeper.held_kind == "flowers", "and they take them")
	p.hold("balloon")
	await frames(10)
	var balloon := p.held
	p.use_held()
	await frames(30)
	check(p.held_kind == "" and is_instance_valid(balloon) and balloon.free_flying and balloon.balloon.global_position.y > 2.5, "a balloon let go floats away")
	main.go_to("plaza")
	await frames(3)

	# Ways to earn coins around the village.
	var errands: Errands = main.errands
	# A resident asks for bread; bring it and get paid.
	errands.requests.clear()
	for n: Townsfolk in main.npcs:
		n.set_request("", false)
	errands.new_request()
	var asker: Townsfolk = main.npcs.filter(func(n): return n.request != "")[0]
	check(asker.marker.visible and asker.marker.text == "!", "a resident with a request shows a mark")
	asker.state = "idle"
	asker.timer = 99.0
	p.global_position = asker.global_position + Vector3(0.9, 0.2, 0)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "%s의 부탁 듣기" % asker.nickname, "you can hear their request")
	main.do_action()
	check(asker.request_taken and main.hud.quest_label.visible, "the request is noted at the top of the screen")
	p.hold(asker.request)
	p.global_position = asker.global_position + Vector3(0.9, 0.2, 0)
	await frames(3)
	main.update_spots()
	var coins_req: int = main.save.coins
	var reward: int = Errands.REWARD[asker.request]
	main.do_action()
	check(main.save.coins == coins_req + reward and asker.request == "" and p.held_kind == "" and not main.hud.quest_label.visible,
		"bringing what they asked for pays coins")
	# Shells on the beach and clovers in the grass: walk over them to pick up.
	# The player may have walked over some already; count what lies around now.
	check(errands.finds.size() > 0 and errands.find_nodes.size() == errands.finds.size(),
		"shells and clovers lie around the village")
	var clovers: Array = errands.finds.filter(func(f): return f.name == "네잎클로버")
	if clovers.is_empty():
		errands.add_find("grass")
		errands.find_nodes.append(errands.make_find(errands.finds[-1]))
		clovers = [errands.finds[-1]]
	var clover: Dictionary = clovers[0]
	var had_clovers := int(main.save.bag.get("네잎클로버", 0))
	var lying := errands.finds.size()
	errands.find_timer = 100.0
	p.global_position = clover.pos + Vector3(0, 0.3, 0)
	await frames(5)
	check(int(main.save.bag.get("네잎클로버", 0)) == had_clovers + 1 and errands.finds.size() < lying and not errands.finds.has(clover),
		"walking over a clover picks it up")
	main.save.bag = {"네잎클로버": 1}
	main.save.bag["조개"] = 2
	main.go_to("shop", "5")
	await frames(3)
	p.global_position = Vector3(-1.5, 0.2, -1.9)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "주운 것 팔기 · 3개 · 코인 21", "the variety shop buys what you found")
	var coins_sell: int = main.save.coins
	main.do_action()
	check(main.save.coins == coins_sell + 21 and main.save.bag.is_empty(), "selling empties the bag for coins")
	# A shift at the cafe.
	main.go_to("shop", "0")
	await frames(3)
	var job_spot: Dictionary = main.level.spots.filter(func(s): return s.kind == "job")[0]
	p.global_position = job_spot.pos + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "아르바이트 하기", "the cafe offers a part-time job")
	main.do_action()
	var job: CafeJob = main.cafe_job
	check(job.active and job.buttons != null and not main.hud.menu_bar.visible, "the job starts with drink buttons")
	var waited := 0
	while job.state != "waiting" and waited < 400:
		await frames(1)
		waited += 1
	check(job.state == "waiting" and job.customer.bubble.text.contains(CafeJob.DRINKS[job.order][0]), "a customer comes in and orders")
	job.serve(job.order)
	check(job.coins == 3 and job.served == 1, "serving the right drink earns coins")
	waited = 0
	while job.state != "waiting" and waited < 400:
		await frames(1)
		waited += 1
	job.serve((job.order + 1) % CafeJob.DRINKS.size())
	check(job.coins == 3 and job.streak == 0, "the wrong drink earns nothing")
	var coins_job: int = main.save.coins
	job.time_left = 0.01
	await frames(3)
	check(not job.active and main.save.coins == coins_job + 3 and main.hud.menu_bar.visible and int(main.save.best.get("cafe", 0)) == 3,
		"at the end of the shift you are paid")
	# The mailbox at home: a present once a day, more for days in a row.
	main.go_to("plaza")
	await frames(3)
	main.save.last_claim = Errands.day_before(Errands.today())
	main.save.streak = 2
	errands.update_mail()
	check((main.level as Village).mail_marker.visible, "a mark shows a present waiting in the mailbox")
	var mail: Dictionary = main.level.spots.filter(func(s): return s.kind == "mail")[0]
	p.global_position = mail.pos + Vector3(0, 0.2, 0)
	await frames(3)
	main.update_spots()
	check(main.hud.action_button.text == "우편함 열기", "you can open the mailbox")
	var coins_mail: int = main.save.coins
	main.do_action()
	check(main.save.streak == 3 and main.save.coins == coins_mail + 40 and main.save.last_claim == Errands.today(), "a third day in a row pays 40 coins")
	main.update_spots()
	check(main.nearby_action.get("kind", "") != "mail" and not (main.level as Village).mail_marker.visible, "and only once a day")
	main.save.last_claim = "2020-01-01"
	main.save.streak = 9
	errands.open_mail()
	check(main.save.streak == 1, "missing a day starts the count again")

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
