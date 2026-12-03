extends SceneTree
## Renders the app icons: a floating island with a house, a tree, two
## residents and a coin. Writes res://art/icon.png (full picture, also the
## web favicon), and Android's adaptive layers icon_foreground.png
## (transparent, kept inside the middle two thirds that launchers never crop)
## and icon_background.png (sky).
## godot --path . --resolution 512x512 --script res://ci/make_icon.gd

var stage: Node3D
var cam: Camera3D


func _initialize() -> void:
	call_deferred("run")


func m(c: Color) -> StandardMaterial3D:
	return Avatar.mat(c)


func put(mesh: Mesh, c: Color, pos: Vector3, rot := Basis.IDENTITY, scale := Vector3.ONE, parent: Node3D = null) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m(c)
	mi.transform = Transform3D(rot * Basis.from_scale(scale), pos)
	(parent if parent != null else stage).add_child(mi)


func ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func run() -> void:
	stage = Node3D.new()
	root.add_child(stage)
	root.transparent_bg = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.87, 0.95)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	stage.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-45), deg_to_rad(-30), 0)
	sun.light_energy = 0.85
	stage.add_child(sun)

	# The island: grass on top, earth tapering underneath.
	put(World.cyl(1.0, 0.97, 0.22, 48), Color(0.55, 0.84, 0.5), Vector3(0, -0.11, 0))
	put(World.cyl(0.97, 0.15, 0.75, 48), Color(0.72, 0.52, 0.38), Vector3(0, -0.595, 0))
	# House with a pink gable roof, turned so its gable end shows.
	var house := Node3D.new()
	house.position = Vector3(-0.4, 0, -0.22)
	house.rotation.y = 0.6
	stage.add_child(house)
	put(World.box(Vector3(0.62, 0.48, 0.5)), Color(1.0, 0.97, 0.92), Vector3(0, 0.24, 0), Basis.IDENTITY, Vector3.ONE, house)
	var prism := CylinderMesh.new()
	prism.top_radius = 0.42
	prism.bottom_radius = 0.42
	prism.height = 0.74
	prism.radial_segments = 3
	prism.rings = 1
	put(prism, Color(1.0, 0.5, 0.58), Vector3(0, 0.61, 0), Basis(Vector3(0, 0, 1), PI / 2) * Basis(Vector3.UP, PI / 2),
		Vector3(1.25, 1.0, 0.6), house)
	put(World.box(Vector3(0.15, 0.26, 0.02)), Color(0.55, 0.38, 0.3), Vector3(0.08, 0.13, 0.255), Basis.IDENTITY, Vector3.ONE, house)
	put(World.box(Vector3(0.14, 0.12, 0.02)), Color(0.6, 0.85, 1.0), Vector3(-0.16, 0.3, 0.255), Basis.IDENTITY, Vector3.ONE, house)
	put(World.box(Vector3(0.02, 0.12, 0.14)), Color(0.6, 0.85, 1.0), Vector3(-0.315, 0.28, 0.0), Basis.IDENTITY, Vector3.ONE, house)
	# A round tree.
	put(World.cyl(0.05, 0.07, 0.4, 12), Color(0.6, 0.42, 0.3), Vector3(0.55, 0.2, -0.35))
	for b in [Vector3(0.55, 0.55, -0.35), Vector3(0.42, 0.47, -0.3), Vector3(0.68, 0.46, -0.32), Vector3(0.55, 0.72, -0.38)]:
		put(ball(0.2), Color(0.45, 0.78, 0.45), b)
	# Flowers.
	var petals := [Color(1.0, 0.6, 0.7), Color(1.0, 0.85, 0.35), Color(0.75, 0.6, 1.0)]
	for k in 7:
		var a := 2.2 + k * 0.42
		put(ball(0.035), petals[k % 3], Vector3(cos(a) * 0.82, 0.03, sin(a) * 0.55 + 0.1))
	# A gold coin.
	put(World.cyl(0.13, 0.13, 0.035, 32), Color(1.0, 0.78, 0.2), Vector3(0.2, 1.05, 0.25), Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.FORWARD, 0.35))
	# Two residents, one waving.
	var looks := [
		{"skin": 1, "hair": "bob", "hair_color": Avatar.HAIR_COLORS[2], "hat": "cat", "top": "hoodie", "top_color": Avatar.PALETTE[3],
			"bottom": "skirt", "bottom_color": Avatar.PALETTE[7]},
		{"skin": 2, "hair": "short", "hair_color": Avatar.HAIR_COLORS[0], "top": "tee", "top_color": Avatar.PALETTE[6],
			"bottom": "pants", "bottom_color": Avatar.PALETTE[7], "eyes": 1},
	]
	var avatars := []
	for k in 2:
		var a := Avatar.new()
		stage.add_child(a)
		a.apply_look(looks[k])
		a.scale = Vector3.ONE * 0.62
		a.position = Vector3(-0.02 + k * 0.4, 0.0, 0.42 - k * 0.08)
		a.rotation.y = PI + (0.25 - k * 0.5)
		avatars.append(a)

	cam = Camera3D.new()
	stage.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.position = Vector3(0.0, 1.6, 3.2)
	cam.look_at(Vector3(0.0, 0.05, 0.0))
	for k in 20:
		await process_frame
	for a in avatars:
		a.set_process(false)
		a.blink = 3.0
		a.pose(0.0)

	# Foreground layer: transparent, the island within the middle two thirds.
	cam.size = 3.3
	var fg := await grab()
	fg.resize(432, 432, Image.INTERPOLATE_LANCZOS)
	fg.save_png("res://art/icon_foreground.png")
	# Background layer: sky.
	var bg := sky(432)
	bg.save_png("res://art/icon_background.png")
	# Full icon: island larger over the sky.
	cam.size = 2.45
	var full := await grab()
	full.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var icon := sky(512)
	icon.blend_rect(full, Rect2i(0, 0, 512, 512), Vector2i.ZERO)
	icon.save_png("res://art/icon.png")
	quit()


func grab() -> Image:
	for k in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


## Light blue sky, paler at the bottom, with two soft clouds.
func sky(size: int) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		var c := Color(0.5, 0.78, 0.98).lerp(Color(0.84, 0.94, 1.0), float(y) / size)
		for x in size:
			img.set_pixel(x, y, c)
	for cloud: Vector3 in [Vector3(0.22, 0.2, 1.0), Vector3(0.8, 0.3, 0.8)]:
		for b: Vector2 in [Vector2(-0.06, 0.01), Vector2(0.0, -0.02), Vector2(0.06, 0.01)]:
			var cx: float = (cloud.x + b.x * cloud.z) * size
			var cy: float = (cloud.y + b.y * cloud.z) * size
			var r: float = 0.05 * cloud.z * size
			for y in range(int(cy - r), int(cy + r) + 1):
				for x in range(int(cx - r), int(cx + r) + 1):
					if x >= 0 and y >= 0 and x < size and y < size and Vector2(x - cx, y - cy).length() < r:
						img.set_pixel(x, y, Color(1, 1, 1, 1).lerp(img.get_pixel(x, y), 0.08))
	return img
