class_name World
extends Node3D
## Building blocks for the places of Mini World, made of soft pastel shapes
## with simple collision (the village itself is in village.gd). Everything is
## generated, nothing is imported.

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
## Height of the sea surface where people can wade (-INF: nowhere).
var sea_y := -INF
## Where you come out of your house, and which way you face.
var home_front := Vector3.ZERO
var home_yaw := 0.0
## Floats over your mailbox while a present is waiting in it.
var mail_marker: Label3D


## How deep the water is over the ground at `p` (0: dry land).
func depth_at(_p: Vector3) -> float:
	return 0.0


## Keeps a point inside the walkable area (a circle of `bounds` by default).
func keep_inside(p: Vector3) -> Vector3:
	var h := Vector2(p.x, p.z)
	if h.length() > bounds:
		h = h.normalized() * bounds
		p.x = h.x
		p.z = h.y
	return p


## Points to walk through to reach `to` (straight there by default).
func route(_from: Vector3, to: Vector3) -> Array[Vector3]:
	return [to]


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
		# Plain coloured materials share one draw: the colour goes into the
		# vertices instead.
		var m := mi.material_override
		var kind := str(m.get_instance_id())
		if plain(m):
			kind = "plain_%.2f_%.2f" % [(m as StandardMaterial3D).roughness, (m as StandardMaterial3D).metallic]
		var key := "%d_%d_%s_%d" % [floori(mi.position.x / cell), floori(mi.position.z / cell), kind, mi.cast_shadow]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(mi)
	for key in groups:
		var list: Array = groups[key]
		var first := list[0] as MeshInstance3D
		var tinted := plain(first.material_override)
		if list.size() < 2 and not tinted:
			continue
		var out := MeshInstance3D.new()
		out.mesh = merged(list, tinted)
		out.material_override = tint_mat(first.material_override) if tinted else first.material_override
		out.cast_shadow = first.cast_shadow
		add_child(out)
		for mi: MeshInstance3D in list:
			remove_child(mi)
			mi.free()


static func plain(m: Material) -> bool:
	var sm := m as StandardMaterial3D
	return sm != null and sm.albedo_texture == null and not sm.emission_enabled and \
		sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not sm.uv1_triplanar and \
		sm.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and not sm.vertex_color_use_as_albedo


## One material per roughness/metal that takes its colour from the vertices.
static func tint_mat(m: StandardMaterial3D) -> StandardMaterial3D:
	var key := "tint_%.2f_%.2f" % [m.roughness, m.metallic]
	if not mats.has(key):
		var t := StandardMaterial3D.new()
		t.vertex_color_use_as_albedo = true
		t.vertex_color_is_srgb = true
		t.roughness = m.roughness
		t.metallic = m.metallic
		mats[key] = t
	return mats[key]


## The meshes of `list` in one, in this node's space; with `tinted`, each
## carries its material's colour in its vertices.
static func merged(list: Array, tinted: bool) -> ArrayMesh:
	if not tinted:
		var st := SurfaceTool.new()
		for mi: MeshInstance3D in list:
			st.append_from(mi.mesh, 0, mi.transform)
		return st.commit()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for mi: MeshInstance3D in list:
		var arr := mi.mesh.surface_get_arrays(0)
		var xf := mi.transform
		var nb := xf.basis.inverse().transposed()
		var base := verts.size()
		var col := (mi.material_override as StandardMaterial3D).albedo_color
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		for i in vs.size():
			verts.append(xf * vs[i])
			normals.append((nb * ns[i]).normalized() if i < ns.size() else Vector3.UP)
			colors.append(col)
		var idx = arr[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			for i: int in idx:
				indices.append(base + i)
		else:
			for i in vs.size():
				indices.append(base + i)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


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
		solid_cyl(pos + rot * Vector3(-2.2, 0, front - 1.2), 0.2, 1.3)
		spots.append({"kind": "mail", "pos": pos + rot * Vector3(-1.5, 0, front - 1.4), "radius": 1.0, "label": "우편함 열기"})
		mail_marker = label("!", pos + rot * Vector3(-2.2, 1.9, front - 1.2), 110, Color(1, 0.85, 0.2), Color(0.55, 0.3, 0.1))
		mail_marker.visible = false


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
