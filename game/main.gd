extends Control
## The whole screen in portrait: the fight over its painted background with
## the purse and stage laid on top, then the skill slots, and tabs to grow
## the hero (강화), recruit allies (동료), collect weapons (무기), learn skills
## (스킬) and start over stronger (환생). The portrait opens records (정보).

const SAVE_EVERY := 15.0
## Screen pixels per layout pixel of the fight.
const VIEW_SCALE := 4
const AMOUNTS := [1, 10, 100, -1]
const TABS := [["hero", "강화", "Upgrade"], ["allies", "동료", ""], ["weapons", "무기", "Guard"],
	["skills", "스킬", "BookLight"], ["rebirth", "환생", "Alchemy"]]
## Icons for the hero's upgrades (art/icons).
const UPGRADE_ICONS := {"atk": "MagicWeapon", "spd": "Upgrade", "crit": "LuckUpgrade", "critd": "Fireball", "gold": "Money"}
const SLOTS := 6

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
var stage_plate: PanelContainer
var land_banner: Label
var boss_bar: ProgressBar
var boss_time: Label
var boss_button: Button
var auto_boss_button: Button
var speed_button: Button
## The six skill slots under the fight.
var slot_buttons: Array = []
## The weapon shown large in 무기.
var picked := -1
var rng := RandomNumberGenerator.new()
var auto_skill_button: Button
var tab_buttons := {}
var content: VBoxContainer
var scroll: ScrollContainer
# Dragging the list with a finger, from anywhere on it (buttons too).
var drag_from := Vector2.ZERO
var drag_scroll := 0.0
var drag_press := false
var dragging := false
var drag_target: Control = null
var fling := 0.0
var header_count: Label
var hold_button: Button = null
var hold_action := Callable()
var hold_t := 0.0
var hold_count := 0
const HOLD_DELAY := 0.4
const HOLD_EVERY := 0.15
const HOLD_FASTEST := 0.03
const DRAG_START := 14.0
var tab := "hero"
var amount := 1
var rows: Array = []
var refresh_t := 0.0
var save_t := 0.0
var toast_label: Label
var toast_t := 0.0
var popup: Control
var shade: Texture2D


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _ready() -> void:
	state = GameState.load_or_new()
	Engine.time_scale = state.speed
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
		var cleared := state.stage - 1
		toast("스테이지 %d!  다이아 +%d · 스킬북 +%d" % [state.stage, GameState.boss_gems(cleared), GameState.boss_books(cleared)])
		if tab in ["weapons", "skills"]:
			show_tab(tab)
		save_game())
	battle.boss_failed.connect(func(): refresh_stage())
	view = TextureRect.new()
	view.texture = viewport.get_texture()
	view.size = size
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(view)
	box.add_child(fade_rect(Color(Ui.NAVY, 0.0), Ui.NAVY, Rect2(0, size.y - 36, size.x, 36)))
	update_backdrop()
	build_hud(box)
	build_stage_plate(box)
	auto_boss_button = Ui.button("", Ui.GREEN, Vector2(108, 36), 15)
	auto_boss_button.position = Vector2(size.x - 118, 132)
	auto_boss_button.pressed.connect(func():
		state.auto_boss = not state.auto_boss
		if state.auto_boss and state.farming:
			battle.challenge_boss()
		refresh_stage())
	box.add_child(auto_boss_button)
	speed_button = Ui.button("", Ui.GREY, Vector2(108, 36), 15)
	speed_button.position = Vector2(size.x - 118, 176)
	speed_button.pressed.connect(func():
		state.speed = state.speed % GameState.MAX_SPEED + 1
		Engine.time_scale = state.speed
		save_game()
		refresh_stage())
	box.add_child(speed_button)
	# The land or boss name as the fight changes, drawn here in the UI font
	# rather than in the fight's tiny pixels.
	battle.banner.visible = false
	land_banner = Ui.text("", 26, Color.WHITE)
	land_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	land_banner.position = Vector2(0, 226)
	land_banner.size = Vector2(size.x, 40)
	land_banner.modulate.a = 0.0
	box.add_child(land_banner)


## Who you are, how strong, and the purse.
func build_hud(box: Control) -> void:
	var face := Ui.tile(Sprites.portrait("dot"), 84, Ui.BLUE.darkened(0.25))
	face.position = Vector2(12, 10)
	box.add_child(face)
	# The portrait opens the records (정보).
	var open_info := Button.new()
	open_info.flat = true
	open_info.focus_mode = Control.FOCUS_NONE
	open_info.position = face.position
	open_info.size = Vector2(84, 96)
	open_info.pressed.connect(func(): show_tab("info"))
	box.add_child(open_info)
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


## The land and stage, kills so far, and the boss's clock: a small plate
## in the corner so the fight stays in view.
func build_stage_plate(box: Control) -> void:
	stage_plate = PanelContainer.new()
	var sb := Ui.flat(Color(Ui.NAVY_DEEP, 0.55), 14, 0, 1, Color(1, 1, 1, 0.1))
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 5
	sb.content_margin_bottom = 7
	stage_plate.add_theme_stylebox_override("panel", sb)
	stage_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_plate.position = Vector2(10, 130)
	box.add_child(stage_plate)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_plate.add_child(row)
	var left := VBoxContainer.new()
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_theme_constant_override("separation", 3)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(left)
	stage_label = Ui.text("", 18)
	stage_label.add_theme_constant_override("outline_size", 4)
	left.add_child(stage_label)
	progress = HBoxContainer.new()
	progress.add_theme_constant_override("separation", 3)
	progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in GameState.KILLS_PER_STAGE:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(13, 8)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.add_child(pip)
	left.add_child(progress)
	boss_row = HBoxContainer.new()
	boss_row.add_theme_constant_override("separation", 6)
	boss_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(boss_row)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(110, 10)
	boss_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	boss_bar.add_theme_stylebox_override("background", Ui.flat(Ui.INK, 5))
	boss_bar.add_theme_stylebox_override("fill", Ui.flat(Ui.RED, 5))
	boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_row.add_child(boss_bar)
	boss_time = Ui.text("", 16, Ui.GOLD, true, true)
	boss_time.add_theme_constant_override("outline_size", 4)
	boss_row.add_child(boss_time)
	boss_button = Ui.button("보스 도전", Ui.RED, Vector2(86, 36), 16)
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
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	p.add_theme_stylebox_override("panel", sb)
	col.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(row)
	for k in SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(66, 66)
		b.focus_mode = Control.FOCUS_NONE
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var slot: int = k
		b.pressed.connect(func(): press_slot(slot))
		# Children: 0 the cool-down number, 1 the dark sweep, 2 the small text below.
		var cd := Ui.text("", 28, Color.WHITE, true, true)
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
		sweep.offset_left = 6
		sweep.offset_top = 6
		sweep.offset_right = -6
		sweep.offset_bottom = -6
		sweep.max_value = 1.0
		sweep.step = 0.0
		sweep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(sweep)
		var under := Ui.text("", 16, Ui.SOFT)
		under.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		under.grow_horizontal = Control.GROW_DIRECTION_BOTH
		under.offset_top = -12
		under.offset_bottom = 10
		under.z_index = 1
		b.add_child(under)
		row.add_child(b)
		slot_buttons.append(b)
	auto_skill_button = Ui.button("", Ui.GREEN, Vector2(84, 66), 20)
	auto_skill_button.pressed.connect(func():
		state.auto_skills = not state.auto_skills
		refresh_skills())
	row.add_child(auto_skill_button)


## A tap on a skill slot: use its skill, or open 스킬 for an empty one.
func press_slot(k: int) -> void:
	if k >= state.slots():
		toast("스테이지 %d에서 열려요" % GameState.SLOT_STAGES[k])
	elif k >= state.equipped.size():
		show_tab("skills")
	else:
		var id: String = state.equipped[k]
		if battle.use_skill(id):
			refresh_skills()
		elif battle.enemy == null:
			toast("몬스터가 오면 쓸 수 있어요")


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
	# Never as wide as what's in it: a long line is cut, the screen stays put.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.get_v_scroll_bar().custom_minimum_size.x = 6
	scroll.scroll_deadzone = 100000  # our own dragging below does it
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
	# Staying on the same tab keeps the scroll where it was.
	var keep := scroll.scroll_vertical if id == tab else 0
	tab = id
	scroll.set_deferred("scroll_vertical", keep)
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
		"weapons":
			build_weapons()
		"skills":
			build_skills_tab()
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
	# Flow boxes wrap long numbers onto a new line instead of widening
	# the row (and with it the whole screen).
	var head := HFlowContainer.new()
	head.add_theme_constant_override("h_separation", 10)
	texts.add_child(head)
	var title := Ui.text("", 27)
	head.add_child(title)
	var lvl := Ui.text("", 24, Ui.GOLD, true, true)
	lvl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(lvl)
	var line := HFlowContainer.new()
	line.add_theme_constant_override("h_separation", 8)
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
	hold_repeat(buy, func(): buy_row(key))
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


## A title with an icon on the left and a counter pill on the right.
func tab_header(title: String, icon: Texture2D, count_icon: Texture2D, count: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	content.add_child(row)
	row.add_child(Ui.picture(icon, 44))
	var t := Ui.text(title, 32)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(t)
	var v := Ui.text(count, 22, Color.WHITE, true, true)
	header_count = v
	var c := Ui.capsule(Ui.picture(count_icon, 30), v, 170)
	c.add_theme_stylebox_override("panel", Ui.flat(Ui.NAVY_DEEP, 22, 0, 2, Ui.CARD_EDGE))
	row.add_child(c)
	return row


## The tile colour of a weapon grade.
static func grade_color(id: int) -> Color:
	return GameState.GRADES[GameState.weapon_grade(id)][2]


static func weapon_pic(id: int) -> Texture2D:
	return load(GameState.weapon_icon(id))


func build_weapons() -> void:
	if picked < 0 or not state.owns(picked):
		picked = state.weapon
	var head := tab_header("무기", Ui.pic("Guard"), Ui.pic("BookLight"), "도감 %d/50" % state.weapons.size())
	head.add_child(enhance_all_button())
	chest_banner()
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	for id in 50:
		grid.add_child(weapon_tile(id))


## The chosen weapon, large, with what it gives and its buttons.
func weapon_card(id: int, parent: Control = null) -> void:
	var p := Ui.card()
	(parent if parent != null else content).add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(128, 128)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(holder)
	holder.add_child(Ui.tile(weapon_pic(id), 128, grade_color(id).darkened(0.25)))
	var plus := Ui.badge("+%d" % state.weapon_level(id), Ui.NAVY_DEEP, 20)
	plus.position = Vector2(70, 92)
	holder.add_child(plus)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 4)
	row.add_child(mid)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	mid.add_child(head)
	var g: Array = GameState.GRADES[GameState.weapon_grade(id)]
	head.add_child(Ui.badge(g[0], g[2], 18))
	head.add_child(Ui.text(GameState.weapon_name(id), 26))
	var stars := HBoxContainer.new()
	stars.add_theme_constant_override("separation", 2)
	mid.add_child(stars)
	for k in GameState.WEAPON_MAX:
		stars.add_child(Ui.text("★", 22, Ui.GOLD if k < state.weapon_level(id) else Ui.GREY))
	for line in [["장착 효과", true], ["보유 효과", false]]:
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 8)
		mid.add_child(l)
		l.add_child(Ui.badge(line[0], Ui.NAVY_DEEP, 16))
		l.add_child(Ui.text("공격력 +%s%%" % Num.fmt(GameState.weapon_power(id, state.weapon_level(id), line[1]) * 100.0), 20, Ui.GOLD, false))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 22)
	bar.max_value = GameState.COPIES_TO_ENHANCE
	bar.value = mini(state.spares(id), GameState.COPIES_TO_ENHANCE)
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", Ui.flat(Ui.NAVY_DEEP, 11))
	bar.add_theme_stylebox_override("fill", Ui.flat(Ui.PURPLE, 11))
	var count := Ui.text("%d / %d" % [state.spares(id), GameState.COPIES_TO_ENHANCE], 16)
	count.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(count)
	mid.add_child(bar)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(right)
	var equip := Ui.button("장착 중" if id == state.weapon else "장착", Ui.GREEN.darkened(0.15) if id == state.weapon else Ui.BLUE, Vector2(120, 52), 22)
	equip.disabled = id == state.weapon
	equip.add_theme_stylebox_override("disabled", Ui.flat(Ui.GREEN.darkened(0.3), 16))
	equip.pressed.connect(func():
		if state.equip_weapon(id):
			sfx.play("buy")
			save_game()
			weapon_changed(id))
	right.add_child(equip)
	var max_ := state.weapon_level(id) >= GameState.WEAPON_MAX
	var up := Ui.button("최고 강화" if max_ else "강화\n같은 무기 %d개" % GameState.COPIES_TO_ENHANCE, Ui.GREEN, Vector2(120, 76), 20)
	up.disabled = not state.can_enhance(id)
	up.pressed.connect(func():
		if state.enhance_weapon(id):
			sfx.play("boss")
			toast("%s +%d!" % [GameState.weapon_name(id), state.weapon_level(id)])
			save_game()
			weapon_changed(id))
	right.add_child(up)


## 일괄 강화: enhances every weapon its copies allow, beside the 도감 count.
func enhance_all_button() -> Button:
	var all := Ui.button("일괄 강화", Ui.GREEN, Vector2(118, 50), 20)
	all.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	all.disabled = state.enhanceable() == 0
	all.pressed.connect(func():
		var gained := state.enhance_all()
		if gained > 0:
			sfx.play("boss")
			toast("무기 %d번 강화했어요!" % gained)
			save_game()
		show_tab("weapons"))
	return all


## After equipping or enhancing: redraw the tab where it was scrolled to,
## and the weapon's pop-up if it was open.
func weapon_changed(id: int) -> void:
	show_tab("weapons")
	if popup != null and popup.has_meta("weapon"):
		weapon_popup(id)


## A weapon's card over the grid, so one far down the list can be looked at,
## equipped or enhanced right where it is.
func weapon_popup(id: int) -> void:
	close_popup()
	popup = ColorRect.new()
	(popup as ColorRect).color = Color(0, 0, 0, 0.6)
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.z_index = 50
	popup.set_meta("weapon", id)
	popup.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_popup())
	add_child(popup)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_PASS
	popup.add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(516, 0)
	col.add_theme_constant_override("separation", 12)
	center.add_child(col)
	weapon_card(id, col)
	var close := Ui.button("닫기", Ui.GREY, Vector2(170, 64))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(close_popup)
	col.add_child(close)


## The forge chest: one or ten weapons for diamonds.
func chest_banner() -> void:
	var p := PanelContainer.new()
	var sb := Ui.flat(Color8(232, 120, 50), 18, 0, 3, Color8(255, 190, 110))
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	p.add_theme_stylebox_override("panel", sb)
	content.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	row.add_child(Ui.picture(load("res://art/weapons/Hammer.png"), 64))
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(names)
	var t := Ui.text("대장간 상자", 30)
	t.add_theme_color_override("font_outline_color", Color8(120, 40, 20))
	names.add_child(t)
	names.add_child(Ui.text("희귀 이상 확률 UP!", 18, Color8(255, 236, 200), false))
	for n in [1, 10]:
		var cost := GameState.CHEST_ONE if n == 1 else GameState.CHEST_TEN
		var b := Ui.button("%d회\n%s" % [n, "무료" if state.unlimited else Num.fmt(cost)], Ui.BLUE if n == 1 else Ui.PURPLE, Vector2(108, 76), 20)
		b.icon = Art.tex("gem")
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 22)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b.disabled = state.gems < cost
		var times: int = n
		b.pressed.connect(func(): open_chest(times))
		row.add_child(b)


func open_chest(n: int) -> void:
	var got := state.open_chest(n, rng)
	if got.is_empty():
		toast("다이아가 모자라요")
		return
	sfx.play("boss")
	save_game()
	picked = got.max()
	show_tab("weapons")
	ask("대장간 상자에서\n무기 %d개를 얻었어요!" % got.size(), "확인", func(): pass, false)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for id in got:
		var t := Ui.tile(weapon_pic(id), 76, grade_color(id))
		t.tooltip_text = GameState.weapon_name(id)
		grid.add_child(t)
	var center := CenterContainer.new()
	center.add_child(grid)
	var col: VBoxContainer = popup.find_children("*", "VBoxContainer", true, false)[0]
	col.add_child(center)
	col.move_child(center, 1)


## One weapon in the collection grid; unknown ones are dark shapes.
## Pins `c` to the middle of its parent's width, `top` to `bottom` down.
func centre_x(c: Control, w: float, top: float, bottom: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.offset_left = -w / 2.0
	c.offset_right = w / 2.0
	c.offset_top = top
	c.offset_bottom = bottom


func weapon_tile(id: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(92, 112)
	b.focus_mode = Control.FOCUS_NONE
	var owned := state.owns(id)
	var fill := grade_color(id) if owned else Ui.NAVY_DEEP
	var sb := Ui.flat(fill.darkened(0.1), 16, 5, 3 if id == picked else 0, Color.WHITE)
	if id != picked:
		sb.border_width_bottom = 5
		sb.border_color = fill.darkened(0.45)
	for s_ in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(s_, sb)
	var pic := Ui.picture(weapon_pic(id), 64)
	centre_x(pic, 64, 8, 72)
	if not owned:
		pic.modulate = Color(0, 0, 0, 0.85)
	b.add_child(pic)
	if owned:
		var lv := Ui.text("+%d" % state.weapon_level(id), 18, Color.WHITE, true, true)
		lv.position = Vector2(8, 80)
		b.add_child(lv)
		var c := Ui.text("%d/%d" % [state.spares(id), GameState.COPIES_TO_ENHANCE], 16, Ui.GOLD if state.can_enhance(id) else Ui.SOFT)
		c.position = Vector2(50, 82)
		b.add_child(c)
		if id == state.weapon:
			var e := Ui.badge("E", Ui.GREEN, 16)
			e.position = Vector2(60, 4)
			b.add_child(e)
		b.pressed.connect(func():
			picked = id
			show_tab("weapons")
			weapon_popup(id))
	else:
		var q := Ui.text("?", 34, Color.WHITE)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		centre_x(q, 92, 8, 72)
		b.add_child(q)
		var g := Ui.text(GameState.GRADES[GameState.weapon_grade(id)][0], 16, grade_color(id).lightened(0.2))
		g.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		centre_x(g, 92, 82, 104)
		b.add_child(g)
		b.pressed.connect(func(): toast("아직 없는 %s 무기예요" % GameState.GRADES[GameState.weapon_grade(id)][0]))
	return b


func build_skills_tab() -> void:
	state.learn()
	tab_header("스킬", Ui.pic("BookLight"), Ui.pic("BookLight"), "스킬북 %s" % ("무한" if state.unlimited else Num.fmt(state.books)))
	# The slots: what the party uses in the fight.
	var p := Ui.card()
	content.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	p.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	head.add_child(Ui.text("장착 슬롯", 24))
	var n := Ui.text("%d / %d" % [state.equipped.size(), state.slots()], 22, Ui.GOLD, true, true)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(n)
	head.add_child(Ui.text("눌러서 빼기", 18, Ui.SOFT, false))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(row)
	for k in SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(70, 70)
		b.focus_mode = Control.FOCUS_NONE
		b.expand_icon = true
		b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var locked := k >= state.slots()
		if k < state.equipped.size():
			var id: String = state.equipped[k]
			b.icon = Ui.pic(GameState.SKILLS[id][1])
			b.pressed.connect(func():
				state.unequip_skill(id)
				save_game()
				show_tab("skills"))
		elif locked:
			b.text = "St.%d" % GameState.SLOT_STAGES[k]
		var st := round_style(Ui.CARD if k < state.equipped.size() else Ui.NAVY_DEEP, Ui.GOLD.darkened(0.2) if k < state.equipped.size() else Ui.GREY.darkened(0.3), 3)
		for s_ in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(s_, st)
		b.add_theme_font_override("font", Ui.font_ui)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", Ui.SOFT)
		row.add_child(b)
	for id in GameState.SKILLS:
		skill_row(id)


## One skill: what it does, whether it is in a slot, and its level-up.
func skill_row(id: String) -> void:
	var sk: Array = GameState.SKILLS[id]
	var open := state.skill_open(id)
	var p := Ui.card(Ui.CARD if open else Ui.NAVY_DEEP)
	content.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	row.add_child(Ui.tile(Ui.pic(sk[1] + ("" if open else "Disabled")), 72))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 4)
	row.add_child(texts)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	texts.add_child(head)
	head.add_child(Ui.text(sk[0], 25, Color.WHITE if open else Ui.SOFT))
	if not open:
		var why := Ui.text("스테이지 %d를 깨면 배울 수 있어요" % int(sk[4]), 19, Ui.SOFT, false)
		texts.add_child(why)
		return
	var lv := Ui.text("Lv.%d" % state.skill_level(id), 22, Ui.GOLD, true, true)
	lv.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(lv)
	var on: bool = id in state.equipped
	var tag := Ui.button("장착 중" if on else "장착", Ui.GREEN.darkened(0.1) if on else Ui.BLUE, Vector2(84, 38), 17)
	tag.disabled = not on and state.equipped.size() >= state.slots()
	tag.pressed.connect(func():
		if id in state.equipped:
			state.unequip_skill(id)
		elif not state.equip_skill(id):
			toast("빈 슬롯이 없어요")
		save_game()
		show_tab("skills"))
	head.add_child(tag)
	var what := Ui.text(state.skill_text(id), 19, Ui.SOFT, false)
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(what)
	var up := Ui.button("", Ui.GOLD.darkened(0.1), Vector2(112, 76), 20)
	up.icon = Ui.pic("BookLight")
	up.expand_icon = true
	up.add_theme_constant_override("icon_max_width", 26)
	up.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	up.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var show := func():
		var cost := state.book_cost(id)
		up.text = "레벨 업\nx%s" % ("0" if state.unlimited else str(cost))
		up.disabled = state.books < cost
		lv.text = "Lv.%d" % state.skill_level(id)
		what.text = state.skill_text(id)
		header_count.text = "스킬북 %s" % ("무한" if state.unlimited else Num.fmt(state.books))
	show.call()
	# A tap levels once; holding keeps levelling while the books last.
	hold_repeat(up, func():
		if state.level_skill(id):
			sfx.play("buy")
			show.call())
	up.button_up.connect(save_game)
	row.add_child(up)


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


# ---------------------------------------------------------- hold to buy ---

## A tap does `action` once; holding the button keeps doing it, faster and
## faster, until the finger lifts (or the button can't any more).
func hold_repeat(b: Button, action: Callable) -> void:
	b.button_down.connect(func():
		hold_button = b
		hold_action = action
		hold_t = HOLD_DELAY
		hold_count = 0)
	b.pressed.connect(func():
		# The lift after a hold has already bought enough.
		if hold_button == b and hold_count > 0:
			hold_button = null
			return
		hold_button = null
		action.call())


func tick_hold(delta: float) -> void:
	if hold_button == null:
		return
	# The lift (and its `pressed`) comes before this, in the input.
	if not is_instance_valid(hold_button) or not hold_button.is_pressed() or hold_button.disabled or dragging:
		hold_button = null
		return
	hold_t -= delta
	while hold_t <= 0.0:
		hold_count += 1
		hold_action.call()
		hold_t += maxf(HOLD_FASTEST, HOLD_EVERY * pow(0.85, hold_count))
		if not is_instance_valid(hold_button) or hold_button.disabled:
			break


# ------------------------------------------------------------- dragging ---

## Drags the list from wherever the finger lands. A press that turns into a
## drag lets go of the button under it, so scrolling never buys anything.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drag_press = popup == null and scroll.get_global_rect().has_point(event.position)
			dragging = false
			fling = 0.0
			drag_from = event.position
			drag_scroll = scroll.scroll_vertical
			drag_target = get_viewport().gui_get_hovered_control()
		elif drag_press:
			drag_press = false
			if dragging:
				dragging = false
				get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and drag_press:
		var dy: float = event.position.y - drag_from.y
		if not dragging and absf(dy) > DRAG_START:
			dragging = true
			drag_from.y += signf(dy) * DRAG_START
			dy = event.position.y - drag_from.y
			let_go(drag_target)
		if dragging:
			var before := scroll.scroll_vertical
			scroll.scroll_vertical = roundi(drag_scroll - dy)
			fling = lerpf(fling, float(scroll.scroll_vertical - before) / maxf(get_process_delta_time(), 0.001), 0.5)
			get_viewport().set_input_as_handled()


## Cancels a half-made press on `c` (or the button it sits in).
func let_go(c: Control) -> void:
	while c != null and not c is BaseButton:
		c = c.get_parent() as Control
	if c != null:
		var b := c as BaseButton
		if not b.disabled:
			b.disabled = true
			b.disabled = false


# ------------------------------------------------------------- per frame ---

func _process(game_delta: float) -> void:
	# The fight runs at the chosen speed; the menus keep real time.
	var delta := game_delta / maxf(Engine.time_scale, 0.001)
	state.top_up()
	tick_hold(delta)
	if not dragging and absf(fling) > 20.0:
		scroll.scroll_vertical += roundi(fling * delta)
		fling *= exp(-4.0 * delta)
	elif not dragging:
		fling = 0.0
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
	land_banner.text = battle.banner.text
	land_banner.modulate.a = battle.banner.modulate.a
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
		pip.add_theme_stylebox_override("panel", Ui.flat(Ui.GOLD if k < state.kills else Color(Ui.INK, 0.8), 4))
	boss_button.visible = state.farming
	stage_plate.reset_size()
	auto_boss_button.text = "자동 보스 %s" % ("ON" if state.auto_boss else "OFF")
	Ui.style_button(auto_boss_button, Ui.GREEN if state.auto_boss else Ui.GREY)
	speed_button.text = "배속 x%d" % state.speed
	Ui.style_button(speed_button, [Ui.GREY, Ui.BLUE, Ui.PURPLE][state.speed - 1])


func refresh_skills() -> void:
	for k in slot_buttons.size():
		var b: Button = slot_buttons[k]
		var cd: Label = b.get_child(0)
		var sweep: TextureProgressBar = b.get_child(1)
		var under: Label = b.get_child(2)
		var st: StyleBoxFlat
		if k < state.equipped.size():
			var id: String = state.equipped[k]
			var left: float = battle.cooldowns[id]
			var on: bool = battle.active[id] > 0.0
			b.icon = Ui.pic(GameState.SKILLS[id][1])
			cd.text = str(ceili(left)) if left > 0.0 else ""
			sweep.value = left / float(GameState.SKILLS[id][2])
			under.text = "Lv.%d" % state.skill_level(id)
			st = round_style(Ui.CARD, Ui.GOLD if on else Ui.CARD_EDGE, 5 if on else 3)
		else:
			var locked := k >= state.slots()
			b.icon = null
			cd.text = "" if locked else "+"
			sweep.value = 0.0
			under.text = "St.%d" % GameState.SLOT_STAGES[k] if locked else ""
			st = round_style(Ui.NAVY_DEEP, Ui.GREY.darkened(0.3), 3)
		for s_ in ["normal", "hover", "pressed", "disabled", "focus"]:
			b.add_theme_stylebox_override(s_, st)
	auto_skill_button.text = "AUTO\n%s" % ("ON" if state.auto_skills else "OFF")
	Ui.style_button(auto_skill_button, Ui.GREEN if state.auto_skills else Ui.GREY)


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
	popup.z_index = 50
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
