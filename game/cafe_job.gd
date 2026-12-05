class_name CafeJob
extends Node
## A part-time job behind the counter of 하늘 카페: customers come in one at a
## time and order a drink; tap the right one before they run out of patience.
## A minute of work; each right order pays a few coins, more for a run of them.

const DRINKS := [["딸기 라떼", Color(1.0, 0.55, 0.68)], ["레몬에이드", Color(1.0, 0.82, 0.3)], ["구름 소다", Color(0.5, 0.78, 1.0)]]
const LENGTH := 60.0
const COUNTER := Vector3(0, 0, -1.75)
const DOOR := Vector3(0.9, 0, 3.3)
const BEHIND := Vector3(0.7, 0, -3.35)

var main: Node
var shop: Shop
var active := false
var time_left := 0.0
var coins := 0
var served := 0
var streak := 0
var customer: Resident
var state := ""            # the customer: "coming", "waiting"
var order := -1
var patience := 0.0
var leaving: Array[Resident] = []
var next_in := 0.0
var buttons: HBoxContainer
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


func start(main_: Node, shop_: Shop) -> void:
	main = main_
	shop = shop_
	active = true
	time_left = LENGTH
	coins = 0
	served = 0
	streak = 0
	next_in = 0.8
	var p: Resident = main.player
	p.stand_up()
	p.global_position = BEHIND + Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.yaw = PI
	p.rotation.y = PI
	if shop.keeper != null:
		shop.keeper.global_position = Vector3(-1.1, 0.1, -3.35)
		shop.keeper.say("잘 부탁해요!")
	main.cam_yaw = 0.0
	main.cam_pitch = -0.42
	main.cam_dist = 7.5
	main.hud.set_play_controls(false)
	main.hud.set_action("")
	build_buttons()


func build_buttons() -> void:
	buttons = HBoxContainer.new()
	buttons.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	buttons.grow_horizontal = Control.GROW_DIRECTION_BOTH
	buttons.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons.offset_bottom = -24
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	main.hud.root.add_child(buttons)
	for i in DRINKS.size():
		var b := Hud.button(DRINKS[i][0], Vector2(200, 96), 26)
		var c: Color = DRINKS[i][1]
		b.add_theme_stylebox_override("normal", Hud.style(c, 26))
		b.add_theme_stylebox_override("hover", Hud.style(c.lightened(0.1), 26))
		b.add_theme_stylebox_override("pressed", Hud.style(c.darkened(0.15), 26))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_pressed_color", Color.WHITE)
		b.add_theme_color_override("font_outline_color", Hud.INK)
		b.add_theme_constant_override("outline_size", 6)
		var k := i
		b.pressed.connect(func(): serve(k))
		buttons.add_child(b)


func spawn_customer() -> void:
	var c := Resident.new()
	shop.add_child(c)
	c.setup(Townsfolk.NAMES[rng.randi() % Townsfolk.NAMES.size()], Avatar.random_look(rng))
	c.global_position = DOOR + Vector3(-0.9, 0.1, 0)
	c.running = true
	customer = c
	state = "coming"


func _process(delta: float) -> void:
	if not active:
		return
	time_left -= delta
	main.player.move_dir = Vector3.ZERO
	if customer != null and is_instance_valid(customer):
		match state:
			"coming":
				var to := COUNTER - customer.global_position
				to.y = 0
				if to.length() < 0.25:
					customer.move_dir = Vector3.ZERO
					customer.yaw = 0.0
					state = "waiting"
					order = rng.randi() % DRINKS.size()
					# Less time to serve as the shift goes on.
					patience = lerpf(7.0, 3.5, 1.0 - time_left / LENGTH)
					customer.say("%s 주세요!" % DRINKS[order][0])
				else:
					customer.move_dir = to.normalized()
			"waiting":
				patience -= delta
				if patience <= 0.0:
					streak = 0
					customer.say("너무 오래 걸려요…")
					leave()
	elif time_left > 1.0:
		next_in -= delta
		if next_in <= 0.0:
			spawn_customer()
	for c: Resident in leaving.duplicate():
		if not is_instance_valid(c):
			leaving.erase(c)
			continue
		var to := DOOR - c.global_position
		to.y = 0
		if to.length() < 0.4:
			leaving.erase(c)
			c.queue_free()
		else:
			c.move_dir = to.normalized()
	var waiting := "\n주문: %s! (%d초)" % [DRINKS[order][0], ceili(patience)] if state == "waiting" else ""
	main.hud.overlay.text = "아르바이트 %d초 · 손님 %d명 · 코인 %d%s" % [maxi(0, ceili(time_left)), served, coins, waiting]
	if time_left <= 0.0:
		finish()


func leave() -> void:
	if customer == null:
		return
	leaving.append(customer)
	customer = null
	state = ""
	next_in = rng.randf_range(0.3, 0.9)


## The player hands over drink `i`.
func serve(i: int) -> void:
	if not active or state != "waiting" or customer == null:
		return
	if i == order:
		var earn := 3 + mini(streak, 4)
		coins += earn
		served += 1
		streak += 1
		customer.hold("drink")
		customer.say("고마워요! 맛있겠다~" if streak < 3 else "최고예요! (연속 %d번)" % streak)
	else:
		streak = 0
		customer.say("앗, %s 시켰는데…" % DRINKS[order][0])
	leave()


func finish() -> void:
	if not active:
		return
	stop()
	var s: SaveData = main.save
	s.coins += coins
	s.best["cafe"] = maxi(int(s.best.get("cafe", 0)), coins)
	s.save()
	main.refresh_hud()
	main.hud.toast("아르바이트 끝! 손님 %d명, 코인 %d개를 받았어요" % [served, coins], 3.5)
	main.player.global_position = Vector3(2.6, 0.1, -1.4)
	main.player.play_emote("cheer")
	if shop.keeper != null:
		shop.keeper.global_position = Vector3(0, 0.1, -3.1)
		shop.keeper.say("수고했어요! 또 와요~")


## Ends the shift at once (also when leaving the cafe).
func stop() -> void:
	active = false
	state = ""
	var everyone: Array = leaving.duplicate()
	if customer != null:
		everyone.append(customer)
	for c in everyone:
		if is_instance_valid(c):
			c.queue_free()
	leaving.clear()
	customer = null
	if buttons != null:
		buttons.queue_free()
		buttons = null
	main.hud.overlay.text = ""
	main.hud.set_play_controls(true)
