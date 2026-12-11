extends SceneTree
## Draws the app icon from the game's own art: the knight's portrait over
## the green field.
## godot --headless --path . --script res://ci/make_icon.gd


func _initialize() -> void:
	var bg := background(432)
	bg.save_png("res://art/icon_background.png")
	var fg := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	# The portrait, five times over, its cut-off shoulders on the bottom edge.
	var face := (load("res://art/sprites/dot/portrait.png") as Texture2D).get_image()
	face.convert(Image.FORMAT_RGBA8)
	face.resize(face.get_width() * 5, face.get_height() * 5, Image.INTERPOLATE_NEAREST)
	fg.blend_rect(face, Rect2i(Vector2i.ZERO, face.get_size()), Vector2i(56, 432 - face.get_height()))
	fg.save_png("res://art/icon_foreground.png")
	var full := background(432)
	full.blend_rect(fg, Rect2i(0, 0, 432, 432), Vector2i.ZERO)
	full.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	full.save_png("res://art/icon.png")
	quit()


## A square from the middle of the first land's backdrop.
func background(size: int) -> Image:
	var src := (load("res://art/backgrounds/slime_king.png") as Texture2D).get_image()
	src.convert(Image.FORMAT_RGBA8)
	var side := mini(src.get_width(), src.get_height())
	var img := src.get_region(Rect2i((src.get_width() - side) / 2, src.get_height() - side, side, side))
	img.resize(size, size, Image.INTERPOLATE_LANCZOS)
	return img
