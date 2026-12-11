class_name Battle
extends Node2D
## The fight, laid out on 135×112 pixels, drawn at twice that so the 48-pixel
## characters keep every pixel, then scaled up: the hero and allies run
## through the land, meet monsters and knock them down. Each tenth monster of
## a stage is a boss that has to be beaten in 30 seconds.

signal killed(boss: bool, gold: float)
signal stage_changed
signal boss_failed

const VIEW := Vector2i(135, 112)
## Drawn pixels per layout pixel.
const ZOOM := 2
const FEET := 97.0
const HERO_X := 74.0
const RUN := 60.0
## Where the allies stand, behind the hero.
const SLOTS := [Vector2(61, 94), Vector2(48, 100), Vector2(35, 93), Vector2(22, 100), Vector2(9, 94)]
## Motions that play once and should not be cut short by walking.
const ONCE := ["attack", "skill", "special", "hurt"]

var state: GameState
var sfx: Sfx
var rng := RandomNumberGenerator.new()
var land := -1
var scroll := 0.0
var t := 0.0
var running := true
var sky_s: Sprite2D
var far_s: Sprite2D
var mid_s: Sprite2D
var ground_s: Sprite2D
var actors: Node2D
var fx: Node2D
var hero: Node2D
var hero_body: AnimatedSprite2D
var swing_t := 0.0
var allies: Array[Node2D] = []
var ally_timers := [0.3, 0.55, 0.8, 0.4, 0.65]
var enemy: Node2D
var enemy_sprite: AnimatedSprite2D
var enemy_id := ""
var enemy_lift := 0.0
var enemy_act_t := 0.0
var enemy_acts := 0
var corpses: Array = []
var enemy_hp := 0.0
var enemy_max := 0.0
var enemy_boss := false
var enemy_tint := Color.WHITE
var hp_fill: ColorRect
var flash := 0.0
var spawn_in := 0.6
var boss_left := 0.0
var cooldowns := {}
var active := {}
var shots: Array = []
var numbers: Array = []
var bits: Array = []
var coins: Array = []
var fade: ColorRect
var banner: Label
var banner_t := 0.0
var hit_sound_t := 0.0
var font: Font


func setup(state_: GameState, sfx_: Sfx) -> void:
	state = state_
	sfx = sfx_
	rng.randomize()
	scale = Vector2(ZOOM, ZOOM)
	font = load("res://art/fonts/Galmuri7.ttf")
	sky_s = layer_sprite()
	sky_s.scale = Vector2(VIEW.x, 1)
	sky_s.region_enabled = false
	far_s = layer_sprite()
	mid_s = layer_sprite()
	ground_s = layer_sprite()
	far_s.position.y = Scenery.GROUND_Y - Scenery.FAR_H
	mid_s.position.y = Scenery.GROUND_Y - Scenery.MID_H
	ground_s.position.y = Scenery.GROUND_Y
	actors = Node2D.new()
	actors.y_sort_enabled = true
	add_child(actors)
	fx = Node2D.new()
	add_child(fx)
	hero = Node2D.new()
	hero.position = Vector2(HERO_X, FEET)
	actors.add_child(hero)
	hero_body = body(hero, "dot")
	for i in GameState.ALLIES.size():
		var a := Node2D.new()
		a.position = SLOTS[i]
		actors.add_child(a)
		body(a, GameState.ALLIES[i][1])
		allies.append(a)
	fade = ColorRect.new()
	fade.size = Vector2(VIEW)
	fade.color = Color(1, 1, 1, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	banner = label_node(16)
	banner.size = Vector2(VIEW.x, 20)
	banner.position = Vector2(0, 26)
	banner.modulate.a = 0.0
	add_child(banner)
	for id in GameState.SKILLS:
		cooldowns[id] = 0.0
		active[id] = 0.0
	set_land(GameState.land_of(state.stage), false)


func layer_sprite() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	add_child(s)
	return s


## A character, standing with its feet on the node's position.
func body(parent: Node2D, id: String) -> AnimatedSprite2D:
	var s := Sprites.make(id)
	parent.add_child(s)
	return s


## Keeps looping `motion` (run, idle, walk …) unless a one-off motion is playing.
static func pose(s: AnimatedSprite2D, motion: String) -> void:
	if s.animation in ONCE and s.is_playing():
		return
	if not s.sprite_frames.has_animation(motion):
		motion = "idle"
	if s.animation != motion or not s.is_playing():
		s.play(motion)


## Plays a one-off motion (attack, skill …) from its start.
static func act(s: AnimatedSprite2D, motion: String) -> void:
	if s.sprite_frames.has_animation(motion):
		s.stop()
		s.play(motion)


func label_node(size: int, color := Color.WHITE) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font = font
	ls.font_size = size
	ls.font_color = color
	ls.outline_size = 2 if size < 16 else 4
	ls.outline_color = Art.PAL["k"]
	l.label_settings = ls
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func set_land(i: int, announce := true) -> void:
	if i == land:
		return
	land = i
	var d := Scenery.land(i)
	sky_s.texture = d.sky
	far_s.texture = d.far
	mid_s.texture = d.mid
	ground_s.texture = d.ground
	update_layers()
	if announce:
		fade.color.a = 1.0
		banner.text = GameState.LANDS[i][0]
		banner_t = 2.0


func update_layers() -> void:
	far_s.region_enabled = true
	mid_s.region_enabled = true
	ground_s.region_enabled = true
	far_s.region_rect = Rect2(floorf(scroll * 0.2), 0, VIEW.x, Scenery.FAR_H)
	mid_s.region_rect = Rect2(floorf(scroll * 0.55), 0, VIEW.x, Scenery.MID_H)
	ground_s.region_rect = Rect2(floorf(scroll), 0, VIEW.x, VIEW.y - Scenery.GROUND_Y)


# ------------------------------------------------------------- monsters ---

func spawn() -> void:
	var l: Array = GameState.LANDS[GameState.land_of(state.stage)]
	enemy_boss = state.boss_next()
	enemy_tint = GameState.loop_tint(state.stage)
	if enemy_boss:
		var b := GameState.boss_of(state.stage)
		enemy_id = b[0]
		banner.text = b[1]
		banner_t = 1.6
		boss_left = GameState.BOSS_TIME
	else:
		enemy_id = l[1][rng.randi() % l[1].size()]
	enemy_lift = 10.0 if enemy_id in GameState.FLYING else 0.0
	enemy_act_t = 1.2
	enemy_acts = 0
	enemy = Node2D.new()
	enemy.position = Vector2(VIEW.x + half_width() + 2, FEET)
	actors.add_child(enemy)
	enemy_sprite = body(enemy, enemy_id)
	enemy_sprite.position.y = -enemy_lift
	enemy_sprite.modulate = enemy_tint
	pose(enemy_sprite, "fly" if enemy_lift > 0.0 else "walk")
	var top := -Sprites.height(enemy_id) - enemy_lift - 4.0
	var w := 30.0 if enemy_boss else 18.0
	var back := ColorRect.new()
	back.color = Art.PAL["k"]
	back.size = Vector2(w + 2, 4)
	back.position = Vector2(-w / 2 - 1, top)
	enemy.add_child(back)
	hp_fill = ColorRect.new()
	hp_fill.color = Art.PAL["r"]
	hp_fill.size = Vector2(w, 2)
	hp_fill.position = Vector2(1, 1)
	back.add_child(hp_fill)
	enemy_max = GameState.monster_hp(state.stage, enemy_boss)
	enemy_hp = enemy_max


## Half the drawn width of the monster, in fight pixels.
func half_width() -> float:
	var used: Rect2i = Sprites.bounds(enemy_id)[1]
	return used.size.x * 0.25


## Where the monster stops, just in front of the hero's sword.
func contact_x() -> float:
	return HERO_X + 12.0 + half_width()


func enemy_center() -> Vector2:
	return enemy.position + Vector2(0, -Sprites.height(enemy_id) * 0.5 - enemy_lift)


func _process(delta: float) -> void:
	if state == null:
		return
	t += delta
	for id in cooldowns:
		cooldowns[id] = maxf(0.0, cooldowns[id] - delta)
		active[id] = maxf(0.0, active[id] - delta)
	hit_sound_t -= delta
	if state.auto_skills and enemy != null:
		for id in GameState.SKILLS:
			if skill_ready(id) and (id != "whirl" or enemy.position.x <= contact_x() + 1.0):
				use_skill(id)
	for i in allies.size():
		allies[i].visible = state.allies[i] > 0
	running = true
	if enemy == null:
		spawn_in -= delta
		scroll += RUN * delta
		if spawn_in <= 0.0:
			spawn()
	else:
		if enemy_boss:
			boss_left -= delta
			if boss_left <= 0.0:
				fail_boss()
				return
		if enemy.position.x > contact_x():
			var move := RUN * delta
			scroll += move
			enemy.position.x = maxf(contact_x(), enemy.position.x - move)
			# The first swing comes quickly once they meet.
			swing_t = minf(swing_t, 0.2)
		else:
			running = false
			enemy_act_t -= delta
			if enemy_act_t <= 0.0:
				enemy_acts += 1
				enemy_act_t = rng.randf_range(1.6, 2.6)
				act(enemy_sprite, "special" if enemy_boss and enemy_acts % 3 == 0 else "attack")
			swing_t -= delta
			if swing_t <= 0.0:
				var speed := state.swings_per_sec() * (2.0 if active.rage > 0.0 else 1.0)
				swing_t += 1.0 / speed
				if swing_t < 0.0:
					swing_t = 0.0
				hero_attack()
		if enemy != null and enemy.position.x < VIEW.x - 4:
			for i in allies.size():
				if state.allies[i] <= 0:
					continue
				ally_timers[i] -= delta
				if ally_timers[i] <= 0.0:
					ally_timers[i] += 1.0
					shoot(i)
	animate(delta)


func animate(delta: float) -> void:
	update_layers()
	var motion := "run" if running else "idle"
	pose(hero_body, motion)
	for a in allies:
		pose(a.get_child(0) as AnimatedSprite2D, motion)
	if enemy != null:
		if enemy.position.x > contact_x():
			pose(enemy_sprite, "fly" if enemy_lift > 0.0 else "walk")
		else:
			pose(enemy_sprite, "idle")
		flash = maxf(0.0, flash - delta)
		enemy_sprite.modulate = Color(3, 3, 3) if flash > 0.0 else enemy_tint
		hp_fill.scale.x = clampf(enemy_hp / enemy_max, 0.0, 1.0)
	# The fallen stay on the ground while their last motion plays, then fade.
	for c in corpses.duplicate():
		c.t += delta
		var node: Node2D = c.node
		if running:
			node.position.x -= RUN * delta
		if c.t > 0.7:
			node.modulate.a = clampf((1.2 - c.t) / 0.5, 0.0, 1.0)
		if c.t > 1.2:
			corpses.erase(c)
			node.queue_free()
	for s in shots.duplicate():
		s.t += delta
		var k: float = minf(s.t / s.dur, 1.0)
		var to: Vector2 = enemy_center() if enemy != null else s.to
		(s.node as Sprite2D).position = (s.from as Vector2).lerp(to, k) + Vector2(0, -sin(k * PI) * s.arc)
		if k >= 1.0:
			shots.erase(s)
			s.node.queue_free()
			if enemy != null:
				damage(s.dmg, false, to)
	for n in numbers.duplicate():
		n.t += delta
		(n.node as Label).position.y = n.y - 14.0 * minf(n.t / 0.5, 1.0)
		(n.node as Label).modulate.a = clampf((0.9 - n.t) / 0.3, 0.0, 1.0)
		if n.t > 0.9:
			numbers.erase(n)
			n.node.queue_free()
	for b in bits.duplicate():
		b.t += delta
		b.vel.y += 160.0 * delta
		(b.node as ColorRect).position += (b.vel as Vector2) * delta
		if b.t > 0.5:
			bits.erase(b)
			b.node.queue_free()
	for c in coins.duplicate():
		c.t += delta
		var node: Sprite2D = c.node
		if c.t < 0.35:
			c.vel.y += 300.0 * delta
			node.position += (c.vel as Vector2) * delta
			c.at = node.position
		else:
			var k := minf((c.t - 0.35) / 0.4, 1.0)
			node.position = (c.at as Vector2).lerp(Vector2(8, 6), k * k)
			if k >= 1.0:
				coins.erase(c)
				node.queue_free()
	fade.color.a = maxf(0.0, fade.color.a - delta * 2.0)
	banner_t = maxf(0.0, banner_t - delta)
	banner.modulate.a = clampf(banner_t / 0.5, 0.0, 1.0)


# --------------------------------------------------------------- attacks ---

func roll(dmg: float) -> Array:
	var crit: bool = active.focus > 0.0 or rng.randf() < state.crit_chance()
	return [dmg * (state.crit_mult() if crit else 1.0), crit]


func hero_attack() -> void:
	act(hero_body, "attack")
	var r := roll(state.hero_hit())
	damage(r[0], r[1], enemy_center() + Vector2(rng.randi_range(-4, 4), rng.randi_range(-4, 2)))


## A tap on the fight. Returns false when there is nothing to hit yet.
func tap() -> bool:
	if enemy == null or enemy.position.x > VIEW.x - 8:
		return false
	act(hero_body, "attack")
	var r := roll(state.tap_hit())
	var at := enemy_center() + Vector2(rng.randi_range(-6, 6), rng.randi_range(-6, 4))
	sparkle(at)
	damage(r[0], r[1], at)
	return true


func shoot(i: int) -> void:
	var a: Array = GameState.ALLIES[i]
	var from := allies[i].position + Vector2(6, -12)
	act(allies[i].get_child(0) as AnimatedSprite2D, "attack")
	if a[5] == "sparkle":
		# The priest blesses the party instead of attacking.
		sparkle(hero.position + Vector2(rng.randi_range(-6, 6), -18))
		return
	var s := Sprite2D.new()
	s.texture = Art.tex(a[5])
	s.position = from
	fx.add_child(s)
	var to := enemy_center()
	if a[5] == "arrow" or a[5] == "dagger":
		s.rotation = (to - from).angle()
	shots.append({"node": s, "from": from, "to": to, "t": 0.0, "dur": 0.3 if a[5] != "fire" else 0.4,
		"arc": 10.0 if a[5] == "arrow" else 2.0, "dmg": state.ally_dps(i)})


func damage(amount: float, crit: bool, at: Vector2) -> void:
	if enemy == null:
		return
	enemy_hp -= amount
	flash = 0.06
	number(amount, crit, at)
	if hit_sound_t <= 0.0:
		sfx.play("crit" if crit else "hit")
		hit_sound_t = 0.07
	if enemy_hp <= 0.0:
		kill()


func number(amount: float, crit: bool, at: Vector2) -> void:
	var l := label_node(16 if crit else 8, Art.PAL["y"] if crit else Color.WHITE)
	l.text = Num.fmt(amount)
	l.size = Vector2(80, 20)
	l.position = Vector2(at.x - 40, at.y - 12)
	fx.add_child(l)
	numbers.append({"node": l, "t": 0.0, "y": l.position.y})


func sparkle(at: Vector2) -> void:
	var s := Sprite2D.new()
	s.texture = Art.tex("sparkle")
	s.position = at
	fx.add_child(s)
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2(0.2, 0.2), 0.25).from(Vector2(1.4, 1.4))
	tw.tween_callback(s.queue_free)


func kill() -> void:
	var boss := enemy_boss
	var gold := GameState.monster_gold(state.stage, boss) * state.gold_bonus() * (3.0 if active.rain > 0.0 else 1.0)
	state.earn(gold)
	state.total_kills += 1
	var at := enemy_center()
	# A puff of pixels in the monster's colours, and coins flying to the purse.
	var colors := [Art.PAL["k"], Color.WHITE, enemy_tint * Art.PAL["g"] if enemy_tint != Color.WHITE else Art.PAL["l"]]
	for k in (16 if boss else 8):
		var b := ColorRect.new()
		b.size = Vector2(2, 2)
		b.color = colors[k % 3]
		b.position = at
		fx.add_child(b)
		bits.append({"node": b, "t": 0.0, "vel": Vector2(rng.randf_range(-50, 50), rng.randf_range(-90, -20))})
	for k in (8 if boss else 3):
		var c := Sprite2D.new()
		c.texture = Art.tex("coin")
		c.position = at
		fx.add_child(c)
		coins.append({"node": c, "t": 0.0, "vel": Vector2(rng.randf_range(-30, 40), rng.randf_range(-110, -60)), "at": at})
	sfx.play("coin")
	fall()
	spawn_in = 0.35
	if boss:
		state.stage += 1
		state.kills = 0
		state.best_stage = maxi(state.best_stage, state.stage)
		sfx.play("boss")
		set_land(GameState.land_of(state.stage))
		stage_changed.emit()
	else:
		state.kills = mini(state.kills + 1, GameState.KILLS_PER_STAGE)
	killed.emit(boss, gold)


func fail_boss() -> void:
	sfx.play("fail")
	enemy.queue_free()
	enemy = null
	spawn_in = 0.8
	state.kills = 0
	if not state.auto_boss:
		state.farming = true
	banner.text = "보스를 놓쳤어요!"
	banner_t = 1.5
	boss_failed.emit()


## Goes for the boss now (after losing to it).
func challenge_boss() -> void:
	state.farming = false
	state.kills = GameState.KILLS_PER_STAGE


# ---------------------------------------------------------------- skills ---

func skill_open(id: String) -> bool:
	return state.best_stage >= int(GameState.SKILLS[id][4])


func skill_ready(id: String) -> bool:
	return skill_open(id) and cooldowns[id] <= 0.0


func use_skill(id: String) -> bool:
	if not skill_ready(id):
		return false
	var s: Array = GameState.SKILLS[id]
	if id == "whirl":
		if enemy == null:
			return false
		var r := roll(state.hero_hit() * 20.0)
		for k in 5:
			sparkle(enemy_center() + Vector2(rng.randi_range(-10, 10), rng.randi_range(-10, 6)))
		damage(r[0], r[1], enemy_center())
	else:
		active[id] = float(s[3])
	act(hero_body, "skill")
	cooldowns[id] = float(s[2])
	sfx.play("skill")
	return true


## The monster falls: its hit-point bar goes and its last motion plays.
func fall() -> void:
	for c in enemy.get_children():
		if c != enemy_sprite:
			c.queue_free()
	enemy_sprite.modulate = enemy_tint
	act(enemy_sprite, "defeat" if enemy_sprite.sprite_frames.has_animation("defeat") else "death")
	corpses.append({"node": enemy, "t": 0.0})
	enemy = null


## Clears the monster (after a rebirth).
func free_enemy() -> void:
	if enemy != null:
		enemy.queue_free()
		enemy = null
	enemy_boss = false
	spawn_in = 0.6
