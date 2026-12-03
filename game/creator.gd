class_name Creator
extends CanvasLayer
## Avatar dressing room: a turning preview on the left, choices on the right.

signal done(nickname: String, look: Dictionary)

const OPTIONS := [
	["피부", "skin", "index", 5],
	["눈", "eyes", "index", 4],
	["머리", "hair", "list", ["short", "spiky", "bob", "twintails", "bun", "long"], ["짧은", "삐죽", "단발", "양갈래", "똥머리", "긴머리"]],
	["머리색", "hair_color", "colors", "hair"],
	["모자", "hat", "list", ["none", "cap", "beanie", "cat", "bunny", "flower"], ["없음", "캡모자", "비니", "고양이귀", "토끼귀", "꽃핀"]],
	["모자색", "hat_color", "colors", "palette"],
	["상의", "top", "list", ["tee", "hoodie", "sweater", "dress"], ["반팔", "후드", "니트", "원피스"]],
	["상의색", "top_color", "colors", "palette"],
	["하의", "bottom", "list", ["pants", "shorts", "skirt"], ["긴바지", "반바지", "치마"]],
	["하의색", "bottom_color", "colors", "palette"],
	["신발색", "shoe_color", "colors", "palette"],
]

var preview_cam: Camera3D
var preview_vp: SubViewport
var look := {}
var preview: Avatar
var stage: Node3D
var name_edit: LineEdit
var value_labels := {}
var first_time := false
var spin := 0.0


func open(nickname: String, current: Dictionary, first: bool) -> void:
	first_time = first
	look = current.duplicate()
	layer = 10
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = Hud.make_theme()
	add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(1.0, 0.93, 0.95)
	root.add_child(bg)
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	root.add_child(split)

	# Preview in its own little world.
	var holder := SubViewportContainer.new()
	holder.stretch = true
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_stretch_ratio = 0.9
	split.add_child(holder)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	holder.add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var light := DirectionalLight3D.new()
	light.rotation = Vector3(-0.6, -0.5, 0)
	light.light_energy = 0.9
	stage.add_child(light)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.92, 0.95)
	env.environment.ambient_light_energy = 0.75
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	stage.add_child(env)
	var disc := MeshInstance3D.new()
	disc.mesh = World.cyl(0.75, 0.8, 0.08, 40)
	disc.material_override = World.mat(Color(1.0, 0.8, 0.86))
	disc.position.y = -0.04
	stage.add_child(disc)
	preview = Avatar.new()
	stage.add_child(preview)
	preview.apply_look(look)
	preview_cam = Camera3D.new()
	preview_cam.position = Vector3(0, 0.75, 2.6)
	preview_cam.fov = 38
	stage.add_child(preview_cam)
	preview_cam.look_at(Vector3(0, 0.6, 0))
	preview_vp = vp

	# Choices.
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	scroll.add_child(list)
	var title := Label.new()
	title.text = "나만의 캐릭터 만들기" if first else "꾸미기"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(title)
	var name_row := HBoxContainer.new()
	list.add_child(name_row)
	var nl := Label.new()
	nl.text = "이름"
	nl.custom_minimum_size = Vector2(90, 0)
	name_row.add_child(nl)
	name_edit = LineEdit.new()
	name_edit.text = nickname
	name_edit.placeholder_text = "닉네임 (2~8자)"
	name_edit.max_length = 8
	name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_edit.custom_minimum_size = Vector2(0, 52)
	name_row.add_child(name_edit)
	var dice := Hud.button("랜덤", Vector2(90, 52))
	dice.pressed.connect(randomize_look)
	name_row.add_child(dice)
	for opt in OPTIONS:
		list.add_child(option_row(opt))
	var ok := Hud.button("완료!", Vector2(0, 64), 26)
	ok.add_theme_stylebox_override("normal", Hud.style(Hud.PINK, 22))
	ok.add_theme_color_override("font_color", Color.WHITE)
	ok.pressed.connect(finish)
	list.add_child(ok)
	var version := Label.new()
	var v := Updater.current_version()
	version.text = "미니월드 " + (v if v != "" else "개발 버전")
	version.add_theme_font_size_override("font_size", 16)
	version.add_theme_color_override("font_color", Color(0.55, 0.5, 0.6))
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(version)


func option_row(opt: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = opt[0]
	l.custom_minimum_size = Vector2(90, 0)
	row.add_child(l)
	var key: String = opt[1]
	match opt[2]:
		"index", "list":
			var prev := Hud.button("<", Vector2(56, 50))
			var next := Hud.button(">", Vector2(56, 50))
			var value := Label.new()
			value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			value_labels[key] = [value, opt]
			prev.pressed.connect(func(): step(key, opt, -1))
			next.pressed.connect(func(): step(key, opt, 1))
			row.add_child(prev)
			row.add_child(value)
			row.add_child(next)
			show_value(key)
		"colors":
			var flow := HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			flow.add_theme_constant_override("h_separation", 4)
			flow.add_theme_constant_override("v_separation", 4)
			var colors: Array = Avatar.HAIR_COLORS if opt[3] == "hair" else Avatar.PALETTE
			for c in colors:
				var b := Button.new()
				b.custom_minimum_size = Vector2(40, 40)
				b.focus_mode = Control.FOCUS_NONE
				var st := Hud.style(c, 20, Color(1, 1, 1))
				st.content_margin_left = 0
				st.content_margin_right = 0
				b.add_theme_stylebox_override("normal", st)
				b.add_theme_stylebox_override("hover", st)
				b.add_theme_stylebox_override("pressed", Hud.style(c.darkened(0.2), 20, Hud.PINK))
				var col: Color = c
				b.pressed.connect(func(): set_value(key, col))
				flow.add_child(b)
			row.add_child(flow)
	return row


func step(key: String, opt: Array, d: int) -> void:
	if opt[2] == "index":
		set_value(key, posmod(int(look[key]) + d, int(opt[3])))
	else:
		var ids: Array = opt[3]
		set_value(key, ids[posmod(ids.find(look[key]) + d, ids.size())])


func set_value(key: String, value: Variant) -> void:
	look[key] = value
	preview.apply_look(look)
	if value_labels.has(key):
		show_value(key)


func show_value(key: String) -> void:
	var entry: Array = value_labels[key]
	var opt: Array = entry[1]
	var label: Label = entry[0]
	if opt[2] == "index":
		label.text = "%d" % (int(look[key]) + 1)
	else:
		label.text = opt[4][max(0, (opt[3] as Array).find(look[key]))]


func randomize_look() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	look = Avatar.random_look(rng)
	preview.apply_look(look)
	for key in value_labels:
		show_value(key)


func finish() -> void:
	var nick := name_edit.text.strip_edges()
	if nick.length() < 2:
		name_edit.placeholder_text = "이름을 2글자 이상 입력해줘!"
		name_edit.grab_focus()
		return
	done.emit(nick, look)
	queue_free()


func _process(delta: float) -> void:
	if preview_vp != null:
		# A tall, narrow preview (portrait phones) frames by width instead of height.
		var sz := Vector2(preview_vp.size)
		preview_cam.keep_aspect = Camera3D.KEEP_WIDTH if sz.x < sz.y * 0.75 else Camera3D.KEEP_HEIGHT
	if preview != null:
		spin += delta * 0.6
		preview.rotation.y = PI + sin(spin) * 0.6
