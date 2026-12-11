class_name Sprites
extends RefCounted
## The drawn characters in art/sprites/<id>/: one horizontal strip per
## motion (idle.png, run.png, attack.png …) with square frames, plus a 64×64
## portrait.png for allies and bosses. Allies face right, monsters face left.

const DIR := "res://art/sprites/"
## Motions every creature may have, with frames per second and whether they loop.
const MOTIONS := {
	"idle": [6.0, true], "run": [10.0, true], "walk": [8.0, true], "fly": [8.0, true],
	"attack": [12.0, false], "skill": [10.0, false], "special": [10.0, false],
	"hurt": [8.0, false], "death": [8.0, false], "defeat": [8.0, false],
}

static var frames_cache := {}
static var feet_cache := {}


static func has(id: String) -> bool:
	return ResourceLoader.exists(DIR + id + "/idle.png")


## All of a creature's motions, cut from their strips.
static func frames(id: String) -> SpriteFrames:
	if frames_cache.has(id):
		return frames_cache[id]
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for m in MOTIONS:
		var path: String = DIR + id + "/" + m + ".png"
		if not ResourceLoader.exists(path):
			continue
		var strip: Texture2D = load(path)
		var size := strip.get_height()
		sf.add_animation(m)
		sf.set_animation_speed(m, MOTIONS[m][0])
		sf.set_animation_loop(m, MOTIONS[m][1])
		for k in strip.get_width() / size:
			var a := AtlasTexture.new()
			a.atlas = strip
			a.region = Rect2(k * size, 0, size, size)
			sf.add_frame(m, a)
	frames_cache[id] = sf
	return sf


## Size of one frame and the drawn part of the first idle frame, so the
## creature can stand with its feet on the ground.
static func bounds(id: String) -> Array:
	if feet_cache.has(id):
		return feet_cache[id]
	var strip: Texture2D = load(DIR + id + "/idle.png")
	var size := strip.get_height()
	var img := strip.get_image()
	if img.is_compressed():
		img.decompress()
	var used := img.get_region(Rect2i(0, 0, size, size)).get_used_rect()
	feet_cache[id] = [size, used]
	return feet_cache[id]


## An animated creature at half size (one art pixel is one screen pixel of
## the doubled fight), standing with its feet on its parent's position.
static func make(id: String, flip := false) -> AnimatedSprite2D:
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames(id)
	s.centered = false
	var b := bounds(id)
	var size: int = b[0]
	var used: Rect2i = b[1]
	s.scale = Vector2(0.5, 0.5)
	s.offset = Vector2(-used.get_center().x, -used.end.y)
	s.flip_h = flip
	if flip:
		s.offset.x = -(size - used.get_center().x)
	s.play("idle")
	return s


## Height of the drawn creature in fight pixels.
static func height(id: String) -> float:
	var used: Rect2i = bounds(id)[1]
	return used.size.y * 0.5


static func portrait(id: String) -> Texture2D:
	return load(DIR + id + "/portrait.png")
