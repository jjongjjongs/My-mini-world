extends Node3D
## Mini World: a cosy offline social island. Walk around the plaza with the
## townsfolk, chat and emote, decorate your house, and earn coins in the
## minigames to buy furniture.

const NPC_COUNT := 10

var thumbnails: Thumbnails
var updater: Updater
var save: SaveData
var hud: Hud
var player: Resident
var level: World
var place := ""
var npcs: Array[Townsfolk] = []
var sun: DirectionalLight3D
var env: Environment
var cam: Camera3D
var cam_yaw := 0.0
var cam_pitch := -0.32
var cam_dist := 6.0
var editing := false
var edit_panel: Control
var catalog_row: HBoxContainer
var nearby_action := {}
var drag_touches := {}
var press_pos := Vector2.ZERO
var press_moved := 0.0
var mouse_down := false
var creator: Creator
var return_timer := 0.0
var greet_timer := 0.0


func _ready() -> void:
	save = SaveData.load_or_new()
	setup_input()
	setup_environment()
	hud = Hud.new()
	hud.add_to_group("hud")
	add_child(hud)
	hud.jump_pressed.connect(func(): if player: player.jump())
	hud.emote_chosen.connect(do_emote)
	hud.chat_sent.connect(send_chat)
	hud.action_pressed.connect(do_action)
	hud.menu.connect(on_menu)
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 400.0
	add_child(cam)
	player = Resident.new()
	player.setup(save.nickname if save.nickname != "" else "나", save.look)
	add_child(player)
	go_to("plaza")
	refresh_hud()
	setup_updates()
	setup_thumbnails()
	if not save.has_profile():
		open_creator(true)
	elif is_portrait():
		hud.toast("화면을 가로로 돌리면 더 넓게 보여요", 4.0)
	else:
		hud.toast("%s, 미니월드에 온 걸 환영해!" % save.nickname, 3.0)


## Android only: offers a newer release from GitHub and installs it.
func setup_thumbnails() -> void:
	thumbnails = Thumbnails.new()
	add_child(thumbnails)


func setup_updates() -> void:
	updater = Updater.new()
	add_child(updater)
	updater.available.connect(func(version: String, size_mb: float):
		hud.show_update(version, size_mb, updater.download))
	updater.progress.connect(func(f: float):
		hud.update_status("내려받는 중... %d%%" % int(f * 100.0)))
	updater.installing.connect(func():
		hud.update_status("설치 화면에서 '설치'를 눌러 주세요.\n처음이면 '이 출처 허용'을 켜야 해요.", true))
	updater.failed.connect(func(message: String): hud.update_status(message, true))


func setup_input() -> void:
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN], "move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT], "jump": [KEY_SPACE], "chat": [KEY_ENTER], "walk": [KEY_SHIFT],
		"action": [KEY_E], "emote_1": [KEY_1], "emote_2": [KEY_2], "emote_3": [KEY_3], "emote_4": [KEY_4], "emote_5": [KEY_5],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			for k in keys[action]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(action, ev)


func setup_environment() -> void:
	var we := WorldEnvironment.new()
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.42, 0.66, 0.95)
	sm.sky_horizon_color = Color(0.85, 0.9, 1.0)
	sm.ground_horizon_color = Color(0.85, 0.9, 1.0)
	sm.ground_bottom_color = Color(0.45, 0.7, 0.85)
	sm.sun_angle_max = 20.0
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.78, 0.8, 0.92)
	env.ambient_light_energy = 0.5
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.fog_enabled = true
	env.fog_light_color = Color(0.85, 0.9, 1.0)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-30), 0)
	sun.light_energy = 0.78
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.5
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)


# --------------------------------------------------------------- places ---

func go_to(where: String, kind := "") -> void:
	if editing:
		toggle_edit()
	if level != null:
		level.queue_free()
		remove_child(level)
	for n in npcs:
		n.queue_free()
	npcs.clear()
	place = where
	match where:
		"plaza":
			level = World.new()
			add_child(level)
			level.build_plaza()
			spawn_npcs()
			Townsfolk.warm_glyphs(get_tree())
			env.fog_enabled = true
		"home":
			var h := Home.new()
			level = h
			add_child(h)
			h.build_home(save)
			env.fog_enabled = false
		"game":
			var g := Minigame.new()
			level = g
			add_child(g)
			g.build_game(kind, player)
			g.finished.connect(game_over)
			env.fog_enabled = false
			hud.toast("코인을 최대한 많이 모아봐!" if kind == "coin" else "구름을 밟고 꼭대기 별까지 올라가!", 3.0)
	player.stand_up()
	player.avatar.emote = ""
	player.global_position = level.spawn
	player.velocity = Vector3.ZERO
	player.yaw = level.spawn_yaw
	player.bounds = level.bounds
	cam_yaw = level.spawn_yaw
	cam_pitch = -0.6 if where == "home" else -0.32
	cam_dist = 7.0 if where == "home" else 6.0
	hud.home_button.text = "광장으로" if where == "home" else "우리 집"
	hud.home_button.visible = where != "game"
	hud.edit_button.visible = where == "home"
	return_timer = 0.0


func spawn_npcs() -> void:
	var names := Townsfolk.NAMES.duplicate()
	for k in NPC_COUNT:
		var n := Townsfolk.new()
		add_child(n)
		n.setup_npc(level, 100 + k * 17, names[k % names.size()])
		var p: Vector3 = level.wander[(k * 3) % level.wander.size()]
		n.global_position = p + Vector3(randf_range(-1, 1), 0.1, randf_range(-1, 1))
		npcs.append(n)


func game_over(kind: String, coins: int, message: String) -> void:
	save.coins += coins
	save.best[kind] = maxi(int(save.best.get(kind, 0)), coins)
	save.save()
	refresh_hud()
	hud.toast(message, 3.0)
	player.play_emote("cheer")
	return_timer = 3.0


func refresh_hud() -> void:
	hud.set_profile(save.nickname, save.coins)


# ---------------------------------------------------------------- input ---

func _unhandled_input(event: InputEvent) -> void:
	if creator != null:
		return
	if event.is_action_pressed("chat") and not hud.chat_bar.visible:
		hud.open_chat()
		get_viewport().set_input_as_handled()
		return
	if hud.chat_box.has_focus():
		return
	if event.is_action_pressed("jump"):
		player.jump()
	elif event.is_action_pressed("action"):
		do_action()
	for k in 5:
		if event.is_action_pressed("emote_%d" % (k + 1)):
			do_emote(Avatar.EMOTES[k])
	# Camera: drag with a finger (not the joystick one) or the mouse; wheel or pinch zooms.
	if event is InputEventScreenTouch:
		if event.pressed:
			drag_touches[event.index] = event.position
			press_pos = event.position
			press_moved = 0.0
		else:
			drag_touches.erase(event.index)
			if press_moved < 12.0 and editing:
				pick(event.position)
	elif event is InputEventScreenDrag:
		if drag_touches.size() >= 2 and drag_touches.has(event.index):
			var other := Vector2.ZERO
			for i in drag_touches:
				if i != event.index:
					other = drag_touches[i]
			var before: float = (drag_touches[event.index] as Vector2).distance_to(other)
			var after: float = event.position.distance_to(other)
			cam_dist = clampf(cam_dist * before / maxf(after, 1.0), 3.0, 11.0)
		elif drag_touches.has(event.index):
			# Measured from this finger's own last position: on the web the
			# reported `relative` can jump when a second finger is on the stick.
			rotate_camera(event.position - (drag_touches[event.index] as Vector2))
		drag_touches[event.index] = event.position
		press_moved += event.relative.length()
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			cam_dist = maxf(3.0, cam_dist - 0.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cam_dist = minf(11.0, cam_dist + 0.5)
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			mouse_down = event.pressed
			if event.pressed:
				press_pos = event.position
				press_moved = 0.0
			elif press_moved < 6.0 and editing:
				pick(event.position)
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and mouse_down:
		rotate_camera(event.relative)
		press_moved += event.relative.length()


## Turns the camera by a drag of `rel` (viewport units). Scaled by the
## screen's short side, so a swipe turns it the same amount on any screen,
## portrait or landscape: a full short-side swipe is about 150 degrees.
func rotate_camera(rel: Vector2) -> void:
	var view := get_viewport().get_visible_rect().size
	var unit := maxf(1.0, minf(view.x, view.y))
	cam_yaw -= rel.x / unit * 2.6
	cam_pitch = clampf(cam_pitch - rel.y / unit * 1.8, -1.2, 0.25)


func _process(delta: float) -> void:
	if player == null or level == null:
		return
	# Movement relative to the camera.
	var dir := Vector2.ZERO
	if creator == null and not hud.chat_box.has_focus():
		dir = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
		var s := hud.stick()
		if s.length() > dir.length():
			dir = s
	var basis := Basis(Vector3.UP, cam_yaw)
	var world_dir := basis * Vector3(dir.x, 0, -dir.y)
	if dir.length() > 0.1 and not player.seat.is_empty():
		player.stand_up()
	player.move_dir = world_dir
	player.running = not Input.is_action_pressed("walk") and dir.length() > 0.75
	update_camera(delta)
	update_spots()
	if place == "game":
		hud.overlay.text = (level as Minigame).status()
		if return_timer > 0.0:
			return_timer -= delta
			if return_timer <= 0.0:
				go_to("plaza")
	else:
		hud.overlay.text = ""
	greet_timer -= delta
	if greet_timer <= 0.0:
		greet_timer = 0.5
		for n in npcs:
			if n.global_position.distance_to(player.global_position) < 3.0:
				n.notice(player)


func is_portrait() -> bool:
	var view := get_viewport().get_visible_rect().size
	return view.x < view.y


func update_camera(delta: float) -> void:
	var target := player.global_position + Vector3(0, 1.0, 0)
	var b := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	var want := target + b * Vector3(0, 0, cam_dist)
	# Pull in when something solid is between the player and the camera (not inside the house).
	if place != "home":
		var q := PhysicsRayQueryParameters3D.create(target, want, 1, [player.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and not (hit.collider is Resident):
			want = target.lerp(hit.position, 0.9)
	else:
		want.y = maxf(want.y, 0.6)
	# In portrait keep the width in view, or the scene is cropped to a sliver.
	var portrait := is_portrait()
	cam.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
	cam.fov = 62.0 if portrait else 55.0
	cam.global_transform = Transform3D(b, cam.global_position.lerp(want, minf(1.0, delta * 12.0)) if cam.global_position != Vector3.ZERO else want)
	cam.look_at(target)


# ------------------------------------------------------------ actions ---

func seats_here() -> Array:
	if place == "home":
		return (level as Home).furniture_seats()
	return level.seats


func update_spots() -> void:
	nearby_action = {}
	if editing:
		hud.set_action("")
		return
	var p := player.global_position
	var best := 999.0
	for s in level.spots:
		var d := Vector2(p.x - s.pos.x, p.z - s.pos.z).length()
		if d < s.radius and d < best:
			best = d
			nearby_action = s
	if nearby_action.is_empty() and player.seat.is_empty():
		for s in seats_here():
			var d := Vector2(p.x - s.pos.x, p.z - s.pos.z).length()
			if d < 1.1 and d < best:
				best = d
				nearby_action = {"kind": "seat", "label": "앉기", "seat": s}
	if not player.seat.is_empty():
		nearby_action = {"kind": "stand", "label": "일어나기"}
	hud.set_action(nearby_action.get("label", ""))


func do_action() -> void:
	match nearby_action.get("kind", ""):
		"home":
			go_to("home")
		"exit":
			go_to("plaza")
			player.global_position = Vector3(sin(deg_to_rad(72.0)), 0, -cos(deg_to_rad(72.0))) * 19.5 + Vector3(0, 0.2, 0)
			player.yaw = deg_to_rad(72.0) * -1.0
		"game":
			go_to("game", nearby_action.data)
		"seat":
			player.sit_on(nearby_action.seat)
		"stand":
			player.stand_up()
		"dance":
			do_emote("dance")


func do_emote(name_: String) -> void:
	if name_ == "sit":
		for s in seats_here():
			if (s.pos as Vector3).distance_to(player.global_position) < 1.3:
				player.sit_on(s)
				return
		player.sit_on({"pos": player.global_position, "yaw": player.yaw, "height": 0.0})
		return
	player.stand_up()
	player.play_emote(name_)
	# Dancing is contagious.
	if name_ == "dance":
		for n in npcs:
			if n.global_position.distance_to(player.global_position) < 4.0 and n.state != "sit" and randf() < 0.6:
				n.play_emote("dance")
				n.state = "dance"
				n.timer = 6.0


func send_chat(text: String) -> void:
	player.say(text)
	hud.add_chat(save.nickname, text, Color(0.75, 0.25, 0.45))
	var listeners := npcs.filter(func(n): return n.global_position.distance_to(player.global_position) < 7.0)
	listeners.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
	var replies := 0
	for n in listeners:
		if replies >= 2:
			break
		var line: String = (n as Townsfolk).hear(player, text)
		if line != "":
			replies += 1
			var who: Townsfolk = n
			get_tree().create_timer(0.6 + replies * 0.7).timeout.connect(func():
				if is_instance_valid(who):
					who.say(line)
					hud.add_chat(who.nickname, line))


func on_menu(id: String) -> void:
	match id:
		"dress":
			open_creator(false)
		"home":
			if place == "home":
				do_action_exit()
			else:
				go_to("home")
		"edit":
			toggle_edit()


func do_action_exit() -> void:
	nearby_action = {"kind": "exit"}
	do_action()


func open_creator(first: bool) -> void:
	if creator != null:
		return
	creator = Creator.new()
	add_child(creator)
	creator.open(save.nickname, save.look, first)
	hud.visible = false
	creator.done.connect(func(nick: String, look: Dictionary):
		save.nickname = nick
		save.look = look
		save.save()
		player.nickname = nick
		player.tag.text = nick
		player.set_look(look)
		creator = null
		hud.visible = true
		refresh_hud()
		if first:
			hud.toast("%s, 미니월드에 온 걸 환영해!" % nick, 3.0)
			if is_portrait():
				hud.toast("화면을 가로로 돌리면 더 넓게 보여요", 4.0))


# ----------------------------------------------------------- edit mode ---

func toggle_edit() -> void:
	editing = not editing
	if editing:
		build_edit_panel()
		hud.set_play_controls(false)
		hud.toast("가구를 골라 놓고, 놓인 가구를 눌러 고를 수 있어요", 3.0)
		cam_pitch = -0.85
		cam_dist = 9.0
	else:
		if edit_panel != null:
			edit_panel.queue_free()
			edit_panel = null
		hud.set_play_controls(true)
		if level is Home:
			(level as Home).select(null)
		cam_pitch = -0.6
		cam_dist = 7.0


func build_edit_panel() -> void:
	var home := level as Home
	edit_panel = PanelContainer.new()
	edit_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	edit_panel.offset_top = -244
	hud.root.add_child(edit_panel)
	var col := VBoxContainer.new()
	edit_panel.add_child(col)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 8)
	col.add_child(tools)
	for t in [["회전", func(): home.rotate_selected()], ["내 앞으로", func(): home.move_selected(player.global_position, player.yaw)],
			["보관함에 넣기", func():
				home.pack_selected()
				refresh_catalog()],
			["벽지", func():
				save.wall += 1
				home.apply_colors()
				save.save()],
			["바닥", func():
				save.floor_style += 1
				home.apply_colors()
				save.save()],
			["완료", func(): toggle_edit()]]:
		var b := Hud.button(t[0], Vector2(0, 52), 20)
		b.pressed.connect(t[1])
		tools.add_child(b)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 162)
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	catalog_row = HBoxContainer.new()
	catalog_row.add_theme_constant_override("separation", 8)
	scroll.add_child(catalog_row)
	refresh_catalog()


func refresh_catalog() -> void:
	if catalog_row == null or not is_instance_valid(catalog_row):
		return
	for c in catalog_row.get_children():
		c.queue_free()
	for id in Home.CATALOG:
		var info: Array = Home.CATALOG[id]
		var owned := int(save.inventory.get(id, 0))
		var text := "%s\n%s" % [info[0], ("보관 %d개" % owned) if owned > 0 else ("코인 %d" % info[1])]
		var b := Hud.button(text, Vector2(124, 150), 18)
		# A picture of the piece above its name and price.
		b.icon = thumbnails.texture(id)
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 76)
		var item_id: String = id
		b.pressed.connect(func(): buy_or_place(item_id))
		catalog_row.add_child(b)


func buy_or_place(id: String) -> void:
	var home := level as Home
	var owned := int(save.inventory.get(id, 0))
	if owned > 0:
		save.inventory[id] = owned - 1
	else:
		var price: int = Home.CATALOG[id][1]
		if save.coins < price:
			hud.toast("코인이 부족해요! 미니게임에서 모아보세요", 2.5)
			return
		save.coins -= price
	home.place_new(id, player.global_position, player.yaw)
	refresh_hud()
	refresh_catalog()


func pick(screen: Vector2) -> void:
	if not level is Home:
		return
	var from := cam.project_ray_origin(screen)
	var to := from + cam.project_ray_normal(screen) * 60.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 3, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var home := level as Home
	if not hit.is_empty() and hit.collider.has_meta("item"):
		home.select(hit.collider.get_meta("item"))
	else:
		home.select(null)
