class_name World
extends Node3D
## Builds the places of Mini World out of soft pastel shapes: the plaza island
## (fountain, houses, trees, benches, dance floor, minigame portals), each with
## simple collision. Everything is generated, nothing is imported.

const FONT := preload("res://art/fonts/MiniWorldKR.otf")
const ISLAND_R := 33.0

static var mats := {}
static var textures := {}

var spawn := Vector3(0, 0, 7)
var spawn_yaw := 0.0
## Interactive spots: {kind, pos, radius, label, data}
var spots: Array = []
## Seats: {pos, yaw, height}
var seats: Array = []
var wander: Array[Vector3] = []
var dance_floor := Vector3.ZERO
var bounds := ISLAND_R - 1.0
var water: MeshInstance3D


# ------------------------------------------------------------- helpers ---

static func mat(color: Color, roughness := 0.85, key := "") -> StandardMaterial3D:
	key = key + color.to_html() + str(roughness)
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	mats[key] = m
	return m


static func noise_texture(name: String, base: Color, vary: float, freq: float, size := 256) -> Texture2D:
	if textures.has(name):
		return textures[name]
	var n := FastNoiseLite.new()
	n.seed = name.hash()
	n.frequency = freq
	n.fractal_octaves = 3
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var a := TAU * x / size
			var b := TAU * y / size
			var v := n.get_noise_3d(cos(a) * 40.0, sin(a) * 40.0 + cos(b) * 40.0, sin(b) * 40.0)
			img.set_pixel(x, y, base.lightened(v * vary) if v > 0 else base.darkened(-v * vary))
	img.generate_mipmaps()
	textures[name] = ImageTexture.create_from_image(img)
	return textures[name]


static func tiles_texture(name: String, a: Color, b: Color, grout: Color) -> Texture2D:
	if textures.has(name):
		return textures[name]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = name.hash()
	var cell := 64
	var shades := []
	for k in 16:
		shades.append(a.lerp(b, rng.randf()))
	for y in size:
		for x in size:
			var cx := x / cell
			var cy := y / cell
			var ox := (x + (cell / 2 if cy % 2 == 1 else 0)) % size
			cx = ox / cell
			var lx := ox % cell
			var ly := y % cell
			var c: Color = shades[(cx * 5 + cy * 3) % 16]
			if lx < 3 or ly < 3:
				c = grout
			elif lx > cell - 6 or ly > cell - 6:
				c = c.darkened(0.06)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	textures[name] = ImageTexture.create_from_image(img)
	return textures[name]


static func textured(tex: Texture2D, scale: float, key: String, roughness := 0.9) -> StandardMaterial3D:
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = roughness
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	mats[key] = m
	return m


## Combines the level's still meshes into one mesh per material in each
## `cell`-metre square of ground, so the plaza draws in a few dozen calls
## instead of hundreds. Squares keep camera culling working.
func merge_static(cell := 16.0) -> void:
	var groups := {}
	for c in get_children():
		if not c is MeshInstance3D or c == water or c.get_child_count() > 0:
			continue
		var mi := c as MeshInstance3D
		if mi.material_override == null or mi.mesh == null or mi.mesh.get_surface_count() != 1:
			continue
		var key := "%d_%d_%d_%d" % [floori(mi.position.x / cell), floori(mi.position.z / cell),
			mi.material_override.get_instance_id(), mi.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	for key in groups:
		var list: Array = groups[key]
		if list.size() < 2:
			continue
		var st := SurfaceTool.new()
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		var out := MeshInstance3D.new()
		out.mesh = st.commit()
		out.material_override = (list[0] as MeshInstance3D).material_override
		out.cast_shadow = (list[0] as MeshInstance3D).cast_shadow
		add_child(out)
		for mi: MeshInstance3D in list:
			remove_child(mi)
			mi.free()


func mesh_at(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot := Basis.IDENTITY,
		size := Vector3.ONE, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = Transform3D(rot * Basis.from_scale(size), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func cyl(r_top: float, r_bottom: float, h: float, seg := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func ball(r: float, seg := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = seg / 2
	return s


func solid_box(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	body.add_child(shape)
	body.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	add_child(body)


func solid_cyl(pos: Vector3, radius: float, height: float) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	shape.shape = c
	body.add_child(shape)
	body.position = pos + Vector3(0, height * 0.5, 0)
	add_child(body)


func label(text: String, pos: Vector3, size := 64, color := Color.WHITE, outline := Color(0.25, 0.2, 0.3)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = FONT
	l.font_size = size
	l.outline_size = 14
	l.modulate = color
	l.outline_modulate = outline
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position = pos
	add_child(l)
	return l


func ground(radius: float, top: Material, side: Material) -> void:
	mesh_at(self, cyl(radius, radius + 0.6, 2.0, 64), side, Vector3(0, -1.0, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, cyl(radius, radius, 0.02, 64), top, Vector3(0, 0.0, 0), Basis.IDENTITY, Vector3.ONE, false)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 2, 400)
	shape.shape = b
	shape.position = Vector3(0, -1, 0)
	body.add_child(shape)
	add_child(body)


func add_water(color := Color(0.35, 0.72, 0.85)) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.2, 0.55, 0.75);
uniform vec3 shallow : source_color = vec3(0.45, 0.85, 0.9);
varying float wave;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wave = sin(w.x * 0.35 + TIME * 1.2) * 0.5 + sin(w.z * 0.45 + TIME * 0.9) * 0.5;
	VERTEX.y += wave * 0.08;
}
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, 0.35 + wave * 0.15) + f * 0.25;
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("deep", color.darkened(0.25))
	m.set_shader_parameter("shallow", color.lightened(0.25))
	var p := PlaneMesh.new()
	p.size = Vector2(300, 300)
	p.subdivide_width = 60
	p.subdivide_depth = 60
	water = mesh_at(self, p, m, Vector3(0, -0.45, 0), Basis.IDENTITY, Vector3.ONE, false)


func add_clouds(rng: RandomNumberGenerator, count: int, radius: float, height: float) -> void:
	var white := mat(Color(1, 1, 1), 1.0, "cloud")
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in count:
		var a := rng.randf() * TAU
		var c := Vector3(cos(a) * radius * rng.randf_range(0.6, 1.0), height + rng.randf_range(-4, 6), sin(a) * radius * rng.randf_range(0.6, 1.0))
		for p in 4:
			mesh_at(self, ball(1.0, 12), white, c + Vector3(p * 2.2 - 3.3, rng.randf_range(-0.5, 0.8), rng.randf_range(-1, 1)),
				Basis.IDENTITY, Vector3.ONE * rng.randf_range(2.0, 3.4), false)


# --------------------------------------------------------------- props ---

func tree(pos: Vector3, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.8, 1.25)
	var trunk := mat(Color(0.62, 0.45, 0.32))
	var greens := [Color(0.45, 0.78, 0.42), Color(0.55, 0.85, 0.45), Color(0.38, 0.7, 0.45), Color(0.98, 0.7, 0.78)]
	var leaf := mat(greens[rng.randi() % (greens.size() if rng.randf() < 0.25 else 3)], 0.95)
	mesh_at(self, cyl(0.16, 0.24, 1.8), trunk, pos + Vector3(0, 0.9, 0) * s, Basis.IDENTITY, Vector3.ONE * s)
	mesh_at(self, ball(1.25), leaf, pos + Vector3(0, 2.4, 0) * s, Basis.IDENTITY, Vector3.ONE * s)
	mesh_at(self, ball(0.9), leaf, pos + Vector3(0.7, 2.0, 0.3) * s, Basis.IDENTITY, Vector3.ONE * s)
	mesh_at(self, ball(0.85), leaf, pos + Vector3(-0.6, 2.1, -0.4) * s, Basis.IDENTITY, Vector3.ONE * s)
	mesh_at(self, ball(0.7), leaf, pos + Vector3(0.1, 3.1, 0.1) * s, Basis.IDENTITY, Vector3.ONE * s)
	solid_cyl(pos, 0.3 * s, 2.0)


func bench(pos: Vector3, yaw: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var wood := mat(Color(0.85, 0.6, 0.42))
	var leg := mat(Color(0.35, 0.35, 0.42), 0.5)
	for k in 3:
		mesh_at(self, box(Vector3(1.6, 0.06, 0.14)), wood, pos + rot * Vector3(0, 0.42, -0.16 + k * 0.16), rot)
	for k in 2:
		mesh_at(self, box(Vector3(1.6, 0.12, 0.05)), wood, pos + rot * Vector3(0, 0.62 + k * 0.17, 0.28), rot * Basis(Vector3.RIGHT, -0.15))
	for sx in [-0.7, 0.7]:
		mesh_at(self, box(Vector3(0.07, 0.42, 0.5)), leg, pos + rot * Vector3(sx, 0.21, 0.02), rot)
	solid_box(pos + rot * Vector3(0, 0.25, 0.0), Vector3(1.7, 0.5, 0.6), yaw)
	for sx in [-0.4, 0.4]:
		# Seats face away from the backrest (-Z in bench space).
		# Sit near the front edge so the lower legs hang clear of the seat.
		seats.append({"pos": pos + rot * Vector3(sx, 0, -0.2), "yaw": yaw, "height": 0.45})


func lamp(pos: Vector3) -> void:
	mesh_at(self, cyl(0.06, 0.09, 2.6), mat(Color(0.3, 0.32, 0.4), 0.4), pos + Vector3(0, 1.3, 0))
	var glow := mat(Color(1.0, 0.93, 0.7), 0.5, "glow")
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.85, 0.55)
	glow.emission_energy_multiplier = 1.2
	mesh_at(self, ball(0.24), glow, pos + Vector3(0, 2.75, 0))
	mesh_at(self, cyl(0.05, 0.28, 0.12), mat(Color(0.3, 0.32, 0.4), 0.4), pos + Vector3(0, 3.0, 0))
	solid_cyl(pos, 0.12, 2.6)


func house(pos: Vector3, yaw: float, wall: Color, roof: Color, title: String, mine := false) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var w := 5.0
	var d := 4.4
	var h := 3.0
	mesh_at(self, box(Vector3(w, h, d)), mat(wall), pos + Vector3(0, h * 0.5, 0), rot)
	mesh_at(self, box(Vector3(w + 0.3, 0.25, d + 0.3)), mat(wall.darkened(0.15)), pos + Vector3(0, 0.12, 0), rot)
	var prism := PrismMesh.new()
	prism.size = Vector3(w + 0.9, 1.9, d + 0.8)
	mesh_at(self, prism, mat(roof, 0.7), pos + Vector3(0, h + 0.95, 0), rot)
	mesh_at(self, box(Vector3(0.5, 1.1, 0.5)), mat(Color(0.9, 0.85, 0.8)), pos + rot * Vector3(1.4, h + 1.0, 0.6), rot)
	# Front (-Z, facing the plaza): door, windows, step, flower boxes.
	var front := -d * 0.5
	var door_c := mat(wall.darkened(0.45).lerp(Color(0.55, 0.35, 0.25), 0.6))
	mesh_at(self, box(Vector3(1.1, 1.9, 0.12)), door_c, pos + rot * Vector3(0, 0.95, front - 0.03), rot)
	mesh_at(self, ball(0.06), mat(Color(1.0, 0.85, 0.3), 0.3), pos + rot * Vector3(0.38, 0.95, front - 0.12), rot)
	var glass := mat(Color(0.7, 0.88, 1.0), 0.15, "glass")
	for sx in [-1.65, 1.65]:
		mesh_at(self, box(Vector3(1.0, 0.9, 0.1)), glass, pos + rot * Vector3(sx, 1.7, front - 0.03), rot)
		mesh_at(self, box(Vector3(1.15, 0.1, 0.18)), mat(Color.WHITE), pos + rot * Vector3(sx, 1.2, front - 0.06), rot)
		mesh_at(self, box(Vector3(1.0, 0.22, 0.25)), mat(Color(0.75, 0.5, 0.35)), pos + rot * Vector3(sx, 1.05, front - 0.15), rot)
		for f in 4:
			var fc: Color = [Color(1, 0.5, 0.55), Color(1, 0.85, 0.35), Color(0.75, 0.55, 1.0), Color(1, 1, 1)][f]
			mesh_at(self, ball(0.09, 8), mat(fc), pos + rot * Vector3(sx - 0.36 + f * 0.24, 1.22, front - 0.15), rot)
	mesh_at(self, box(Vector3(1.6, 0.14, 0.8)), mat(Color(0.85, 0.82, 0.78)), pos + rot * Vector3(0, 0.07, front - 0.4), rot)
	solid_box(pos + Vector3(0, h * 0.5, 0), Vector3(w + 0.3, h, d + 0.3), yaw)
	var sign_pos := pos + rot * Vector3(0, 2.35, front - 0.1)
	var l := label(title, sign_pos, 48, Color(1, 1, 1), Color(0.35, 0.25, 0.3))
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.basis = rot * Basis(Vector3.UP, PI)
	if mine:
		spots.append({"kind": "home", "pos": pos + rot * Vector3(0, 0, front - 1.0), "radius": 1.6, "label": "우리 집 들어가기"})
		# Mailbox.
		mesh_at(self, cyl(0.05, 0.05, 1.0), mat(Color(0.4, 0.3, 0.25)), pos + rot * Vector3(-2.2, 0.5, front - 1.2))
		mesh_at(self, box(Vector3(0.35, 0.3, 0.5)), mat(Color(0.95, 0.4, 0.4)), pos + rot * Vector3(-2.2, 1.1, front - 1.2), rot)


func portal(pos: Vector3, yaw: float, color: Color, kind: String, title: String) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var t := TorusMesh.new()
	t.inner_radius = 1.25
	t.outer_radius = 1.55
	t.rings = 32
	t.ring_segments = 12
	mesh_at(self, t, mat(color, 0.4), pos + Vector3(0, 1.55, 0), rot * Basis(Vector3.RIGHT, PI / 2))
	var swirl := StandardMaterial3D.new()
	swirl.albedo_color = color.lightened(0.5)
	swirl.albedo_color.a = 0.6
	swirl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	swirl.emission_enabled = true
	swirl.emission = color.lightened(0.3)
	swirl.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var disc := cyl(1.27, 1.27, 0.04, 32)
	mesh_at(self, disc, swirl, pos + Vector3(0, 1.55, 0), rot * Basis(Vector3.RIGHT, PI / 2), Vector3.ONE, false)
	for sx in [-1.45, 1.45]:
		mesh_at(self, cyl(0.3, 0.4, 0.3), mat(color.darkened(0.2)), pos + rot * Vector3(sx, 0.15, 0))
	label(title, pos + Vector3(0, 3.6, 0), 72, Color.WHITE, color.darkened(0.4))
	spots.append({"kind": "game", "pos": pos, "radius": 1.8, "label": title, "data": kind})


func flowers(rng: RandomNumberGenerator, count: int, rmin: float, rmax: float, avoid: Callable) -> void:
	var colors := [Color(1, 0.55, 0.6), Color(1, 0.88, 0.35), Color(0.78, 0.6, 1.0), Color(1, 1, 1), Color(1, 0.65, 0.35)]
	for c in colors:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ball(0.08, 8)
		var n := count / colors.size()
		mm.instance_count = n * 2
		for k in n:
			var p := Vector3.ZERO
			for tries in 10:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf_range(rmin * rmin, rmax * rmax))
				p = Vector3(cos(a) * r, 0.0, sin(a) * r)
				if not avoid.call(p):
					break
			mm.set_instance_transform(k * 2, Transform3D(Basis.from_scale(Vector3(1, 0.7, 1)), p + Vector3(0, 0.12, 0)))
			mm.set_instance_transform(k * 2 + 1, Transform3D(Basis.from_scale(Vector3(0.25, 1.0, 0.25)), p + Vector3(0, 0.05, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat(c, 0.9)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func fountain() -> void:
	var stone := mat(Color(0.9, 0.88, 0.92), 0.7)
	mesh_at(self, cyl(2.6, 2.7, 0.6, 40), stone, Vector3(0, 0.3, 0))
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.5, 0.85, 0.95)
	wm.roughness = 0.05
	wm.metallic = 0.2
	mesh_at(self, cyl(2.3, 2.3, 0.62, 40), wm, Vector3(0, 0.32, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, cyl(0.35, 0.5, 1.6), stone, Vector3(0, 1.0, 0))
	mesh_at(self, cyl(1.1, 0.6, 0.3, 32), stone, Vector3(0, 1.8, 0))
	mesh_at(self, cyl(0.95, 0.95, 0.31, 32), wm, Vector3(0, 1.82, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, ball(0.3), wm, Vector3(0, 2.15, 0))
	for k in 8:
		var a := TAU * k / 8.0
		mesh_at(self, ball(0.12, 8), wm, Vector3(cos(a) * 0.8, 2.05, sin(a) * 0.8), Basis.IDENTITY, Vector3(1, 1.6, 1), false)
	solid_cyl(Vector3.ZERO, 2.7, 1.0)


# ---------------------------------------------------------------- plaza ---

func build_plaza() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var grass := textured(noise_texture("grass", Color(0.42, 0.72, 0.34), 0.14, 0.05), 0.18, "grass")
	var soil := mat(Color(0.86, 0.76, 0.58))
	ground(ISLAND_R, grass, soil)
	mesh_at(self, cyl(ISLAND_R + 2.5, ISLAND_R + 4.5, 0.8, 64), mat(Color(0.96, 0.88, 0.7)), Vector3(0, -0.55, 0), Basis.IDENTITY, Vector3.ONE, false)
	add_water()
	var paving := textured(tiles_texture("pave", Color(0.86, 0.76, 0.66), Color(0.8, 0.68, 0.64), Color(0.66, 0.58, 0.55)), 0.25, "pave")
	mesh_at(self, cyl(9.5, 9.5, 0.04, 64), paving, Vector3(0, 0.02, 0), Basis.IDENTITY, Vector3.ONE, false)
	fountain()
	# Paths out to the houses and portals.
	var exits := [0.0, 72.0, 144.0, 216.0, 288.0]
	for deg in exits:
		var a := deg_to_rad(deg)
		var dir := Vector3(sin(a), 0, -cos(a))
		mesh_at(self, box(Vector3(2.6, 0.04, 12.0)), paving, dir * 15.0 + Vector3(0, 0.021, 0), Basis(Vector3.UP, -a), Vector3.ONE, false)
	# Houses (one is the player's), facing the plaza.
	var homes := [
		[72.0, Color(1.0, 0.86, 0.78), Color(0.95, 0.45, 0.45), "우리 집", true],
		[144.0, Color(0.82, 0.92, 1.0), Color(0.4, 0.55, 0.9), "하늘 카페", false],
		[216.0, Color(0.95, 0.95, 0.8), Color(0.45, 0.75, 0.5), "숲 도서관", false],
	]
	for h in homes:
		var a := deg_to_rad(h[0])
		var dir := Vector3(sin(a), 0, -cos(a))
		house(dir * 23.0, -a + PI, h[1], h[2], h[3], h[4])
	portal(Vector3(0, 0, -21.0), 0.0, Color(1.0, 0.75, 0.25), "coin", "코인 러시")
	var pa := deg_to_rad(288.0)
	portal(Vector3(sin(pa), 0, -cos(pa)) * 21.0, -pa, Color(0.6, 0.5, 1.0), "jump", "점프 챌린지")
	# Benches around the fountain.
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		var dir := Vector3(sin(a), 0, -cos(a))
		bench(dir * 6.0, -a + PI)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0 + 0.2
		lamp(Vector3(sin(a), 0, -cos(a)) * 10.2)
	# Dance floor with coloured tiles.
	dance_floor = Vector3(10.5, 0, 10.5)
	var tile_colors := [Color(1, 0.6, 0.7), Color(0.6, 0.8, 1), Color(1, 0.9, 0.5), Color(0.7, 1, 0.75)]
	for x in 4:
		for z in 4:
			var m := mat(tile_colors[(x + z) % 4], 0.3, "dance")
			m.emission_enabled = true
			m.emission = (tile_colors[(x + z) % 4] as Color)
			m.emission_energy_multiplier = 0.25
			mesh_at(self, box(Vector3(1.15, 0.08, 1.15)), m, dance_floor + Vector3(x - 1.5, 0.04, z - 1.5) * 1.2, Basis.IDENTITY, Vector3.ONE, false)
	label("댄스 플로어", dance_floor + Vector3(0, 2.6, 0), 56, Color.WHITE, Color(0.7, 0.3, 0.5))
	spots.append({"kind": "dance", "pos": dance_floor, "radius": 2.4, "label": "춤추기"})
	# Trees and flowers away from paths, houses and the plaza.
	var avoid := func(p: Vector3) -> bool:
		var r := Vector2(p.x, p.z).length()
		if r < 11.0 or r > ISLAND_R - 1.5:
			return true
		var ang := fmod(rad_to_deg(atan2(p.x, -p.z)) + 360.0, 360.0)
		for e in exits:
			var dd := absf(fposmod(ang - float(e) + 180.0, 360.0) - 180.0)
			if dd * PI / 180.0 * r < 4.5:
				return true
		return p.distance_to(dance_floor) < 4.0
	var placed := 0
	var tries := 0
	while placed < 34 and tries < 500:
		tries += 1
		var a := rng.randf() * TAU
		var r := rng.randf_range(12.0, ISLAND_R - 2.5)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if avoid.call(p):
			continue
		tree(p, rng)
		placed += 1
	flowers(rng, 400, 9.8, ISLAND_R - 1.0, avoid)
	add_clouds(rng, 10, 70.0, 22.0)
	merge_static()
	for k in 24:
		var a := TAU * k / 24.0
		wander.append(Vector3(sin(a), 0, -cos(a)) * (4.0 + (k % 3) * 2.0))
	for e in exits:
		var a := deg_to_rad(e)
		wander.append(Vector3(sin(a), 0, -cos(a)) * 15.0)
	spawn = Vector3(0, 0, 8.0)
	spawn_yaw = 0.0
