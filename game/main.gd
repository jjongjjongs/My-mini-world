extends Control
## The whole screen in portrait: the fight over its painted background with
## the purse and stage laid on top, then the skills, and tabs to grow the hero
## (강화), recruit allies (동료), start over stronger (환생) and see records (정보).

const SAVE_EVERY := 15.0
## Screen pixels per layout pixel of the fight.
const VIEW_SCALE := 4
const AMOUNTS := [1, 10, 100, -1]
const TABS := [["hero", "강화", "Upgrade"], ["allies", "동료", ""], ["rebirth", "환생", "Alchemy"], ["info", "정보", "Scroll"]]
## Icons for the hero's upgrades and the skills (art/icons).
const UPGRADE_ICONS := {"atk": "Guard", "tap": "Punch", "spd": "Upgrade", "crit": "LuckUpgrade", "critd": "Fireball", "gold": "Money"}
const SKILL_ICONS := {"whirl": "Cut", "rage": "AttackUpgrade", "rain": "OrbLight", "focus": "Vision"}

var state: GameState
var sfx: Sfx
var battle: Battle
var viewport: SubViewport
var view: TextureRect
var backdrop: TextureRect
var backdrop_path := ""
var updater: Updater
var gold_label: Label
var gem_label: Label
var soul_label: Label
var power_label: Label
var level_label: Label
var stage_label: Label
var progress: HBoxContainer
var boss_row: HBoxContainer
var boss_bar: ProgressBar
var boss_time: Label
var boss_button: Button
var auto_boss_button: Button
var skill_buttons := {}
var auto_skill_button: Button
var tab_buttons := {}
var content: VBoxContainer
var scroll: ScrollContainer
var tab := "hero"
var amount := 1
var rows: Array = []
var refresh_t := 0.0
var save_t := 0.0
var toast_label: Label
var toast_t := 0.0
var popup: Control
var shade: Texture2D


func _ready() -> void:
	state = GameState.load_or_new()
	sfx = Sfx.new()
	add_child(sfx)
	sfx.on = state.sound
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fallback: Font = load("res://art/fonts/Galmuri11.ttf")
	for f in [Ui.font_ui, Ui.font_num]:
		(f as FontFile).fallbacks = [fallback]
	var bg := ColorRect.new()
	bg.color = Ui.NAVY
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	build_battle(col)
	build_skills(col)
	build_content(col)
	build_tabs(col)
	toast_label = Ui.text("", 30, Ui.GOLD)
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.offset_top = 226
	add_child(toast_label)
	show_tab("hero")
	welcome_back()
	updater = Updater.new()
	add_child(updater)
	updater.available.connect(offer_update)


# ---------------------------------------------------------------- build ---

## A strip that fades from `from` (top) to `to` (bottom).
static func fade_rect(from: Color, to: Color, rect: Rect2) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, from)
	g.set_color(1, to)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var r := TextureRect.new()
	r.texture = gt
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.position = rect.position
	r.size = rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func build_battle(col: VBoxContainer) -> void:
	var size := Vector2(Battle.VIEW) * VIEW_SCALE
	var box := Control.new()
	box.custom_minimum_size = size
	box.clip_contents = true
	col.add_child(box)
	backdrop = TextureRect.new()
	backdrop.size = size
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(backdrop)
	box.add_child(fade_rect(Color(Ui.NAVY_DEEP, 0.7), Color(Ui.NAVY_DEEP, 0.0), Rect2(0, 0, size.x, 130)))
	viewport = SubViewport.new()
	viewport.size = Battle.VIEW * Battle.ZOOM
	viewport.transparent_bg = true
	viewport.snap_2d_transforms_to_pixel = true
	viewport.snap_2d_vertices_to_pixel = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(viewport)
	battle = Battle.new()
	viewport.add_child(battle)
	battle.setup(state, sfx)
	battle.stage_changed.connect(func():
		toast("스테이지 %d!" % state.stage)
		save_game())
	battle.boss_failed.connect(func(): refresh_stage())
	view = TextureRect.new()
	view.texture = viewport.get_texture()
	view.size = size
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.gui_input.connect(on_view_input)
	box.add_child(view)
	box.add_child(fade_rect(Color(Ui.NAVY, 0.0), Ui.NAVY, Rect2(0, size.y - 36, size.x, 36)))
	update_backdrop()
	build_hud(box)
	build_stage_plate(box)
	auto_boss_button = Ui.button("", Ui.GREEN, Vector2(116, 72), 21)
	auto_boss_button.position = Vector2(size.x - 128, 134)
	auto_boss_button.pressed.connect(func():
		state.auto_boss = not state.auto_boss
		if state.auto_boss and state.farming:
			battle.challenge_boss()
		refresh_stage())
	box.add_child(auto_boss_button)


## Who you are, how strong, and the purse.
func build_hud(box: Control) -> void:
	var face := Ui.tile(Sprites.portrait("dot"), 84, Ui.BLUE.darkened(0.25))
	face.position = Vector2(12, 10)
	box.add_child(face)
	var lv := Ui.badge("Lv.1", Ui.GOLD.darkened(0.15), 18)
	lv.position = Vector2(22, 82)
	lv.custom_minimum_size.x = 64
	box.add_child(lv)
	level_label = lv.get_child(0)
	var who := VBoxContainer.new()
	who.position = Vector2(106, 10)
	who.add_theme_constant_override("separation", 4)
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(who)
	who.add_child(Ui.text("견습 기사 도트", 26))
	power_label = Ui.text("0", 26, Ui.GOLD, true, true)
	var power := Ui.capsule(Ui.picture(Ui.pic("Guard"), 28), power_label, 180)
	power_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tag := Ui.text("전투력", 16, Ui.SOFT)
	power.get_child(0).add_child(tag)
	who.add_child(power)
	var purse := VBoxContainer.new()
	purse.position = Vector2(540 - 12 - 176, 10)
	purse.add_theme_constant_override("separation", 6)
	purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(purse)
	gold_label = Ui.text("0", 26, Color.WHITE, true, true)
	purse.add_child(Ui.capsule(Ui.icon("coin", 28), gold_label, 176))
	gem_label = Ui.text("0", 26, Color.WHITE, true, true)
	purse.add_child(Ui.capsule(Ui.icon("gem", 28), gem_label, 176))
	soul_label = Ui.text("0", 26, Color.WHITE, true, true)
	purse.add_child(Ui.capsule(Ui.picture(Ui.pic("Alchemy"), 28), soul_label, 176))


## The land and stage, kills so far, and the boss's clock.
func build_stage_plate(box: Control) -> void:
	var p := Ui.plate(0.6)
	p.position = Vector2(12, 132)
	p.custom_minimum_size = Vector2(388, 76)
	p.size = p.custom_minimum_size
	box.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	stage_label = Ui.text("", 24)
	left.add_child(stage_label)
	progress = HBoxContainer.new()
	progress.add_theme_constant_override("separation", 5)
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in GameState.KILLS_PER_STAGE:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(19, 16)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.add_child(pip)
	left.add_child(progress)
	boss_row = HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 10)
	boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(boss_row)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(0, 18)
	boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_bar.add_theme_stylebox_override("background", Ui.flat(Ui.INK, 9))
	boss_bar.add_theme_stylebox_override("fill", Ui.flat(Ui.RED, 9))
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_row.add_child(boss_bar)
	boss_time = Ui.text("", 24, Ui.GOLD, true, true)
	boss_row.add_child(boss_time)
	boss_button = Ui.button("보스 도전", Ui.RED, Vector2(120, 56), 22)
	boss_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_button.pressed.connect(func():
		battle.challenge_boss()
		sfx.play("buy")
		refresh_stage())
	row.add_child(boss_button)


## A round dark mask for skills that are cooling down.
func shade_texture() -> Texture2D:
	if shade == null:
		var n := 64
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
				img.set_pixel(x, y, Color(0.05, 0.04, 0.1, 0.72 * clampf(n / 2.0 - d, 0.0, 1.0)))
		shade = ImageTexture.create_from_image(img)
	return shade


func build_skills(col: VBoxContainer) -> void:
	var p := PanelContainer.new()
	var sb := Ui.flat(Ui.NAVY, 0)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 10
	p.add_theme_stylebox_override("panel", sb)
	col.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(row)
	for id in GameState.SKILLS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(84, 84)
		b.focus_mode = Control.FOCUS_NONE
		b.icon = Ui.pic(SKILL_ICONS[id])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sid: String = id
		b.pressed.connect(func():
			if battle.use_skill(sid):
				refresh_skills()
			elif not battle.skill_open(sid):
				toast("스테이지 %d에서 배워요" % int(GameState.SKILLS[sid][4]))
			elif battle.enemy == null:
				toast("몬스터가 오면 쓸 수 있어요"))
		# Children: 0 the cool-down number, 1 the dark sweep, 2 the lock text.
		var cd := Ui.text("", 34, Color.WHITE, true, true)
		cd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cd.z_index = 1
		b.add_child(cd)
		var sweep := TextureProgressBar.new()
		sweep.texture_progress = shade_texture()
		sweep.fill_mode = TextureProgressBar.FILL_COUNTER_CLOCKWISE
		sweep.nine_patch_stretch = true
		sweep.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sweep.offset_left = 8
		sweep.offset_top = 8
		sweep.offset_right = -8
		sweep.offset_bottom = -8
		sweep.max_value = 1.0
		sweep.step = 0.0
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sweep)
		var lock := Ui.text("St.%d" % int(GameState.SKILLS[id][4]), 20, Ui.SOFT)
		lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		lock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lock.grow_horizontal = Control.GROW_DIRECTION_BOTH
		lock.offset_top = -30
		lock.offset_bottom = -4
		b.add_child(lock)
		row.add_child(b)
		skill_buttons[id] = b
	auto_skill_button = Ui.button("", Ui.GREEN, Vector2(96, 76), 22)
	auto_skill_button.pressed.connect(func():
		state.auto_skills = not state.auto_skills
		refresh_skills())
	row.add_child(auto_skill_button)


var round_styles := {}


## A round skill slot with a coloured ring (made once per look).
func round_style(fill: Color, ring: Color, ring_w := 4) -> StyleBoxFlat:
	var key := fill.to_html() + ring.to_html() + str(ring_w)
	if not round_styles.has(key):
		var sb := Ui.flat(fill, 42, 0, ring_w, ring)
		sb.set_content_margin_all(12)
		round_styles[key] = sb
	return round_styles[key]


func build_content(col: VBoxContainer) -> void:
	var p := PanelContainer.new()
	var sb := Ui.flat(Ui.NAVY, 0)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(p)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)


func build_tabs(col: VBoxContainer) -> void:
	var p := PanelContainer.new()
	var sb := Ui.flat(Ui.NAVY_DEEP, 0, 0)
	sb.border_width_top = 2
	sb.border_color = Ui.CARD_EDGE
	sb.content_margin_top = 6
	sb.content_margin_bottom = 8
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	p.add_theme_stylebox_override("panel", sb)
	col.add_child(p)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	p.add_child(bar)
	for t in TABS:
		var b := Ui.button(t[1], Ui.BLUE, Vector2(0, 96), 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.icon = Ui.pic(t[2]) if t[2] != "" else Sprites.portrait("rina")
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_constant_override("icon_max_width", 44)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var id: String = t[0]
		b.pressed.connect(func(): show_tab(id))
		bar.add_child(b)
		tab_buttons[id] = b


# ----------------------------------------------------------------- tabs ---

func show_tab(id: String) -> void:
	tab = id
	for k in tab_buttons:
		var b: Button = tab_buttons[k]
		if k == id:
			Ui.style_button(b, Ui.BLUE, 18)
		else:
			var plain := Ui.flat(Color(0, 0, 0, 0), 18)
			plain.content_margin_bottom = 14
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, plain)
			b.add_theme_color_override("font_color", Ui.SOFT)
			b.add_theme_color_override("font_hover_color", Color.WHITE)
	for c in content.get_children():
		c.queue_free()
	rows.clear()
	match id:
		"hero":
			amount_row()
			for u in GameState.UPGRADES:
				add_row(u)
		"allies":
			amount_row()
			for i in GameState.ALLIES.size():
				add_row(i)
		"rebirth":
			build_rebirth()
		"info":
			build_info()
	refresh_rows()


## "한 번에" with a pill of x1 / x10 / x100 / 최대.
func amount_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	content.add_child(row)
	var l := Ui.text("한 번에", 24, Ui.SOFT, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var pill := PanelContainer.new()
	var sb := Ui.flat(Ui.NAVY_DEEP, 26)
	sb.set_content_margin_all(5)
	pill.add_theme_stylebox_override("panel", sb)
	pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(pill)
	var seg := HBoxContainer.new()
	seg.add_theme_constant_override("separation", 4)
	pill.add_child(seg)
	for a in AMOUNTS:
		var b := Ui.button("최대" if a < 0 else "x%d" % a, Ui.GREEN, Vector2(0, 50), 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if a != amount:
			var plain := Ui.flat(Color(0, 0, 0, 0), 22)
			for s in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(s, plain)
			b.add_theme_color_override("font_color", Ui.SOFT)
		var v: int = a
		b.pressed.connect(func():
			amount = v
			show_tab(tab))
		seg.add_child(b)


## One upgrade (a String id) or ally (an int) with its buy button.
func add_row(key: Variant) -> void:
	var p := Ui.card()
	content.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	if key is String:
		row.add_child(Ui.tile(Ui.pic(UPGRADE_ICONS[key])))
	else:
		row.add_child(Ui.tile(Sprites.portrait(GameState.ALLIES[key][1])))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 4)
	row.add_child(texts)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	texts.add_child(head)
	var title := Ui.text("", 27)
	head.add_child(title)
	var lvl := Ui.text("", 24, Ui.GOLD, true, true)
	lvl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(lvl)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	texts.add_child(line)
	var info := Ui.text("", 22, Ui.SOFT, false)
	line.add_child(info)
	var arrow := Ui.text("▶", 16, Ui.GREEN, false)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(arrow)
	var next := Ui.text("", 22, Ui.GREEN.lightened(0.2), false)
	line.add_child(next)
	var buy := Ui.button("", Ui.GREEN, Vector2(150, 78), 22)
	buy.icon = Art.tex("coin")
	buy.expand_icon = true
	buy.add_theme_constant_override("icon_max_width", 24)
	buy.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(func(): buy_row(key))
	row.add_child(buy)
	rows.append({"key": key, "title": title, "level": lvl, "info": info, "arrow": arrow, "next": next, "buy": buy, "panel": p})


func buy_row(key: Variant) -> void:
	var ok := state.buy_upgrade(key, amount) if key is String else state.buy_ally(key, amount)
	if ok:
		sfx.play("buy")
	refresh_rows()


func refresh_rows() -> void:
	for r in rows:
		var key: Variant = r.key
		var buy: Button = r.buy
		if key is String:
			var u: Array = GameState.UPGRADES[key]
			var lvl := state.level(key)
			var n := state.upgrade_count(key, amount)
			r.title.text = u[0]
			r.level.text = "Lv.%d" % lvl
			r.info.text = upgrade_text(key)
			if n <= 0:
				r.arrow.visible = false
				r.next.text = ""
				buy.text = "최고 레벨"
				buy.icon = null
				buy.disabled = true
			else:
				state.upgrades[key] = lvl + n
				r.next.text = upgrade_text(key, true)
				state.upgrades[key] = lvl
				r.arrow.visible = true
				var cost := state.upgrade_cost(key, n)
				buy.text = "강화 +%d\n%s" % [n, cost_text(cost)]
				buy.disabled = cost > state.gold
		else:
			var i: int = key
			var a: Array = GameState.ALLIES[i]
			var open := state.ally_open(i)
			r.panel.modulate = Color.WHITE if open else Color(0.6, 0.6, 0.7)
			r.title.text = a[0]
			r.level.text = "Lv.%d" % state.allies[i]
			if not open:
				r.info.text = "스테이지 %d에서 만나요" % int(a[4])
				r.arrow.visible = false
				r.next.text = ""
				buy.text = "잠김"
				buy.icon = null
				buy.disabled = true
				continue
			var n := state.ally_count(i, amount)
			r.info.text = ally_text(i)
			var have: int = state.allies[i]
			state.allies[i] = have + n
			r.next.text = ally_text(i, true)
			state.allies[i] = have
			r.arrow.visible = true
			var cost := state.ally_cost(i, n)
			buy.text = ("고용" if have == 0 else "+%d" % n) + "\n" + cost_text(cost)
			buy.icon = Art.tex("coin")
			buy.disabled = cost > state.gold


func cost_text(cost: float) -> String:
	return "무료" if state.unlimited else Num.fmt(cost)


## What an upgrade does now; `short` leaves out the words, for the ▶ side.
func upgrade_text(id: String, short := false) -> String:
	var v := ""
	var words := ""
	match id:
		"atk":
			words = "피해 "
			v = Num.fmt(state.hero_hit())
		"tap":
			words = "탭 피해 "
			v = Num.fmt(state.tap_hit())
		"spd":
			words = "초당 "
			v = "%.2f번" % state.swings_per_sec()
		"crit":
			words = "확률 "
			v = "%d%%" % roundi(state.crit_chance() * 100.0)
		"critd":
			words = "피해 "
			v = "%.1f배" % state.crit_mult()
		"gold":
			words = "골드 "
			v = "%d%%" % roundi(state.gold_bonus() * 100.0)
	return v if short else words + v


func ally_text(i: int, short := false) -> String:
	if i == 3:
		var v := "+%s%%" % Num.fmt((state.priest_bonus() - 1.0) * 100.0)
		return v if short else "모든 피해 " + v
	var d := Num.fmt(state.ally_dps(i))
	return d if short else "초당 피해 " + d


func build_rebirth() -> void:
	var p := Ui.card()
	content.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	p.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	col.add_child(head)
	head.add_child(Ui.tile(Ui.pic("Alchemy"), 88, Ui.PURPLE.darkened(0.45)))
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(names)
	names.add_child(Ui.text("영혼석", 24, Ui.SOFT, false))
	names.add_child(Ui.text("%d개" % state.souls, 40, Ui.CYAN, true, true))
	var body := Ui.text("", 22, Color(0.9, 0.88, 0.96), false)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 470
	col.add_child(body)
	var got := state.rebirth_souls()
	body.text = "영혼석 1개마다 모든 피해와 골드가 10%%씩 늘어나요. (지금 +%d%%)\n\n" % (state.souls * 10)
	if got > 0:
		body.text += "지금 환생하면 영혼석 %d개를 얻어요.\n골드, 강화, 동료는 처음으로 돌아가고 스테이지 1부터 다시 시작해요." % got
	else:
		body.text += "스테이지 %d에 닿으면 환생할 수 있어요. (최고 스테이지 %d)" % [GameState.REBIRTH_STAGE, state.best_stage]
	var b := Ui.button("환생하기 (+%d)" % got if got > 0 else "아직 환생할 수 없어요", Ui.PURPLE, Vector2(0, 84), 30)
	b.disabled = got <= 0
	b.pressed.connect(confirm_rebirth)
	col.add_child(b)


func confirm_rebirth() -> void:
	ask("정말 환생할까요?\n영혼석 %d개를 얻고\n스테이지 1부터 다시 시작해요." % state.rebirth_souls(), "환생", func():
		var got := state.rebirth()
		battle.free_enemy()
		battle.set_land(0)
		save_game()
		sfx.play("boss")
		toast("영혼석 %d개를 얻었어요!" % got)
		show_tab("rebirth"))


func build_info() -> void:
	var p := Ui.card()
	content.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	p.add_child(col)
	var lines := [
		["최고 스테이지", str(state.best_stage)],
		["초당 피해", Num.fmt(state.total_dps())],
		["처치한 몬스터", Num.fmt(state.total_kills)],
		["모은 골드", Num.fmt(state.total_gold)],
		["환생", "%d번" % state.rebirths],
		["다이아", "무한" if state.unlimited else Num.fmt(state.gems)],
		["버전", Updater.current_version()],
	]
	for l in lines:
		var row := HBoxContainer.new()
		col.add_child(row)
		var k := Ui.text(l[0], 24, Ui.SOFT, false)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(k)
		row.add_child(Ui.text(l[1], 24, Color.WHITE, true, true))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	col.add_child(buttons)
	var sound := Ui.button("소리 켜짐" if state.sound else "소리 꺼짐", Ui.GREEN if state.sound else Ui.GREY, Vector2(0, 72))
	sound.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sound.pressed.connect(func():
		state.sound = not state.sound
		sfx.on = state.sound
		save_game()
		show_tab("info"))
	buttons.add_child(sound)
	var coupon := Ui.button("쿠폰 입력", Ui.BLUE, Vector2(0, 72))
	coupon.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coupon.pressed.connect(ask_coupon)
	buttons.add_child(coupon)


## A box to type a coupon code into.
func ask_coupon() -> void:
	var field := LineEdit.new()
	field.placeholder_text = "쿠폰 번호"
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size = Vector2(0, 64)
	field.add_theme_font_override("font", Ui.font_ui)
	field.add_theme_font_size_override("font_size", 30)
	field.add_theme_stylebox_override("normal", Ui.flat(Ui.NAVY_DEEP, 14, 0, 2, Ui.CARD_EDGE))
	field.add_theme_stylebox_override("focus", Ui.flat(Ui.NAVY_DEEP, 14, 0, 2, Ui.BLUE))
	ask("쿠폰 번호를 넣어 주세요", "사용", func():
		toast(state.redeem(field.text))
		sfx.play("buy")
		save_game()
		show_tab(tab))
	var col: VBoxContainer = popup.find_children("*", "VBoxContainer", true, false)[0]
	col.add_child(field)
	col.move_child(field, 1)
	field.grab_focus.call_deferred()


# ------------------------------------------------------------- per frame ---

func _process(delta: float) -> void:
	state.top_up()
	gold_label.text = "무한" if state.unlimited else Num.fmt(state.gold)
	gem_label.text = "무한" if state.unlimited else Num.fmt(state.gems)
	soul_label.text = Num.fmt(state.souls)
	refresh_t -= delta
	if refresh_t <= 0.0:
		refresh_t = 0.2
		power_label.text = Num.fmt(state.total_dps())
		level_label.text = "Lv.%d" % (state.level("atk") + 1)
		update_backdrop()
		refresh_stage()
		if tab in ["hero", "allies"]:
			refresh_rows()
	refresh_skills()
	save_t += delta
	if save_t >= SAVE_EVERY:
		save_game()
	toast_t = maxf(0.0, toast_t - delta)
	toast_label.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)


## The painted place of this stage's boss behind the fight.
func update_backdrop() -> void:
	var path := GameState.backdrop(state.stage)
	if path != backdrop_path:
		backdrop_path = path
		backdrop.texture = load(path)


func refresh_stage() -> void:
	var land: String = GameState.LANDS[GameState.land_of(state.stage)][0]
	var boss := battle.enemy != null and battle.enemy_boss
	if boss:
		stage_label.text = "BOSS  %s" % GameState.boss_of(state.stage)[1]
		stage_label.add_theme_color_override("font_color", Ui.RED.lightened(0.35))
	else:
		stage_label.text = "%s  %d-%d" % [land, (state.stage - 1) / 10 + 1, (state.stage - 1) % 10 + 1]
		stage_label.add_theme_color_override("font_color", Color.WHITE)
	progress.visible = not boss
	boss_row.visible = boss
	if boss:
		boss_bar.max_value = GameState.BOSS_TIME
		boss_bar.value = battle.boss_left
		boss_time.text = "%d초" % ceili(battle.boss_left)
	for k in progress.get_child_count():
		var pip := progress.get_child(k) as Panel
		pip.add_theme_stylebox_override("panel", Ui.flat(Ui.GOLD if k < state.kills else Ui.INK, 6))
	boss_button.visible = state.farming
	auto_boss_button.text = "자동 보스\n%s" % ("ON" if state.auto_boss else "OFF")
	Ui.style_button(auto_boss_button, Ui.GREEN if state.auto_boss else Ui.GREY)


func refresh_skills() -> void:
	for id in skill_buttons:
		var b: Button = skill_buttons[id]
		var cd: Label = b.get_child(0)
		var sweep: TextureProgressBar = b.get_child(1)
		var lock: Label = b.get_child(2)
		var open := battle.skill_open(id)
		var left: float = battle.cooldowns[id]
		var on: bool = battle.active[id] > 0.0
		b.icon = Ui.pic(SKILL_ICONS[id] + ("" if open else "Disabled"))
		lock.visible = not open
		cd.text = str(ceili(left)) if open and left > 0.0 else ""
		sweep.value = left / float(GameState.SKILLS[id][2]) if open else 0.0
		var ring := Ui.GOLD if on else (Ui.CARD_EDGE if open else Ui.GREY.darkened(0.3))
		var st := round_style(Ui.CARD if open else Ui.NAVY_DEEP, ring, 5 if on else 3)
		for s in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(s, st)
	auto_skill_button.text = "AUTO\n%s" % ("ON" if state.auto_skills else "OFF")
	Ui.style_button(auto_skill_button, Ui.GREEN if state.auto_skills else Ui.GREY)


func on_view_input(event: InputEvent) -> void:
	var pressed := false
	if event is InputEventScreenTouch:
		pressed = event.pressed
	elif event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if pressed:
		battle.tap()


# ---------------------------------------------------------- save / away ---

func save_game() -> void:
	save_t = 0.0
	state.save()


func _notification(what: int) -> void:
	if state == null:
		return
	match what:
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			save_game()
		NOTIFICATION_APPLICATION_RESUMED:
			welcome_back()


## Gold for the time away, shown when the game opens or comes back.
func welcome_back() -> void:
	if state.last_time <= 0:
		return
	var away := float(Time.get_unix_time_from_system() - state.last_time)
	var gold := state.offline_gold(away)
	if gold <= 0.0 or popup != null:
		return
	ask("자리를 비운 %s 동안\n용사들이 골드 %s을 모았어요!" % [Num.duration(minf(away, GameState.OFFLINE_MAX)), Num.fmt(gold)], "받기", func():
		state.earn(gold)
		sfx.play("coin")
		save_game(), false)
	state.last_time = int(Time.get_unix_time_from_system())


# --------------------------------------------------------------- popups ---

func toast(text_: String) -> void:
	toast_label.text = text_
	toast_t = 1.8


## A box in the middle of the screen with a message, a button and (if
## `cancel`) a 취소 button.
func ask(message: String, ok_text: String, on_ok: Callable, cancel := true) -> void:
	if popup != null:
		popup.queue_free()
	popup = ColorRect.new()
	(popup as ColorRect).color = Color(0, 0, 0, 0.6)
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var p := Ui.card(Ui.CARD, 24)
	p.custom_minimum_size = Vector2(460, 0)
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	p.add_child(col)
	var l := Ui.text(message, 26)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var ok := Ui.button(ok_text, Ui.GREEN, Vector2(170, 70))
	ok.pressed.connect(func():
		close_popup()
		on_ok.call())
	row.add_child(ok)
	if cancel:
		var no := Ui.button("취소", Ui.GREY, Vector2(170, 70))
		no.pressed.connect(close_popup)
		row.add_child(no)


func close_popup() -> void:
	if popup != null:
		popup.queue_free()
		popup = null


func offer_update(version: String, size_mb: float) -> void:
	ask("새 버전 %s이 나왔어요! (%.1fMB)\n지금 업데이트할까요?" % [version, size_mb], "업데이트", func():
		toast("내려받는 중…")
		updater.progress.connect(func(f: float): toast("내려받는 중… %d%%" % roundi(f * 100.0)))
		updater.failed.connect(func(m: String): toast(m))
		updater.download())
