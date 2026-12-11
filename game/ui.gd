class_name Ui
extends RefCounted
## Pixel-style boxes, buttons and text for the menus.

const PX := 3  # one art pixel on screen
const INK := Color8(34, 26, 48)
const PAPER := Color8(250, 240, 220)
const PANEL := Color8(64, 52, 92)
const PANEL_DARK := Color8(44, 36, 66)
const GOLD := Color8(255, 214, 80)
const GREEN := Color8(96, 190, 90)
const RED := Color8(220, 80, 90)
const BLUE := Color8(90, 140, 230)
const GREY := Color8(120, 116, 140)

static var boxes := {}
static var bold: Font


## A box with a dark outline, cut corners, a light top-left edge and a dark
## bottom-right edge, scaled up so its pixels match the art.
static func box(fill: Color, pressed := false) -> StyleBoxTexture:
	var key := fill.to_html() + str(pressed)
	if boxes.has(key):
		return boxes[key]
	var n := 8
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var light := fill.lightened(0.3)
	var dark := fill.darkened(0.3)
	if pressed:
		var t := light
		light = dark
		dark = t
	for y in n:
		for x in n:
			var edge := x == 0 or y == 0 or x == n - 1 or y == n - 1
			var corner := (x == 0 or x == n - 1) and (y == 0 or y == n - 1)
			var c := fill
			if corner:
				c = Color(0, 0, 0, 0)
			elif edge:
				c = INK
			elif x == 1 or y == 1:
				c = light
			elif x == n - 2 or y == n - 2:
				c = dark
			img.set_pixel(x, y, c)
	img.resize(n * PX, n * PX, Image.INTERPOLATE_NEAREST)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		sb.set_texture_margin(side, 2 * PX)
		sb.set_content_margin(side, 3 * PX)
	if pressed:
		sb.set_content_margin(SIDE_TOP, 4 * PX)
		sb.set_content_margin(SIDE_BOTTOM, 2 * PX)
	boxes[key] = sb
	return sb


static func panel(fill := PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill))
	return p


static func button(text: String, fill := BLUE, size := Vector2(0, 0), font_size := 24) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	style_button(b, fill)
	return b


static func style_button(b: Button, fill: Color) -> void:
	b.add_theme_stylebox_override("normal", box(fill))
	b.add_theme_stylebox_override("hover", box(fill.lightened(0.08)))
	b.add_theme_stylebox_override("pressed", box(fill.darkened(0.1), true))
	b.add_theme_stylebox_override("disabled", box(GREY))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(0.85, 0.85, 0.9))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 6)


static func text(t: String, size := 24, color := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", INK)
		l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## A sprite shown at `scale` screen pixels per art pixel.
static func icon(name: String, scale := 3, tint := Color.WHITE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.tex(name, tint)
	r.custom_minimum_size = r.texture.get_size() * scale
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A picture (a portrait) shown `size` screen pixels wide.
static func picture(t: Texture2D, size := 64) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(size, size)
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
