extends Control
## The whole screen in portrait: the fight on top, then the stage bar, the
## skills, and tabs to grow the hero (강화), recruit allies (동료), start over
## stronger (환생) and see records (정보).

const SAVE_EVERY := 15.0
## Screen pixels per pixel of the fight.
const VIEW_SCALE := 4
const AMOUNTS := [1, 10, 100, -1]

var state: GameState
var sfx: Sfx
var battle: Battle
var viewport: SubViewport
var view: TextureRect
var updater: Updater
var gold_label: Label
var soul_label: Label
var gem_label: Label
var stage_label: Label
var land_label: Label
var progress: HBoxContainer
var boss_bar: ProgressBar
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


func _ready() -> void:
	state = GameState.load_or_new()
	sfx = Sfx.new()
	add_child(sfx)
	sfx.on = state.sound
	set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var bg := ColorRect.new()
	bg.color = Ui.PANEL_DARK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	add_child(col)
	build_battle(col)
	build_stage_bar(col)
	build_skills(col)
	build_tabs(col)
	toast_label = Ui.text("", 24, Ui.GOLD)
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	toast_label.offset_top = 130
	add_child(toast_label)
	show_tab("hero")
	welcome_back()
	updater = Updater.new()
	add_child(updater)
	updater.available.connect(offer_update)


# ---------------------------------------------------------------- build ---

func build_battle(col: VBoxContainer) -> void:
	viewport = SubViewport.new()
	viewport.size = Battle.VIEW * Battle.ZOOM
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
	view.custom_minimum_size = Vector2(Battle.VIEW) * VIEW_SCALE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.gui_input.connect(on_view_input)
	col.add_child(view)
	# Purse and stage over the top of the fight.
	var top := HBoxContainer.new()
	top.position = Vector2(12, 8)
	top.size = Vector2(516, 40)
	top.add_theme_constant_override("separation", 6)
	view.add_child(top)
	top.add_child(Ui.icon("coin", 4))
	gold_label = Ui.text("0", 36, Ui.GOLD)
	top.add_child(gold_label)
	var gap0 := Control.new()
	gap0.custom_minimum_size.x = 14
	top.add_child(gap0)
	top.add_child(Ui.icon("gem", 4))
	gem_label = Ui.text("0", 36, Art.PAL["m"])
	top.add_child(gem_label)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gap)
	top.add_child(Ui.icon("i_soul", 3))
	soul_label = Ui.text("0", 24, Art.PAL["c"])
	top.add_child(soul_label)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE


func build_stage_bar(col: VBoxContainer) -> void:
	var p := Ui.panel(Ui.PANEL)
	col.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 0)
	names.custom_minimum_size.x = 170
	row.add_child(names)
	stage_label = Ui.text("", 24)
	names.add_child(stage_label)
	land_label = Ui.text("", 24, Color(0.8, 0.78, 0.9), false)
	names.add_child(land_label)
	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(mid)
	progress = HBoxContainer.new()
	progress.add_theme_constant_override("separation", 3)
	for k in GameState.KILLS_PER_STAGE:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(15, 18)
		progress.add_child(pip)
	mid.add_child(progress)
	boss_bar = ProgressBar.new()
	boss_bar.show_percentage = false
	boss_bar.custom_minimum_size = Vector2(150, 18)
	var under := StyleBoxFlat.new()
	under.bg_color = Ui.INK
	var fill := StyleBoxFlat.new()
	fill.bg_color = Ui.RED
	boss_bar.add_theme_stylebox_override("background", under)
	boss_bar.add_theme_stylebox_override("fill", fill)
	mid.add_child(boss_bar)
	boss_button = Ui.button("보스 도전", Ui.RED, Vector2(150, 60))
	boss_button.pressed.connect(func():
		battle.challenge_boss()
		sfx.play("buy")
		refresh_stage())
	row.add_child(boss_button)
	auto_boss_button = Ui.button("", Ui.GREY, Vector2(150, 60))
	auto_boss_button.pressed.connect(func():
		state.auto_boss = not state.auto_boss
		if state.auto_boss and state.farming:
			battle.challenge_boss()
		refresh_stage())
	row.add_child(auto_boss_button)


func build_skills(col: VBoxContainer) -> void:
	var p := Ui.panel(Ui.PANEL_DARK)
	col.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(row)
	for id in GameState.SKILLS:
		var s: Array = GameState.SKILLS[id]
		var b := Ui.button("", Ui.PANEL, Vector2(96, 96))
		b.icon = Art.tex(s[1])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_theme_constant_override("icon_max_width", 48)
		var sid: String = id
		b.pressed.connect(func():
			if battle.use_skill(sid):
				refresh_skills()
			elif not battle.skill_open(sid):
				toast("스테이지 %d에서 배워요" % int(GameState.SKILLS[sid][4]))
			elif battle.enemy == null:
				toast("몬스터가 오면 쓸 수 있어요"))
		var cd := Ui.text("", 36)
		cd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(cd)
		row.add_child(b)
		skill_buttons[id] = b
	auto_skill_button = Ui.button("", Ui.GREY, Vector2(110, 96))
	auto_skill_button.pressed.connect(func():
		state.auto_skills = not state.auto_skills
		refresh_skills())
	row.add_child(auto_skill_button)


func build_tabs(col: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 0)
	col.add_child(bar)
	for t in [["hero", "강화"], ["allies", "동료"], ["rebirth", "환생"], ["info", "정보"]]:
		var b := Ui.button(t[1], Ui.PANEL, Vector2(0, 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var id: String = t[0]
		b.pressed.connect(func(): show_tab(id))
		bar.add_child(b)
		tab_buttons[id] = b
	var p := Ui.panel(Ui.PANEL_DARK)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(p)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	scroll.add_child(content)


# ----------------------------------------------------------------- tabs ---

func show_tab(id: String) -> void:
	tab = id
	for k in tab_buttons:
		Ui.style_button(tab_buttons[k], Ui.BLUE if k == id else Ui.PANEL)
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


func amount_row() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.alignment = BoxContainer.ALIGNMENT_END
	content.add_child(row)
	row.add_child(Ui.text("한 번에", 24, Color(0.8, 0.78, 0.9), false))
	for a in AMOUNTS:
		var b := Ui.button("최대" if a < 0 else "x%d" % a, Ui.GREEN if a == amount else Ui.PANEL, Vector2(84, 52))
		var v: int = a
		b.pressed.connect(func():
			amount = v
			show_tab(tab))
		row.add_child(b)


## One upgrade (a String id) or ally (an int) with its buy button.
func add_row(key: Variant) -> void:
	var p := Ui.panel(Ui.PANEL)
	content.add_child(p)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	p.add_child(row)
	var pic := ""
	if key is String:
		pic = GameState.UPGRADES[key][1]
	else:
		pic = GameState.ALLIES[key][1]
	var frame := Ui.panel(Ui.PANEL_DARK)
	frame.custom_minimum_size = Vector2(72, 72)
	if key is String:
		frame.add_child(Ui.icon(pic, 4))
	else:
		frame.add_child(Ui.picture(Sprites.portrait(pic), 64))
	row.add_child(frame)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	var title := Ui.text("", 24)
	texts.add_child(title)
	var info := Ui.text("", 24, Color(0.82, 0.8, 0.92), false)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(info)
	var buy := Ui.button("", Ui.GREEN, Vector2(180, 84))
	buy.icon = Art.tex("coin")
	buy.expand_icon = true
	buy.add_theme_constant_override("icon_max_width", 24)
	buy.pressed.connect(func(): buy_row(key))
	row.add_child(buy)
	rows.append({"key": key, "title": title, "info": info, "buy": buy, "panel": p})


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
			r.title.text = "%s  Lv.%d" % [u[0], lvl]
			r.info.text = upgrade_text(key)
			if n <= 0:
				buy.text = "최고 레벨"
				buy.disabled = true
			else:
				var cost := state.upgrade_cost(key, n)
				buy.text = "강화 +%d\n%s" % [n, Num.fmt(cost)]
				buy.disabled = cost > state.gold
		else:
			var i: int = key
			var a: Array = GameState.ALLIES[i]
			var open := state.ally_open(i)
			r.panel.modulate = Color.WHITE if open else Color(0.6, 0.6, 0.7)
			r.title.text = "%s  Lv.%d" % [a[0], state.allies[i]]
			if not open:
				r.info.text = "스테이지 %d에서 만나요" % int(a[4])
				buy.text = "잠김"
				buy.disabled = true
				continue
			if i == 3:
				r.info.text = "모든 피해 +%s%%" % Num.fmt((state.priest_bonus() - 1.0) * 100.0)
			else:
				r.info.text = "초당 피해 %s" % Num.fmt(state.ally_dps(i))
			var n := state.ally_count(i, amount)
			var cost := state.ally_cost(i, n)
			buy.text = ("고용" if state.allies[i] == 0 else "+%d" % n) + "\n" + Num.fmt(cost)
			buy.disabled = cost > state.gold


func upgrade_text(id: String) -> String:
	match id:
		"atk":
			return "피해 %s" % Num.fmt(state.hero_hit())
		"tap":
			return "탭 피해 %s" % Num.fmt(state.tap_hit())
		"spd":
			return "초당 %.2f번 공격" % state.swings_per_sec()
		"crit":
			return "확률 %d%%" % roundi(state.crit_chance() * 100.0)
		"critd":
			return "피해 %.1f배" % state.crit_mult()
		"gold":
			return "골드 %d%%" % roundi(state.gold_bonus() * 100.0)
	return ""


func build_rebirth() -> void:
	var p := Ui.panel(Ui.PANEL)
	content.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	p.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	head.add_child(Ui.icon("i_soul", 5))
	head.add_child(Ui.text("영혼석  %d개" % state.souls, 36, Art.PAL["c"]))
	var body := Ui.text("", 24, Color(0.9, 0.88, 0.96), false)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 480
	col.add_child(body)
	var got := state.rebirth_souls()
	body.text = "영혼석 1개마다 모든 피해와 골드가 10%%씩 늘어나요. (지금 +%d%%)\n\n" % (state.souls * 10)
	if got > 0:
		body.text += "지금 환생하면 영혼석 %d개를 얻어요.\n골드, 강화, 동료는 처음으로 돌아가고 스테이지 1부터 다시 시작해요." % got
	else:
		body.text += "스테이지 %d에 닿으면 환생할 수 있어요. (최고 스테이지 %d)" % [GameState.REBIRTH_STAGE, state.best_stage]
	var b := Ui.button("환생하기 (+%d)" % got if got > 0 else "아직 환생할 수 없어요", Art.PAL["P"], Vector2(0, 80), 36)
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
	var p := Ui.panel(Ui.PANEL)
	content.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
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
		var k := Ui.text(l[0], 24, Color(0.82, 0.8, 0.92), false)
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(k)
		row.add_child(Ui.text(l[1], 24))
	var sound := Ui.button("소리 켜짐" if state.sound else "소리 꺼짐", Ui.GREEN if state.sound else Ui.GREY, Vector2(0, 64))
	sound.pressed.connect(func():
		state.sound = not state.sound
		sfx.on = state.sound
		save_game()
		show_tab("info"))
	col.add_child(sound)
	var coupon := Ui.button("쿠폰 입력", Ui.BLUE, Vector2(0, 64))
	coupon.pressed.connect(ask_coupon)
	col.add_child(coupon)


## A box to type a coupon code into.
func ask_coupon() -> void:
	var field := LineEdit.new()
	field.placeholder_text = "쿠폰 번호"
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size = Vector2(0, 64)
	field.add_theme_font_size_override("font_size", 30)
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
	soul_label.text = str(state.souls)
	refresh_t -= delta
	if refresh_t <= 0.0:
		refresh_t = 0.2
		refresh_stage()
		refresh_skills()
		if tab in ["hero", "allies"]:
			refresh_rows()
	save_t += delta
	if save_t >= SAVE_EVERY:
		save_game()
	toast_t = maxf(0.0, toast_t - delta)
	toast_label.modulate.a = clampf(toast_t / 0.4, 0.0, 1.0)


func refresh_stage() -> void:
	stage_label.text = "스테이지 %d" % state.stage
	land_label.text = GameState.LANDS[GameState.land_of(state.stage)][0]
	var boss := battle.enemy != null and battle.enemy_boss
	progress.visible = not boss
	boss_bar.visible = boss
	if boss:
		boss_bar.max_value = GameState.BOSS_TIME
		boss_bar.value = battle.boss_left
	for k in progress.get_child_count():
		var pip := progress.get_child(k) as ColorRect
		pip.color = Ui.GOLD if k < state.kills else Ui.INK
	boss_button.visible = state.farming
	auto_boss_button.visible = not state.farming
	auto_boss_button.text = "자동 보스\n%s" % ("켬" if state.auto_boss else "끔")
	Ui.style_button(auto_boss_button, Ui.GREEN if state.auto_boss else Ui.GREY)


func refresh_skills() -> void:
	for id in skill_buttons:
		var b: Button = skill_buttons[id]
		var cd: Label = b.get_child(0)
		var open := battle.skill_open(id)
		b.modulate = Color.WHITE if open else Color(0.45, 0.45, 0.55)
		var left: float = battle.cooldowns[id]
		cd.text = str(ceili(left)) if open and left > 0.0 else ""
		b.self_modulate = Color(0.6, 0.6, 0.7) if left > 0.0 else Color.WHITE
		Ui.style_button(b, Ui.GOLD.darkened(0.3) if battle.active[id] > 0.0 else Ui.PANEL)
	auto_skill_button.text = "자동\n스킬\n%s" % ("켬" if state.auto_skills else "끔")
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
	(popup as ColorRect).color = Color(0, 0, 0, 0.55)
	popup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(popup)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	popup.add_child(center)
	var p := Ui.panel(Ui.PANEL)
	p.custom_minimum_size = Vector2(440, 0)
	center.add_child(p)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	p.add_child(col)
	var l := Ui.text(message, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var ok := Ui.button(ok_text, Ui.GREEN, Vector2(160, 64))
	ok.pressed.connect(func():
		close_popup()
		on_ok.call())
	row.add_child(ok)
	if cancel:
		var no := Ui.button("취소", Ui.GREY, Vector2(160, 64))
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
