extends SceneTree
## Draws the app icon from the game's own art:
## godot --headless --path . --script res://ci/make_icon.gd


func _initialize() -> void:
	var bg := background(432)
	bg.save_png("res://art/icon_background.png")
	var fg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	# The hero (with sword) in the middle of the adaptive icon's safe zone.
	stamp(fg, "hero", 12, Vector2i(120, 112))
	stamp(fg, "sword", 12, Vector2i(250, 150))
	stamp(fg, "coin", 6, Vector2i(96, 280))
	fg.save_png("res://art/icon_foreground.png")
	var full := background(432)
	full.blend_rect(fg, Rect2i(0, 0, 432, 432), Vector2i.ZERO)
	full.resize(192, 192, Image.INTERPOLATE_NEAREST)
	full.save_png("res://art/icon.png")
	quit()


func background(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var t := floorf(float(y) / size * 6.0) / 5.0
		var c := Color8(110, 186, 255).lerp(Color8(206, 238, 255), t)
		if y > size * 0.72:
			c = Color8(120, 208, 96) if y < size * 0.76 else Color8(176, 120, 72)
		for x in size:
			img.set_pixel(x, y, c)
	return img


func stamp(img: Image, name: String, scale: int, at: Vector2i) -> void:
	var src := (Art.tex(name) as ImageTexture).get_image()
	src.resize(src.get_width() * scale, src.get_height() * scale, Image.INTERPOLATE_NEAREST)
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), at)
