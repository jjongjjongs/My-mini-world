class_name Scenery
extends RefCounted
## Backgrounds for the four lands, drawn pixel by pixel: a sky, far hills, a
## middle layer (trees, crystals, rocks) and a ground tile. The far and middle
## layers repeat every 360 pixels so they can scroll forever.

const W := 360
const GROUND_Y := 84
const VIEW_H := 112
const FAR_H := 100
const MID_H := 70

static var cache := {}


static func land(i: int) -> Dictionary:
	if cache.has(i):
		return cache[i]
	var d := {}
	match i:
		0: d = meadow()
		1: d = cave()
		2: d = snow()
		_: d = volcano()
	cache[i] = d
	return d


## A height for column x that wraps around every W pixels.
static func wave(x: int, parts: Array) -> float:
	var h := 0.0
	for p in parts:
		h += float(p[1]) * sin(TAU * float(p[0]) * x / W + float(p[2]))
	return h


static func sky(top: Color, bottom: Color, bands := 6) -> Texture2D:
	# Banded, like old games.
	var img := Image.create(1, GROUND_Y, false, Image.FORMAT_RGBA8)
	for y in GROUND_Y:
		var t := floorf(float(y) / GROUND_Y * bands) / (bands - 1)
		img.set_pixel(0, y, top.lerp(bottom, t))
	return ImageTexture.create_from_image(img)


static func blank(h: int) -> Image:
	return Image.create(W, h, false, Image.FORMAT_RGBA8)


static func put(img: Image, x: int, y: int, c: Color) -> void:
	x = posmod(x, img.get_width())
	if y >= 0 and y < img.get_height():
		img.set_pixel(x, y, c)


static func rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			put(img, xx, yy, c)


## Filled hills: column x is coloured from height(x) down; the top rows are lighter.
static func hills(img: Image, base: float, parts: Array, body: Color, top: Color, top_rows := 2) -> void:
	for x in W:
		var y0 := int(round(base - wave(x, parts)))
		for y in range(maxi(y0, 0), img.get_height()):
			put(img, x, y, top if y - y0 < top_rows else body)


static func blob(img: Image, cx: int, cy: int, r: int, fill: Color, light: Color, outline: Color) -> void:
	for y in range(-r - 1, r + 2):
		for x in range(-r - 1, r + 2):
			var d := Vector2(x, y).length()
			if d <= r - 0.5:
				put(img, cx + x, cy + y, light if (x + y < -r * 0.6) else fill)
			elif d <= r + 0.6:
				put(img, cx + x, cy + y, outline)


static func ground_tile(top: Color, top_dark: Color, body: Color, dots: Color, rows := 4, seed_ := 1) -> Texture2D:
	var img := Image.create(32, VIEW_H - GROUND_Y, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	img.fill(body)
	for x in 32:
		var r := rows + (1 if (x * 7 + seed_) % 5 == 0 else 0)
		for y in r:
			img.set_pixel(x, y, top if y < r - 1 else top_dark)
	for k in 10:
		var x := rng.randi_range(0, 30)
		var y := rng.randi_range(rows + 3, img.get_height() - 2)
		img.set_pixel(x, y, dots)
		img.set_pixel(x + 1, y, dots)
	return ImageTexture.create_from_image(img)


static func tex(img: Image) -> Texture2D:
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- lands ---

static func meadow() -> Dictionary:
	var far := blank(FAR_H)
	# Clouds.
	for c in [[30, 14], [130, 22], [220, 10], [300, 26]]:
		for k in 4:
			blob(far, c[0] + k * 6, c[1] + (2 if k % 3 == 0 else 0), 5 - (k % 2), Color8(255, 255, 255), Color8(255, 255, 255), Color8(235, 244, 255))
	hills(far, 70, [[2, 10, 0.3], [5, 5, 1.2], [9, 2, 0.4]], Color8(130, 182, 214), Color8(170, 210, 232))
	hills(far, 86, [[3, 6, 2.0], [7, 3, 0.1]], Color8(112, 170, 120), Color8(140, 196, 140))
	var mid := blank(MID_H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 9:
		var x := k * 40 + rng.randi_range(0, 16)
		var h := rng.randi_range(18, 30)
		rect(mid, x - 1, MID_H - h, 3, h, Color8(120, 76, 44))
		blob(mid, x, MID_H - h, rng.randi_range(8, 11), Color8(70, 160, 80), Color8(110, 200, 90), Color8(34, 26, 48))
		blob(mid, x + 20, MID_H - 4, 4, Color8(70, 160, 80), Color8(110, 200, 90), Color8(34, 26, 48))
	return {"name": "meadow", "sky": sky(Color8(110, 186, 255), Color8(206, 238, 255)), "far": tex(far), "mid": tex(mid),
		"ground": ground_tile(Color8(120, 208, 96), Color8(70, 150, 70), Color8(176, 120, 72), Color8(140, 92, 56), 4, 3)}


static func cave() -> Dictionary:
	var far := blank(FAR_H)
	# Stalactites hanging from the top, stalagmites at the bottom.
	for x in W:
		var h := int(10 + wave(x, [[6, 5, 0.0], [17, 4, 1.0], [31, 3, 2.0]]))
		for y in maxi(h, 0):
			put(far, x, y, Color8(58, 46, 84))
	hills(far, 82, [[4, 8, 0.5], [13, 5, 1.7]], Color8(66, 54, 96), Color8(84, 70, 120))
	var mid := blank(MID_H)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 8:
		var x := k * 45 + rng.randi_range(0, 20)
		var col := Color8(120, 230, 240) if k % 2 == 0 else Color8(190, 130, 240)
		for c in 3:
			var h := rng.randi_range(8, 18)
			var cx := x + c * 5
			for y in h:
				var w := maxi(1, (y * 3) / h + 1)
				rect(mid, cx - w / 2, MID_H - h + y, w, 1, col if y > 1 else Color.WHITE)
			put(mid, cx - 1, MID_H - h + 1, Color8(34, 26, 48))
	return {"name": "cave", "sky": sky(Color8(28, 22, 44), Color8(58, 46, 84)), "far": tex(far), "mid": tex(mid),
		"ground": ground_tile(Color8(130, 122, 150), Color8(90, 84, 110), Color8(70, 64, 88), Color8(50, 44, 66), 3, 7)}


static func snow() -> Dictionary:
	var far := blank(FAR_H)
	for x in W:
		var y0 := int(round(64 - wave(x, [[3, 16, 0.7], [7, 6, 0.2]])))
		for y in range(maxi(y0, 0), FAR_H):
			put(far, x, y, Color.WHITE if y - y0 < 6 else Color8(150, 176, 220))
	hills(far, 88, [[5, 4, 1.0], [11, 2, 0.4]], Color8(214, 230, 250), Color8(240, 248, 255))
	# Snowflakes.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 40:
		put(far, rng.randi_range(0, W - 1), rng.randi_range(0, 50), Color.WHITE)
	var mid := blank(MID_H)
	for k in 10:
		var x := k * 36 + rng.randi_range(0, 14)
		var h := rng.randi_range(22, 34)
		rect(mid, x - 1, MID_H - 5, 3, 5, Color8(120, 76, 44))
		for y in h:
			var w := 1 + (y * 14) / h - (2 if y % 7 == 6 else 0)
			var row := MID_H - 5 - h + y
			rect(mid, x - w / 2, row, w, 1, Color.WHITE if y % 7 < 2 else Color8(60, 130, 100))
	return {"name": "snow", "sky": sky(Color8(150, 190, 236), Color8(226, 240, 255)), "far": tex(far), "mid": tex(mid),
		"ground": ground_tile(Color.WHITE, Color8(200, 220, 245), Color8(170, 196, 232), Color8(140, 170, 214), 5, 4)}


static func volcano() -> Dictionary:
	var far := blank(FAR_H)
	# A volcano with a glowing crater, smoke above it, and embers in the air.
	for x in W:
		var d := absi(posmod(x - 90 + W / 2, W) - W / 2)
		var y0 := 40 + maxi(d - 7, 0) * 2 / 3
		for y in range(y0, FAR_H):
			var c := Color8(74, 36, 48)
			if d <= 7 and y - y0 < 2:
				c = Color8(255, 200, 90) if y == y0 else Color8(255, 120, 50)
			elif d > 7 and d < 22 and (x * 3 + y) % 17 == 0 and y - y0 < 14:
				c = Color8(160, 60, 50)
			put(far, x, y, c)
	for k in 4:
		blob(far, 90 + (k % 2) * 4 - 2, 32 - k * 7, 4 + k, Color8(110, 70, 80), Color8(130, 86, 96), Color8(90, 54, 66))
	hills(far, 84, [[4, 6, 0.9], [9, 3, 0.2]], Color8(54, 30, 40), Color8(84, 44, 52))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for k in 30:
		put(far, rng.randi_range(0, W - 1), rng.randi_range(0, 60), Color8(255, 170, 80))
	var mid := blank(MID_H)
	for k in 9:
		var x := k * 40 + rng.randi_range(0, 18)
		var h := rng.randi_range(12, 26)
		for y in h:
			var w := 2 + (y * 10) / h
			rect(mid, x - w / 2, MID_H - h + y, w, 1, Color8(44, 34, 46))
		rect(mid, x - 1, MID_H - h / 2, 1, h / 2, Color8(255, 120, 50))
	return {"name": "volcano", "sky": sky(Color8(60, 20, 36), Color8(214, 92, 60)), "far": tex(far), "mid": tex(mid),
		"ground": ground_tile(Color8(70, 56, 64), Color8(255, 120, 50), Color8(48, 38, 48), Color8(255, 150, 60), 3, 5)}
