class_name Ui
extends RefCounted
## The menus' look: rounded cards on deep navy, raised buttons with a darker
## lip, rounded Korean type (Jua) and heavy numbers (Black Han Sans).

const NAVY := Color8(24, 22, 48)
const NAVY_DEEP := Color8(16, 14, 34)
const CARD := Color8(44, 42, 88)
const CARD_EDGE := Color8(72, 70, 132)
const INK := Color8(20, 16, 36)
const SOFT := Color8(190, 188, 225)
const GOLD := Color8(255, 210, 74)
const GREEN := Color8(74, 196, 92)
const RED := Color8(232, 72, 88)
const BLUE := Color8(70, 130, 240)
const PURPLE := Color8(140, 90, 230)
const GREY := Color8(92, 90, 120)
const PINK := Color8(255, 120, 170)
const CYAN := Color8(110, 220, 240)

static var font_ui: Font = load("res://art/fonts/Jua-Regular.ttf")
static var font_num: Font = load("res://art/fonts/BlackHanSans-Regular.ttf")
static var icons := {}


## A rounded box. `lip` darkens the bottom edge so it looks raised.
static func flat(fill: Color, radius := 18, lip := 0, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 8
	sb.anti_aliasing = true
	if border > 0:
		sb.set_border_width_all(border)
		sb.border_color = edge
	if lip > 0:
		sb.border_width_bottom = lip
		if border <= 0:
			sb.border_color = fill.darkened(0.35)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8 + lip
	return sb


static func card(fill := CARD, radius := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := flat(fill, radius, 0, 2, fill.lightened(0.18))
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 3)
	p.add_theme_stylebox_override("panel", sb)
	return p


## A see-through rounded plate for things laid over the fight.
static func plate(alpha := 0.62, radius := 22) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := flat(Color(NAVY_DEEP, alpha), radius, 0, 2, Color(1, 1, 1, 0.12))
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func button(text_: String, fill := BLUE, size := Vector2(0, 0), font_size := 26) -> Button:
	var b := Button.new()
	b.text = text_
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_ui)
	b.add_theme_font_size_override("font_size", font_size)
	style_button(b, fill)
	return b


static func style_button(b: Button, fill: Color, radius := 16) -> void:
	var normal := flat(fill, radius, 6)
	normal.border_color = fill.darkened(0.4)
	var hover := normal.duplicate()
	hover.bg_color = fill.lightened(0.06)
	var pressed := flat(fill.darkened(0.08), radius, 2)
	pressed.border_color = fill.darkened(0.45)
	pressed.content_margin_top = 12
	var off := flat(GREY, radius, 6)
	off.border_color = GREY.darkened(0.4)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", off)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.82, 0.82, 0.9))
	b.add_theme_color_override("font_outline_color", fill.darkened(0.55) if fill != GREY else INK)
	b.add_theme_constant_override("outline_size", 6)


## Text with a dark outline; `num` uses the heavy number face.
static func text(t: String, size := 24, color := Color.WHITE, outline := true, num := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font_num if num else font_ui)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 7 if size >= 28 else 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## An icon from art/icons (pixel art from the Ninja Adventure pack).
static func pic(name: String) -> Texture2D:
	if not icons.has(name):
		icons[name] = load("res://art/icons/%s.png" % name)
	return icons[name]


## A picture shown `size` screen pixels wide, keeping its pixels sharp.
static func picture(t: Texture2D, size := 64) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(size, size)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A drawn sprite from Art (coin, gem …) shown `size` pixels wide.
static func icon(name: String, size := 32) -> TextureRect:
	return picture(Art.tex(name), size)


## A rounded tile holding a picture, as in the upgrade cards.
static func tile(t: Texture2D, size := 76, fill := NAVY_DEEP) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := flat(fill, 16, 0, 2, CARD_EDGE)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_content_margin(side, 6)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(size, size)
	p.add_child(picture(t, size - 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A pill with an icon and a number, for the purse at the top.
static func capsule(icon_: Control, value: Label, width := 170) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := flat(Color(NAVY_DEEP, 0.72), 22, 0, 2, Color(1, 1, 1, 0.14))
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	sb.content_margin_left = 6
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(width, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	row.add_child(icon_)
	value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	return p


## A small rounded badge (BOSS, Lv.12 …).
static func badge(t: String, fill: Color, size := 20) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := flat(fill, 12)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := text(t, size)
	l.add_theme_color_override("font_outline_color", fill.darkened(0.55))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p
