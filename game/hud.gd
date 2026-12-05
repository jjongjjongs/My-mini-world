class_name Hud
extends CanvasLayer
## On-screen interface: coins, menu buttons, joystick, jump/emote/chat
## buttons, chat log, toasts, prompts and minigame overlays.

signal jump_pressed
signal action_pressed
signal emote_chosen(name: String)
signal chat_sent(text: String)
signal menu(id: String)

const PINK := Color(1.0, 0.55, 0.65)
const INK := Color(0.28, 0.22, 0.35)

var ui_theme: Theme
var root: Control
var coins_label: Label
var quest_label: Label
var name_label: Label
var joystick: Joystick
var action_button: Button
var emote_bar: HBoxContainer
var chat_box: LineEdit
var chat_bar: HBoxContainer
var update_card: PanelContainer
var update_label: Label
var update_buttons: HBoxContainer
var play_controls := true
var info: PanelContainer
var chat_log: VBoxContainer
var toast_label: Label
var toast_time := 0.0
var overlay: Label
var menu_bar: HBoxContainer
var home_button: Button
var edit_button: Button
var touch := false
var controls: Array[Control] = []


static func style(color: Color, radius := 18, border := Color(1, 1, 1, 0.0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if border.a > 0:
		s.set_border_width_all(3)
		s.border_color = border
	s.shadow_color = Color(0.3, 0.2, 0.35, 0.25)
	s.shadow_size = 4
	s.shadow_offset = Vector2(0, 3)
	return s


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = preload("res://art/fonts/MiniWorldKR.otf")
	t.default_font_size = 22
	t.set_stylebox("normal", "Button", style(Color(1, 1, 1, 0.92)))
	t.set_stylebox("hover", "Button", style(Color(1, 0.95, 0.97)))
	t.set_stylebox("pressed", "Button", style(Color(1, 0.82, 0.88)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", style(Color(0.9, 0.9, 0.9, 0.7)))
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_focus_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.6))
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("normal", "LineEdit", style(Color(1, 1, 1, 0.95), 16))
	t.set_stylebox("focus", "LineEdit", style(Color(1, 1, 1, 1), 16, PINK))
	t.set_color("font_color", "LineEdit", INK)
	t.set_stylebox("panel", "PanelContainer", style(Color(1, 0.98, 0.99, 0.94), 24))
	t.set_stylebox("panel", "Panel", style(Color(1, 0.98, 0.99, 0.94), 24))
	return t


static func button(text: String, min_size := Vector2(0, 56), font_size := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _ready() -> void:
	layer = 5
	touch = DisplayServer.is_touchscreen_available()
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = make_theme()
	add_child(root)
	ui_theme = root.theme

	# Top left: name and coins.
	info = PanelContainer.new()
	info.position = Vector2(16, 14)
	root.add_child(info)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	info.add_child(row)
	name_label = Label.new()
	row.add_child(name_label)
	coins_label = Label.new()
	coins_label.add_theme_color_override("font_color", Color(0.85, 0.55, 0.05))
	row.add_child(coins_label)
	# What you have promised to bring someone.
	quest_label = Label.new()
	quest_label.add_theme_color_override("font_color", Color(0.85, 0.35, 0.5))
	quest_label.add_theme_font_size_override("font_size", 20)
	quest_label.visible = false
	row.add_child(quest_label)

	# Top right: menu.
	menu_bar = HBoxContainer.new()
	menu_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	menu_bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	menu_bar.offset_right = -16
	menu_bar.offset_left = -16
	menu_bar.offset_top = 14
	menu_bar.add_theme_constant_override("separation", 10)
	root.add_child(menu_bar)
	var dress := button("꾸미기")
	dress.pressed.connect(func(): menu.emit("dress"))
	menu_bar.add_child(dress)
	edit_button = button("가구 배치")
	edit_button.pressed.connect(func(): menu.emit("edit"))
	menu_bar.add_child(edit_button)
	home_button = button("우리 집")
	home_button.pressed.connect(func(): menu.emit("home"))
	menu_bar.add_child(home_button)

	# Chat log on the left.
	chat_log = VBoxContainer.new()
	chat_log.position = Vector2(18, 90)
	chat_log.custom_minimum_size = Vector2(420, 0)
	chat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(chat_log)

	# Bottom left: joystick (touch screens).
	joystick = Joystick.new()
	joystick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.offset_top = -320
	joystick.offset_right = 380
	joystick.visible = touch
	root.add_child(joystick)
	controls.append(joystick)

	# Bottom right: jump, emotes, chat.
	var pad := VBoxContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	pad.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	pad.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pad.offset_left = -20
	pad.offset_right = -20
	pad.offset_top = -20
	pad.offset_bottom = -20
	pad.alignment = BoxContainer.ALIGNMENT_END
	pad.add_theme_constant_override("separation", 10)
	root.add_child(pad)
	controls.append(pad)
	action_button = button("", Vector2(0, 64), 24)
	action_button.add_theme_stylebox_override("normal", style(PINK, 22))
	action_button.add_theme_color_override("font_color", Color.WHITE)
	action_button.visible = false
	action_button.pressed.connect(func(): action_pressed.emit())
	pad.add_child(action_button)
	emote_bar = HBoxContainer.new()
	emote_bar.visible = false
	emote_bar.add_theme_constant_override("separation", 6)
	pad.add_child(emote_bar)
	for e in [["wave", "인사"], ["dance", "춤"], ["clap", "박수"], ["cheer", "만세"], ["sit", "앉기"]]:
		var b := button(e[1], Vector2(0, 52), 20)
		var id: String = e[0]
		b.pressed.connect(func():
			emote_bar.visible = false
			emote_chosen.emit(id))
		emote_bar.add_child(b)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 12)
	pad.add_child(buttons)
	var chat := button("채팅", Vector2(84, 76), 22)
	chat.pressed.connect(open_chat)
	buttons.add_child(chat)
	var emote := button("감정", Vector2(84, 76), 22)
	emote.pressed.connect(func(): emote_bar.visible = not emote_bar.visible)
	buttons.add_child(emote)
	var jump := TouchButton.new()
	jump.text = "점프"
	jump.custom_minimum_size = Vector2(112, 112)
	jump.add_theme_font_size_override("font_size", 26)
	jump.add_theme_stylebox_override("normal", style(Color(0.55, 0.8, 1.0, 0.95), 56))
	jump.add_theme_stylebox_override("pressed", style(Color(0.4, 0.65, 0.95, 0.95), 56))
	jump.add_theme_color_override("font_color", Color.WHITE)
	jump.focus_mode = Control.FOCUS_NONE
	jump.touched.connect(func(): jump_pressed.emit())
	buttons.add_child(jump)

	# Chat entry. On touch screens it sits at the top, where the on-screen
	# keyboard cannot cover it, with a send button beside it.
	chat_bar = HBoxContainer.new()
	chat_bar.add_theme_constant_override("separation", 10)
	if touch:
		chat_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
		chat_bar.offset_top = 12
		chat_bar.offset_bottom = 82
		chat_bar.offset_left = -420
		chat_bar.offset_right = 420
	else:
		chat_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		chat_bar.offset_top = -200
		chat_bar.offset_bottom = -142
		chat_bar.offset_left = -280
		chat_bar.offset_right = 280
	chat_bar.visible = false
	root.add_child(chat_bar)
	chat_box = LineEdit.new()
	chat_box.placeholder_text = "메시지를 입력하세요" if touch else "메시지를 입력하세요 (Enter)"
	chat_box.max_length = 60
	chat_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_box.text_submitted.connect(func(_t: String): send_chat())
	chat_bar.add_child(chat_box)
	var send := button("보내기", Vector2(110, 0), 22)
	send.pressed.connect(send_chat)
	send.visible = touch
	chat_bar.add_child(send)
	var cancel := button("닫기", Vector2(90, 0), 22)
	cancel.pressed.connect(close_chat)
	cancel.visible = touch
	chat_bar.add_child(cancel)

	toast_label = Label.new()
	toast_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast_label.offset_left = -300
	toast_label.offset_right = 300
	toast_label.offset_top = 150
	toast_label.custom_minimum_size = Vector2(600, 0)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 28)
	toast_label.add_theme_color_override("font_color", Color.WHITE)
	toast_label.add_theme_color_override("font_outline_color", INK)
	toast_label.add_theme_constant_override("outline_size", 10)
	toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast_label)

	overlay = Label.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	overlay.offset_left = -300
	overlay.offset_right = 300
	overlay.offset_top = 74
	overlay.custom_minimum_size = Vector2(600, 0)
	overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay.add_theme_font_size_override("font_size", 34)
	overlay.add_theme_color_override("font_color", Color(1, 0.92, 0.5))
	overlay.add_theme_color_override("font_outline_color", INK)
	overlay.add_theme_constant_override("outline_size", 12)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(overlay)


func _process(delta: float) -> void:
	if toast_time > 0.0:
		toast_time -= delta
		toast_label.modulate.a = clampf(toast_time, 0.0, 1.0)


func set_quest(text: String) -> void:
	quest_label.text = text
	quest_label.visible = text != ""


func set_profile(nick: String, coins: int) -> void:
	name_label.text = nick
	coins_label.text = "코인 %d" % coins


## The update offer: a card with the new version and two buttons. `accepted`
## runs when the player taps 업데이트.
func show_update(version: String, size_mb: float, accepted: Callable) -> void:
	if update_card != null:
		update_card.queue_free()
	update_card = PanelContainer.new()
	update_card.add_theme_stylebox_override("panel", style(Color(1, 1, 1, 0.97), 22))
	update_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	update_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	update_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(update_card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	update_card.add_child(box)
	update_label = Label.new()
	update_label.text = "새 버전 %s이 나왔어요! (%.0fMB)\n지금 업데이트할까요?" % [version, size_mb]
	update_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	update_label.custom_minimum_size = Vector2(460, 0)
	box.add_child(update_label)
	update_buttons = HBoxContainer.new()
	update_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	update_buttons.add_theme_constant_override("separation", 14)
	box.add_child(update_buttons)
	var later := button("나중에", Vector2(150, 60))
	later.pressed.connect(close_update)
	update_buttons.add_child(later)
	var go := button("업데이트", Vector2(170, 60))
	go.add_theme_color_override("font_color", Color.WHITE)
	go.add_theme_stylebox_override("normal", style(PINK, 18))
	go.add_theme_stylebox_override("hover", style(PINK.lightened(0.1), 18))
	go.add_theme_stylebox_override("pressed", style(PINK.darkened(0.1), 18))
	go.pressed.connect(func():
		update_buttons.visible = false
		update_label.text = "내려받는 중... 0%"
		accepted.call())
	update_buttons.add_child(go)


func update_status(text: String, done := false) -> void:
	if update_label == null:
		return
	update_label.text = text
	if done:
		update_buttons.visible = true
		for b in update_buttons.get_children():
			b.visible = b.get_index() == 0
			(b as Button).text = "닫기"


func close_update() -> void:
	if update_card != null:
		update_card.queue_free()
		update_card = null
		update_label = null


func toast(text: String, time := 2.5) -> void:
	toast_label.text = text
	toast_time = time
	toast_label.modulate.a = 1.0


func set_action(text: String) -> void:
	action_button.visible = text != ""
	action_button.text = text


func open_chat() -> void:
	chat_bar.visible = true
	# The name, coins and menu share the top edge with the chat bar on touch screens.
	info.visible = not touch
	menu_bar.visible = not touch
	chat_box.grab_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show("")


func send_chat() -> void:
	var t := chat_box.text.strip_edges()
	close_chat()
	if t != "":
		chat_sent.emit(t)


func close_chat() -> void:
	chat_box.text = ""
	chat_bar.visible = false
	chat_box.release_focus()
	info.visible = true
	menu_bar.visible = play_controls
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()


func add_chat(who: String, text: String, color := INK) -> void:
	var l := Label.new()
	l.text = "%s: %s" % [who, text]
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(420, 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_log.add_child(l)
	while chat_log.get_child_count() > 6:
		var old := chat_log.get_child(0)
		chat_log.remove_child(old)
		old.queue_free()


func set_play_controls(on: bool) -> void:
	for c in controls:
		c.visible = on and (c != joystick or touch)
	menu_bar.visible = on
	play_controls = on


## Movement from the stick (x right, y forward).
func stick() -> Vector2:
	return Vector2(joystick.vector.x, -joystick.vector.y)
