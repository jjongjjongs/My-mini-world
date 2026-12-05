class_name Village
extends World
## The village island: a plaza in the middle with roads out to the houses
## (north-west), the shops (east), the play area (north-east), the lake park
## (south-west) and the beach (south). Everything you can see is solid except
## small things like flowers and reeds; the lake has a bridge and a fishing
## dock, and the sea by the beach is shallow enough to wade into, then deep
## enough to swim in out to a line of buoys.

const R := 62.0
const SEA_Y := -0.45
## The beach's stretch of coast, as angles of (cos a, sin a) on the ground.
const WADE_FROM := 0.995   # 57 degrees
const WADE_TO := 1.798     # 103 degrees
## The pier's length, and how far the gently sloping (wading) sea floor
## reaches. Past that it drops to the deep floor, where you swim, out to the
## buoys at SWIM_R.
const WADE_R := R + 11.5
const SHELF := 14.0
const DROP := 4.0
const DEEP_Y := -1.4
const SWIM_R := R + 26.0

## Names of the areas, for the big map: [text, x, z].
const AREAS := [["중앙 광장", 0.0, 13.0], ["주택가", -27.0, -41.0], ["상점가", 33.0, 12.0], ["놀이 구역", 24.0, -46.0],
	["호수 공원", -28.0, 42.0], ["바닷가", 22.0, 45.0]]

var paving: Material
var sand: Material
var rects: Array[Rect2] = []
var nav := AStar3D.new()
var nav_ids := {}
var lake_c := Vector3(-28, 0, 26)
var lake_r := Vector2(13, 9)
var lake_outline: PackedVector3Array
var bridge_yaw := 0.25
var bridge_half := 10.0
var dock_shore := Vector3.ZERO
## Where you come out of each shop: [position, facing].
var shop_doors: Array = []


# --------------------------------------------------------------- bounds ---

## Keeps a point on the island, or in the sea off the beach (between the
## beach's two lines of buoys, out to the far one).
func keep_inside(p: Vector3) -> Vector3:
	var h := Vector2(p.x, p.z)
	var r := h.length()
	if r <= bounds:
		return p
	# In the beach's wedge of sea you can go out to the buoys; just past its
	# sides (where you can only be by drifting sideways out of it) you are
	# held at the side; anywhere else the island's edge stops you.
	var a := atan2(h.y, h.x)
	var past := maxf(WADE_FROM - a, a - WADE_TO)
	if past * r > 1.0:
		h = h.normalized() * bounds
		p.x = h.x
		p.z = h.y
		return p
	a = clampf(a, WADE_FROM, WADE_TO)
	r = minf(r, SWIM_R)
	p.x = cos(a) * r
	p.z = sin(a) * r
	return p


## Height of the ground (or sea floor) at a distance `r` from the middle, in
## the beach's sector.
static func shelf_y(r: float) -> float:
	if r <= R + 0.5:
		return 0.0
	if r <= R + SHELF:
		return -0.96 * (r - R - 0.5) / (SHELF - 0.5)
	return lerpf(-0.96, DEEP_Y, minf(1.0, (r - R - SHELF) / DROP))


func depth_at(p: Vector3) -> float:
	return maxf(0.0, SEA_Y - shelf_y(Vector2(p.x, p.z).length()))


# ---------------------------------------------------------------- build ---

func build_village() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	bounds = R - 1.0
	sea_y = SEA_Y
	var grass := textured(noise_texture("grass", Color(0.42, 0.72, 0.34), 0.14, 0.05), 0.18, "grass")
	sand = textured(noise_texture("beach", Color(0.9, 0.75, 0.5), 0.08, 0.25), 0.3, "beach")
	paving = textured(tiles_texture("pave", Color(0.86, 0.76, 0.66), Color(0.8, 0.68, 0.64), Color(0.66, 0.58, 0.55)), 0.25, "pave")
	island_ground(grass)
	add_water()
	build_plaza_square()
	build_roads()
	build_houses()
	build_shops()
	build_play_area()
	build_lake(rng)
	build_beach(rng)
	build_nav()
	build_trees(rng)
	add_clouds(rng, 14, 110.0, 30.0)
	merge_static()
	# Signs are only readable up close anyway.
	for l in find_children("*", "Label3D", false, false):
		(l as Label3D).visibility_range_end = 45.0
	spawn = Vector3(0, 0, 8.0)
	spawn_yaw = 0.0


func island_ground(grass: Material) -> void:
	mesh_at(self, cyl(R, R + 0.6, 2.0, 96), mat(Color(0.86, 0.76, 0.58)), Vector3(0, -1.0, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, cyl(R, R, 0.02, 96), grass, Vector3.ZERO, Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, cyl(R + 3.0, R + 5.0, 0.8, 96), mat(Color(0.93, 0.8, 0.58)), Vector3(0, -0.55, 0), Basis.IDENTITY, Vector3.ONE, false)
	var body := StaticBody3D.new()
	add_child(body)
	# The island top, and a floor far below in case anything slips off.
	var top := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = R + 0.5
	c.height = 2.0
	top.shape = c
	top.position.y = -1.0
	body.add_child(top)
	var under := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 2, 400)
	under.shape = b
	under.position.y = -2.4
	body.add_child(under)


func build_plaza_square() -> void:
	mesh_at(self, cyl(9.5, 9.5, 0.04, 64), paving, Vector3(0, 0.02, 0), Basis.IDENTITY, Vector3.ONE, false)
	fountain()
	for k in 4:
		var a := TAU * (k + 0.5) / 4.0
		bench(Vector3(sin(a), 0, -cos(a)) * 6.0, -a + PI)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0 + 0.2
		lamp(Vector3(sin(a), 0, -cos(a)) * 10.2)
	keep(Vector2.ZERO, Vector2(24, 24))
	signpost(Vector3(2.8, 0, -11), 0.0, ["주택가 →", "놀이 구역 →"])
	signpost(Vector3(11, 0, 2.8), -PI / 2, ["상점가 →"])
	signpost(Vector3(-2.8, 0, 11), PI, ["바닷가 →", "호수 공원 →"])


func road(a: Vector2, b: Vector2, w := 3.6) -> void:
	var mid := (a + b) / 2
	var yaw := atan2(b.x - a.x, b.y - a.y)
	mesh_at(self, box(Vector3(w, 0.04, a.distance_to(b) + w)), paving, Vector3(mid.x, 0.021, mid.y), Basis(Vector3.UP, yaw), Vector3.ONE, false)
	corridor(a, b, w + 2.0)


## Keeps trees off a strip between two points.
func corridor(a: Vector2, b: Vector2, w := 3.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 1.5))
	for i in n + 1:
		keep(a.lerp(b, float(i) / n), Vector2(w, w))


func keep(pos: Vector2, size: Vector2) -> void:
	rects.append(Rect2(pos - size / 2, size))


## A random place for something to pick up: on the beach (shells) or in the
## grass away from paths, buildings and the lake (clovers).
func find_spot(where: String, rng: RandomNumberGenerator) -> Vector3:
	for k in 60:
		if where == "beach":
			var a := rng.randf() * TAU
			var u := sqrt(rng.randf())
			var p := Vector2(10, 52) + Vector2(cos(a) * 24.0, sin(a) * 12.0) * u
			if p.y > 46.5 and p.length() < R - 1.5:
				return Vector3(p.x, 0.08, p.y)
		else:
			var p := Vector2(rng.randf_range(-R, R), rng.randf_range(-R, R))
			var d := p - Vector2(lake_c.x, lake_c.z)
			var in_lake := Vector2(d.x / lake_r.x, d.y / lake_r.y).length() < 1.4
			if open_at(p) and not in_lake and p.length() < R - 6.0 and p.y < 38.0:
				return Vector3(p.x, 0.02, p.y)
	return Vector3(0, 0.02, 14)


func open_at(p: Vector2) -> bool:
	if p.length() > R - 3.0:
		return false
	for r in rects:
		if r.has_point(p):
			return false
	return true


func build_roads() -> void:
	road(Vector2(0, -9), Vector2(0, -50))
	road(Vector2(0, 9), Vector2(0, 44))
	road(Vector2(-9, 0), Vector2(-52, 0))
	road(Vector2(9, 0), Vector2(54, 0))
	road(Vector2(0, -30), Vector2(-48, -30), 3.0)
	road(Vector2(-14, -30), Vector2(-14, -46), 3.0)
	road(Vector2(0, -32), Vector2(34, -32), 3.0)
	road(Vector2(-6, 6), Vector2(-11, 18), 2.4)


const WALLS := [Color(1.0, 0.86, 0.78), Color(0.82, 0.92, 1.0), Color(0.95, 0.95, 0.8), Color(0.9, 0.84, 1.0), Color(0.85, 1.0, 0.88), Color(1.0, 0.92, 0.75)]
const ROOFS := [Color(0.95, 0.45, 0.45), Color(0.4, 0.55, 0.9), Color(0.45, 0.75, 0.5), Color(0.7, 0.5, 0.9), Color(0.95, 0.65, 0.35), Color(0.55, 0.4, 0.35)]
const HOUSE_NAMES := ["우리 집", "모모네", "토리네", "하나네", "보리네", "루루네", "쿠키네", "솜이네"]


func build_houses() -> void:
	var k := 0
	for x: float in [-6.0, -21.0, -31.0, -41.0]:
		for side: int in [-1, 1]:
			var z := -30.0 + side * 6.0
			var yaw := 0.0 if side == 1 else PI
			house(Vector3(x, 0, z), yaw, WALLS[k % WALLS.size()], ROOFS[(k * 5) % ROOFS.size()], HOUSE_NAMES[k], k == 0)
			if k == 0:
				home_front = Vector3(x, 0, z) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -3.4)
				home_yaw = yaw
			keep(Vector2(x, z), Vector2(8, 8))
			# A picket fence either side of the garden gate.
			var rot := Basis(Vector3.UP, yaw)
			for sx: float in [-2.25, 2.25]:
				fence(Vector3(x, 0, z) + rot * Vector3(sx, 0, -4.1), yaw, 1.5)
			k += 1


func fence(center: Vector3, yaw: float, length: float) -> void:
	var rot := Basis(Vector3.UP, yaw)
	var white := mat(Color.WHITE)
	var n := int(length / 0.5) + 1
	for i in n:
		mesh_at(self, box(Vector3(0.1, 0.65, 0.08)), white, center + rot * Vector3(-length / 2 + i * length / (n - 1), 0.33, 0), rot)
	for y: float in [0.25, 0.5]:
		mesh_at(self, box(Vector3(length, 0.07, 0.05)), white, center + rot * Vector3(0, y, 0.02), rot)
	solid_box(center + Vector3(0, 0.5, 0), Vector3(length, 1.0, 0.2), yaw)


const SHOPS := [["하늘 카페", Color(0.82, 0.92, 1.0), Color(0.4, 0.55, 0.9), Color(0.35, 0.6, 0.95)],
	["옷가게", Color(1.0, 0.9, 0.95), Color(0.95, 0.5, 0.65), Color(0.95, 0.45, 0.6)],
	["가구점", Color(0.98, 0.9, 0.78), Color(0.6, 0.42, 0.3), Color(0.85, 0.55, 0.3)],
	["빵집", Color(1.0, 0.95, 0.82), Color(0.9, 0.6, 0.35), Color(0.95, 0.65, 0.25)],
	["꽃집", Color(0.9, 1.0, 0.9), Color(0.45, 0.75, 0.5), Color(0.4, 0.75, 0.45)],
	["잡화점", Color(0.95, 0.92, 1.0), Color(0.6, 0.5, 0.9), Color(0.6, 0.45, 0.9)]]


func build_shops() -> void:
	for i in SHOPS.size():
		var s: Array = SHOPS[i]
		var x := 17.0 + (i / 2) * 11.0
		var side := -1 if i % 2 == 0 else 1
		var yaw := PI if side == -1 else 0.0
		shop(Vector3(x, 0, side * 6.5), yaw, s[1], s[2], s[3], s[0])
		var door := Vector3(x, 0, side * 6.5) + Basis(Vector3.UP, yaw) * Vector3(0, 0, -3.3)
		shop_doors.append([door, yaw])
		spots.append({"kind": "shop", "pos": door, "radius": 1.5, "data": i, "label": "%s 들어가기" % s[0]})
		lamp(Vector3(x + 5.5, 0, side * 3.0))


func shop(pos: Vector3, yaw: float, wall: Color, roof: Color, awning: Color, title: String) -> void:
	house(pos, yaw, wall, roof, title)
	var rot := Basis(Vector3.UP, yaw)
	for k in 6:
		var c := awning if k % 2 == 0 else Color.WHITE
		mesh_at(self, box(Vector3(0.84, 0.08, 1.3)), mat(c), pos + rot * Vector3(-2.1 + k * 0.84, 2.75, -2.8), rot * Basis(Vector3.RIGHT, -0.35))
	mesh_at(self, box(Vector3(3.2, 0.9, 0.15)), mat(Color(1, 0.98, 0.94)), pos + rot * Vector3(0, 3.6, -2.4), rot)
	var l := label(title, pos + rot * Vector3(0, 3.6, -2.5), 64, awning.darkened(0.3), Color.WHITE)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.basis = rot * Basis(Vector3.UP, PI)
	keep(Vector2(pos.x, pos.z), Vector2(8, 8))


func signpost(p: Vector3, yaw: float, lines: Array) -> void:
	mesh_at(self, cyl(0.07, 0.08, 2.6), mat(Color(0.55, 0.4, 0.3)), p + Vector3(0, 1.3, 0))
	var rot := Basis(Vector3.UP, yaw)
	for k in lines.size():
		var y := 2.3 - k * 0.42
		var dir := 1.0 if (lines[k] as String).ends_with("→") else -1.0
		mesh_at(self, box(Vector3(1.6, 0.34, 0.06)), mat(Color(0.98, 0.9, 0.7)), p + rot * Vector3(dir * 0.7, y, 0), rot)
		var l := label(lines[k], p + rot * Vector3(dir * 0.7, y, -0.05), 30, Color(0.4, 0.28, 0.2), Color(1, 0.95, 0.85))
		l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		l.basis = rot * Basis(Vector3.UP, PI)
	solid_cyl(p, 0.12, 2.6)


func build_play_area() -> void:
	dance_floor = Vector3(22, 0, -20)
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
	keep(Vector2(dance_floor.x, dance_floor.z), Vector2(9, 9))
	portal(Vector3(18, 0, -38), 0.0, Color(1.0, 0.75, 0.25), "coin", "코인 러시")
	portal(Vector3(30, 0, -38), 0.0, Color(0.6, 0.5, 1.0), "jump", "점프 챌린지")
	keep(Vector2(24, -38), Vector2(18, 7))
	signpost(Vector3(24, 0, -34.5), 0.0, ["← 코인 러시", "점프 챌린지 →"])


# ----------------------------------------------------------------- lake ---

## Outline of a wobbly blob around `c`: radius `r` scaled by a smooth noise.
## Points past `clip_r` from the island middle are pulled in to it.
static func blob_outline(c: Vector3, r: Vector2, wobble: float, seed_: int, clip_r := 1e9, seg := 72, scale := 1.0) -> PackedVector3Array:
	var noise := FastNoiseLite.new()
	noise.seed = seed_
	noise.frequency = 1.6
	var pts := PackedVector3Array()
	for i in seg:
		var a := TAU * i / seg
		var k := (1.0 + noise.get_noise_2d(cos(a), sin(a)) * wobble) * scale
		var w := c + Vector3(cos(a) * r.x * k, 0, sin(a) * r.y * k)
		var flat := Vector2(w.x, w.z)
		if flat.length() > clip_r:
			flat = flat.normalized() * clip_r
			w = Vector3(flat.x, 0, flat.y)
		pts.append(w)
	return pts


## A flat fan over an outline (world points), around `c`. UV.x is 0 at the
## middle and 1 at the edge.
static func fan(c: Vector3, pts: PackedVector3Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, 0))
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(1, 0))
		st.add_vertex(pts[i] - c)
		st.set_uv(Vector2(1, 0))
		st.add_vertex(pts[(i + 1) % pts.size()] - c)
	return st.commit()


static func pond_mat() -> ShaderMaterial:
	if mats.has("pond"):
		return mats["pond"]
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 deep = vec3(0.18, 0.5, 0.72);
	vec3 shallow = vec3(0.5, 0.86, 0.88);
	float ripple = sin(wp.x * 1.3 + TIME * 1.1) * sin(wp.z * 1.1 - TIME * 0.8);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep, shallow, smoothstep(0.45, 1.0, UV.x)) + ripple * 0.025 + f * 0.2;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	mats["pond"] = m
	return m


## A body for invisible walls: people bump into it, the camera looks through.
func see_through() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.set_meta("see_through", true)
	add_child(body)
	return body


## A solid box with any orientation.
func solid_xform(xf: Transform3D, size: Vector3, parent: StaticBody3D = null) -> void:
	var body := parent
	if body == null:
		body = StaticBody3D.new()
		add_child(body)
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	shape.shape = b
	shape.transform = xf
	body.add_child(shape)


func build_lake(rng: RandomNumberGenerator) -> void:
	var c := lake_c
	var r := lake_r
	lake_outline = blob_outline(c, r, 0.18, 5)
	var shore := blob_outline(c, r, 0.18, 5, 1e9, 72, 1.12)
	mesh_at(self, fan(c, shore), mat(Color(0.86, 0.8, 0.7), 0.95), c + Vector3(0, 0.05, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, fan(c, lake_outline), pond_mat(), c + Vector3(0, 0.08, 0), Basis.IDENTITY, Vector3.ONE, false)
	var rot := Basis(Vector3.UP, bridge_yaw)
	var axis := rot * Vector3(0, 0, 1)
	# The bridge spans the lake where its axis meets the shore, plus a little.
	var reach := 0.0
	for p in lake_outline:
		var d := p - c
		if absf(d.dot(rot * Vector3.RIGHT)) < 1.5:
			reach = maxf(reach, absf(d.dot(axis)))
	bridge_half = reach + 2.0
	var dock_dir := Vector3.RIGHT
	dock_shore = c + dock_dir * 0.0
	for p in lake_outline:
		var d := p - c
		if absf(d.z) < 1.2 and d.x > 0.0:
			dock_shore = Vector3(maxf(dock_shore.x, p.x), 0, c.z)
	# Walls around the water, open where the bridge and the dock meet the shore.
	var walls := see_through()
	var n := lake_outline.size()
	for i in n:
		var a := lake_outline[i]
		var b := lake_outline[(i + 1) % n]
		var mid := (a + b) / 2
		var d := mid - c
		if absf(d.dot(rot * Vector3.RIGHT)) < 1.25 or (absf(d.z) < 0.95 and d.x > 0.0):
			continue
		var seg := b - a
		var xf := Transform3D(Basis(Vector3.UP, atan2(seg.x, seg.z)), mid + Vector3(0, 1.0, 0))
		solid_xform(xf, Vector3(0.4, 2.0, seg.length() + 0.3), walls)
	# Rounded stones along the shore.
	var stone_cols := [Color(0.78, 0.76, 0.74), Color(0.68, 0.67, 0.66), Color(0.85, 0.82, 0.76)]
	for i in n:
		if i % 2 == 1 and rng.randf() < 0.5:
			continue
		var p := c + (lake_outline[i] - c) * rng.randf_range(1.02, 1.08)
		var d := p - c
		if absf(d.dot(rot * Vector3.RIGHT)) < 1.6 or (absf(d.z) < 1.4 and d.x > 0.0):
			continue
		var sz := rng.randf_range(0.25, 0.5)
		mesh_at(self, ball(1.0, 10), mat(stone_cols[i % 3], 0.9), p + Vector3(0, sz * 0.25, 0), Basis(Vector3.UP, rng.randf() * TAU), Vector3(sz * 1.3, sz * 0.7, sz))
		solid_cyl(p, sz * 0.9, 0.5)
	# Reeds in clumps (you can brush through these).
	var reed := mat(Color(0.45, 0.68, 0.35))
	var cattail := mat(Color(0.55, 0.38, 0.25))
	for clump in 7:
		var base := c + (lake_outline[(clump * 10 + 3) % n] - c) * 0.94
		for k in 7:
			var p := base + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
			var h := rng.randf_range(0.9, 1.5)
			var tilt := Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(0.0, 0.2))
			mesh_at(self, cyl(0.025, 0.04, h, 6), reed, p + tilt * Vector3(0, h / 2, 0), tilt)
			if k % 2 == 0:
				mesh_at(self, cyl(0.06, 0.06, 0.25, 8), cattail, p + tilt * Vector3(0, h + 0.05, 0), tilt)
	# Lily pads, some in flower.
	var pad := mat(Color(0.38, 0.72, 0.4), 0.6)
	for i in 16:
		var a := rng.randf() * TAU
		var p := c + Vector3(cos(a) * r.x, 0, sin(a) * r.y) * rng.randf_range(0.35, 0.75)
		if absf((p - c).dot(rot * Vector3.RIGHT)) < 2.0:
			continue
		var sz := rng.randf_range(0.35, 0.6)
		mesh_at(self, cyl(sz, sz, 0.03, 14), pad, p + Vector3(0, 0.1, 0), Basis(Vector3.UP, rng.randf() * TAU), Vector3.ONE, false)
		if i % 3 == 0:
			mesh_at(self, ball(0.13, 8), mat(Color(1, 0.7, 0.8)), p + Vector3(0.1, 0.18, 0), Basis.IDENTITY, Vector3(1, 0.7, 1))
	build_bridge()
	build_dock()
	# Benches looking over the water.
	for i: int in [44, 50, 56]:
		var p := c + (lake_outline[i] - c) * 1.3
		var d := c - p
		bench(p, atan2(-d.x, -d.z))
		keep(Vector2(p.x, p.z), Vector2(3, 3))
	label("호수 공원", c + Vector3(0, 3.5, -r.y - 3.5), 64, Color.WHITE, Color(0.3, 0.6, 0.4))
	spots.append({"kind": "fish", "pos": dock_shore + Vector3(-3.9, 0.12, 0), "radius": 1.3, "label": "낚시하기",
		"data": {"yaw": PI / 2, "bobber": dock_shore + Vector3(-7.5, 0.1, 0.4)}})
	var side := rot * Vector3.RIGHT
	spots.append({"kind": "fish", "pos": c + Vector3(0, 1.2, 0), "radius": 1.3, "label": "낚시하기",
		"data": {"yaw": atan2(-side.x, -side.z), "bobber": c + side * 3.5 + Vector3(0, 0.1, 0)}})
	keep(Vector2(c.x, c.z), Vector2(r.x * 2.7, r.y * 2.7))


## Height of the bridge deck at `t` (0..1 along it).
func bridge_h(t: float) -> float:
	return sin(clampf(t, 0.0, 1.0) * PI) * 1.2


func build_bridge() -> void:
	var c := lake_c
	var wood := mat(Color(0.8, 0.56, 0.38))
	var dark := mat(Color(0.6, 0.4, 0.28))
	var rot := Basis(Vector3.UP, bridge_yaw)
	var length := bridge_half * 2.0
	var steps := 20
	var body := StaticBody3D.new()
	add_child(body)
	var rails := see_through()
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var z0 := (t0 - 0.5) * length
		var z1 := (t1 - 0.5) * length
		var h0 := bridge_h(t0)
		var h1 := bridge_h(t1)
		var seg_len := Vector2(z1 - z0, h1 - h0).length()
		var tilt := rot * Basis(Vector3.RIGHT, -atan2(h1 - h0, z1 - z0))
		var mid := c + rot * Vector3(0, (h0 + h1) / 2 - 0.06, (z0 + z1) / 2)
		mesh_at(self, box(Vector3(2.4, 0.12, seg_len * 0.94)), wood, mid, tilt)
		solid_xform(Transform3D(tilt, mid), Vector3(2.4, 0.12, seg_len + 0.05), body)
		for sx: float in [-1.15, 1.15]:
			var rail := c + rot * Vector3(sx, (h0 + h1) / 2 + 0.7, (z0 + z1) / 2)
			mesh_at(self, box(Vector3(0.08, 0.08, seg_len)), dark, rail, tilt)
			# Tall invisible rails so nobody hops off into the lake.
			solid_xform(Transform3D(tilt, c + rot * Vector3(sx * 1.05, (h0 + h1) / 2 + 1.0, (z0 + z1) / 2)), Vector3(0.15, 2.0, seg_len + 0.05), rails)
			if i % 3 == 0:
				mesh_at(self, box(Vector3(0.1, 0.75, 0.1)), dark, c + rot * Vector3(sx, h0 + 0.35, z0), rot)


func build_dock() -> void:
	var wood := mat(Color(0.75, 0.55, 0.38))
	var dark := mat(Color(0.6, 0.4, 0.28))
	var top := 0.14
	var land := dock_shore + Vector3(0.6, 0, 0)
	var tip := dock_shore + Vector3(-4.6, 0, 0)
	var center := (land + tip) / 2
	var length := land.x - tip.x
	mesh_at(self, box(Vector3(length, 0.12, 1.8)), wood, center + Vector3(0, top - 0.06, 0))
	var body := StaticBody3D.new()
	add_child(body)
	solid_xform(Transform3D(Basis.IDENTITY, center + Vector3(0, top - 0.06, 0)), Vector3(length, 0.12, 1.8), body)
	# A gentle ramp up from the grass.
	var ramp := Transform3D(Basis(Vector3.FORWARD, atan2(top, 1.2)), land + Vector3(0.6, top / 2 - 0.05, 0))
	mesh_at(self, box(Vector3(1.25, 0.1, 1.8)), wood, ramp.origin, ramp.basis)
	solid_xform(ramp, Vector3(1.25, 0.1, 1.8), body)
	# Invisible sides and end.
	var sides := see_through()
	for sz: float in [-1.0, 1.0]:
		solid_xform(Transform3D(Basis.IDENTITY, Vector3(center.x - 0.5, 1.0, center.z + sz)), Vector3(length - 1.0, 2.0, 0.15), sides)
	solid_xform(Transform3D(Basis.IDENTITY, Vector3(tip.x - 0.05, 1.0, center.z)), Vector3(0.15, 2.0, 2.1), sides)
	for px in [tip.x + 0.2, center.x, land.x - 1.0]:
		for pz: float in [-0.85, 0.85]:
			mesh_at(self, cyl(0.09, 0.09, 0.9), dark, Vector3(px, 0.0, center.z + pz))
	# A little rowing boat tied alongside.
	var boat := tip + Vector3(1.0, 0.18, 1.9)
	mesh_at(self, box(Vector3(2.2, 0.35, 0.9)), mat(Color(0.95, 0.55, 0.5)), boat, Basis(Vector3.UP, 0.15))
	mesh_at(self, box(Vector3(1.9, 0.1, 0.7)), mat(Color(0.98, 0.95, 0.9)), boat + Vector3(0, 0.15, 0), Basis(Vector3.UP, 0.15))


# ---------------------------------------------------------------- beach ---

func build_beach(rng: RandomNumberGenerator) -> void:
	var c := Vector3(10, 0, 52)
	var r := Vector2(26, 14)
	var outline := blob_outline(c, r, 0.12, 9, R + 0.5)
	mesh_at(self, fan(c, outline), sand, c + Vector3(0, 0.06, 0), Basis.IDENTITY, Vector3.ONE, false)
	build_shelf()
	# Parasols with towels.
	var cols := [Color(1, 0.5, 0.55), Color(0.4, 0.7, 1), Color(1, 0.85, 0.3), Color(0.98, 0.6, 0.35)]
	var spots_ := [Vector3(-6, 0, 50), Vector3(5, 0, 53), Vector3(17, 0, 53), Vector3(28, 0, 47)]
	for p in 4:
		parasol(spots_[p], cols[p])
	# Palms along the back of the beach.
	for x: float in [-13.0, -4.5, 4.5, 13.0, 21.5, 30.0]:
		palm(Vector3(x + rng.randf_range(-0.8, 0.8), 0, 43.0 + rng.randf_range(-1.0, 1.0)), rng)
	sandcastle(Vector3(14, 0, 57))
	mesh_at(self, ball(0.35, 16), mat(Color(1, 0.55, 0.6), 0.4), Vector3(-2, 0.35, 54))
	solid_cyl(Vector3(-2, 0, 54), 0.35, 0.7)
	for i in 10:
		var p := Vector3(rng.randf_range(-10, 30), 0.08, rng.randf_range(49, 58))
		if i % 2 == 0:
			for k in 5:
				var a := TAU * k / 5.0
				mesh_at(self, box(Vector3(0.08, 0.04, 0.28)), mat(Color(1, 0.6, 0.4)), p + Vector3(sin(a), 0, cos(a)) * 0.12, Basis(Vector3.UP, a), Vector3.ONE, false)
		else:
			mesh_at(self, ball(0.12, 8), mat(Color(1, 0.88, 0.85)), p, Basis.IDENTITY, Vector3(1, 0.5, 1.2), false)
	lifeguard(Vector3(-10, 0, 47))
	build_pier()
	build_buoys()
	keep(Vector2(c.x, c.z), Vector2(r.x * 2, r.y * 2))
	label("바닷가", Vector3(10, 4.0, 44), 64, Color.WHITE, Color(0.95, 0.6, 0.25))


## The sea floor off the beach: sand sloping gently down under the water,
## shallow enough to wade into. The same surface is the collision.
func build_shelf() -> void:
	var a0 := WADE_FROM - 0.14
	var a1 := WADE_TO + 0.14
	var radii := [R - 2.0, R + 0.5, R + 3.0, R + 5.5, R + 8.0, R + 10.5, R + SHELF, R + SHELF + DROP / 2, R + SHELF + DROP, SWIM_R + 4.0]
	var steps := 40
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var at := func(a: float, r: float) -> Vector3:
		return Vector3(cos(a) * r, shelf_y(r), sin(a) * r)
	for i in steps:
		var ua := lerpf(a0, a1, float(i) / steps)
		var ub := lerpf(a0, a1, float(i + 1) / steps)
		for j in radii.size() - 1:
			var A: Vector3 = at.call(ua, radii[j])
			var B: Vector3 = at.call(ub, radii[j])
			var C: Vector3 = at.call(ub, radii[j + 1])
			var D: Vector3 = at.call(ua, radii[j + 1])
			for v: Vector3 in [A, D, C, A, C, B]:
				st.set_uv(Vector2(v.x, v.z) * 0.3)
				st.add_vertex(v + Vector3(0, 0.06, 0))
				faces.append(v)
	st.generate_normals()
	var mi := mesh_at(self, st.commit(), sand, Vector3.ZERO, Basis.IDENTITY, Vector3.ONE, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cps := ConcavePolygonShape3D.new()
	cps.backface_collision = true
	cps.set_faces(faces)
	shape.shape = cps
	body.add_child(shape)
	add_child(body)


## Floats marking where you can swim: along both sides of the beach's wedge
## of sea and across its far end.
func build_buoys() -> void:
	var cols := [mat(Color(1, 0.4, 0.35), 0.35), mat(Color(1, 0.97, 0.92), 0.35)]
	var rope := mat(Color(0.95, 0.85, 0.5))
	var pts: Array[Vector3] = []
	for a: float in [WADE_FROM, WADE_TO]:
		var n := int((SWIM_R - R - 6.0) / 3.0)
		for k in n:
			var r := R + 6.0 + k * 3.0
			pts.append(Vector3(cos(a) * r, 0, sin(a) * r))
	var arc := int((WADE_TO - WADE_FROM) * SWIM_R / 3.0)
	var prev := Vector3.ZERO
	for k in arc + 1:
		var a := lerpf(WADE_FROM, WADE_TO, float(k) / arc)
		var q := Vector3(cos(a), 0, sin(a)) * (SWIM_R + 0.4)
		pts.append(q)
		if k > 0:
			var mid := (prev + q) / 2
			mesh_at(self, box(Vector3(0.04, 0.04, prev.distance_to(q))), rope, mid + Vector3(0, SEA_Y + 0.08, 0), Basis(Vector3.UP, atan2(q.x - prev.x, q.z - prev.z)), Vector3.ONE, false)
		prev = q
	for i in pts.size():
		var b := pts[i] + Vector3(0, SEA_Y + 0.08, 0)
		mesh_at(self, ball(0.24, 12), cols[i % 2], b, Basis.IDENTITY, Vector3(1, 0.8, 1), false)
		mesh_at(self, cyl(0.03, 0.03, 0.4), cols[(i + 1) % 2], b + Vector3(0, 0.3, 0), Basis.IDENTITY, Vector3.ONE, false)


func parasol(p: Vector3, c: Color) -> void:
	mesh_at(self, cyl(0.04, 0.04, 2.2), mat(Color.WHITE), p + Vector3(0, 1.1, 0))
	mesh_at(self, cyl(0.05, 1.3, 0.5, 16), mat(c), p + Vector3(0, 2.3, 0))
	# A towel to lie on in the shade (the sun is high in the south-west, so the
	# shade falls a little north-east of the pole), with a pillow at the head end.
	var towel := p + Vector3(1.0, 0.09, -1.6)
	mesh_at(self, box(Vector3(0.9, 0.04, 1.8)), mat(c.lightened(0.5)), towel, Basis.IDENTITY, Vector3.ONE, false)
	for k in 3:
		mesh_at(self, box(Vector3(0.9, 0.045, 0.12)), mat(c), towel + Vector3(0, 0.001, -0.45 + 0.45 * k), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, box(Vector3(0.5, 0.08, 0.28)), mat(Color(1, 0.98, 0.94)), towel + Vector3(0, 0.06, 0.62), Basis.IDENTITY, Vector3.ONE, false)
	seats.append({"pos": towel + Vector3(0, 0.02, -0.02), "yaw": 0.0, "height": 0.0, "lie": true})
	solid_cyl(p, 0.12, 2.2)


func sandcastle(cc: Vector3) -> void:
	var castle := mat(Color(0.92, 0.78, 0.52))
	mesh_at(self, box(Vector3(1.6, 0.5, 1.6)), castle, cc + Vector3(0, 0.3, 0))
	for k in 4:
		var o := Vector3(0.7 if k % 2 == 0 else -0.7, 0, 0.7 if k < 2 else -0.7)
		mesh_at(self, cyl(0.25, 0.3, 0.9, 10), castle, cc + o + Vector3(0, 0.5, 0))
		mesh_at(self, cyl(0.0, 0.3, 0.35, 10), castle, cc + o + Vector3(0, 1.12, 0))
	mesh_at(self, cyl(0.02, 0.02, 0.6), mat(Color.WHITE), cc + Vector3(0, 0.85, 0))
	mesh_at(self, box(Vector3(0.3, 0.18, 0.02)), mat(Color(1, 0.4, 0.45)), cc + Vector3(0.15, 1.05, 0))
	solid_box(cc + Vector3(0, 0.6, 0), Vector3(2.0, 1.2, 2.0))


func lifeguard(lg: Vector3) -> void:
	for sx: float in [-0.6, 0.6]:
		for sz: float in [-0.6, 0.6]:
			mesh_at(self, cyl(0.06, 0.06, 2.0), mat(Color.WHITE), lg + Vector3(sx, 1.0, sz))
	var red := mat(Color(0.95, 0.4, 0.4))
	mesh_at(self, box(Vector3(1.6, 0.12, 1.6)), red, lg + Vector3(0, 2.0, 0))
	mesh_at(self, box(Vector3(1.0, 0.9, 0.1)), red, lg + Vector3(0, 2.5, 0.6))
	mesh_at(self, cyl(0.05, 1.0, 0.4, 12), mat(Color.WHITE), lg + Vector3(0, 3.4, 0))
	solid_box(lg + Vector3(0, 1.5, 0), Vector3(1.5, 3.0, 1.5))


func palm(p: Vector3, rng: RandomNumberGenerator) -> void:
	var bark := mat(Color(0.7, 0.55, 0.38))
	var leaf := mat(Color(0.35, 0.72, 0.38), 0.8)
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	var bend := lean.cross(Vector3.UP).normalized()
	var top := p
	for i in 7:
		var t := float(i) / 7.0
		var seg := p + lean * (t * t * 1.2) + Vector3(0, t * 4.2, 0)
		mesh_at(self, cyl(0.15 - t * 0.04, 0.18 - t * 0.04, 0.66, 8), bark, seg + Vector3(0, 0.3, 0), Basis(bend, -t * 0.35))
		top = seg + Vector3(0, 0.6, 0)
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf() * 0.3
		var dir := Vector3(cos(a), 0, sin(a))
		mesh_at(self, box(Vector3(1.9, 0.05, 0.5)), leaf, top + dir * 0.9 + Vector3(0, -0.25, 0), Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.4))
	for k in 3:
		mesh_at(self, ball(0.15, 8), mat(Color(0.55, 0.38, 0.22)), top + Vector3(cos(k * 2.1) * 0.2, -0.25, sin(k * 2.1) * 0.2))
	solid_cyl(p, 0.25, 4.0)
	keep(Vector2(p.x, p.z), Vector2(2.5, 2.5))


## A pier on posts from the beach out over the shallows.
func build_pier() -> void:
	var wood := mat(Color(0.75, 0.55, 0.38))
	var dark := mat(Color(0.55, 0.4, 0.28))
	var top := 0.26
	var z0 := R - 4.0
	var z1 := WADE_R + 0.5
	var mid := Vector3(0, top - 0.09, (z0 + z1) / 2)
	var length := z1 - z0
	mesh_at(self, box(Vector3(2.4, 0.18, length)), wood, mid)
	var body := StaticBody3D.new()
	add_child(body)
	solid_xform(Transform3D(Basis.IDENTITY, mid), Vector3(2.4, 0.18, length), body)
	var ramp := Transform3D(Basis(Vector3.RIGHT, -atan2(top - 0.06, 1.6)), Vector3(0, (top + 0.06) / 2 - 0.05, z0 - 0.8))
	mesh_at(self, box(Vector3(2.4, 0.1, 1.65)), wood, ramp.origin, ramp.basis)
	solid_xform(ramp, Vector3(2.4, 0.1, 1.65), body)
	for k in 8:
		for sx: float in [-1.1, 1.1]:
			mesh_at(self, cyl(0.12, 0.12, 2.0), dark, Vector3(sx, -0.8, z0 + 1 + k * length / 8.0))
	keep(Vector2(0, (z0 + z1) / 2), Vector2(4, length))


# ----------------------------------------------------------------- trees ---

func build_trees(rng: RandomNumberGenerator) -> void:
	for i in 900:
		var p := Vector2(rng.randf_range(-R, R), rng.randf_range(-R, R))
		var in_park := p.distance_to(Vector2(lake_c.x, lake_c.z)) < 24.0
		if open_at(p) and (in_park or rng.randf() < 0.35):
			tree(Vector3(p.x, 0, p.y), rng)
			keep(p, Vector2(3, 3))
	flowers(rng, 900, 12.0, R - 3.0, func(q: Vector3) -> bool: return not open_at(Vector2(q.x, q.z)))


# ------------------------------------------------------------ walkways ---

## Paths the townsfolk walk along, as a graph of points on the roads.
const NAV_POINTS := {
	"pn": Vector2(0, -7.5), "pe": Vector2(7.5, 0), "ps": Vector2(0, 7.5), "pw": Vector2(-7.5, 0),
	"pne": Vector2(5.3, -5.3), "pse": Vector2(5.3, 5.3), "psw": Vector2(-5.3, 5.3), "pnw": Vector2(-5.3, -5.3),
	"n1": Vector2(0, -20), "n2": Vector2(0, -31), "n3": Vector2(0, -45),
	"r1": Vector2(-10, -30), "r2": Vector2(-14, -30), "r3": Vector2(-26, -30), "r4": Vector2(-36, -30), "r5": Vector2(-46, -30),
	"r6": Vector2(-14, -43),
	"b1": Vector2(12, -32), "b2": Vector2(22, -32), "b3": Vector2(32, -32),
	"d1": Vector2(22, -23), "g1": Vector2(18, -35), "g2": Vector2(30, -35),
	"e1": Vector2(14, 0), "e2": Vector2(25, 0), "e3": Vector2(36, 0), "e4": Vector2(47, 0),
	"w1": Vector2(-15, 0), "w2": Vector2(-30, 0), "w3": Vector2(-44, 0),
	"s1": Vector2(0, 16), "s2": Vector2(0, 27), "s3": Vector2(0, 37), "s4": Vector2(0, 46),
	"k1": Vector2(-12, 51), "k2": Vector2(10, 48), "k3": Vector2(23, 50),
	"l1": Vector2(-11, 18), "l4": Vector2(-14, 39),
}
const NAV_EDGES := [
	["pn", "pne"], ["pne", "pe"], ["pe", "pse"], ["pse", "ps"], ["ps", "psw"], ["psw", "pw"], ["pw", "pnw"], ["pnw", "pn"],
	["pn", "n1"], ["n1", "n2"], ["n2", "n3"], ["n2", "r1"], ["r1", "r2"], ["r2", "r3"], ["r3", "r4"], ["r4", "r5"], ["r2", "r6"],
	["n2", "b1"], ["b1", "b2"], ["b2", "b3"], ["b2", "d1"], ["b1", "g1"], ["b3", "g2"],
	["pe", "e1"], ["e1", "e2"], ["e2", "e3"], ["e3", "e4"],
	["pw", "w1"], ["w1", "w2"], ["w2", "w3"],
	["ps", "s1"], ["s1", "s2"], ["s2", "s3"], ["s3", "s4"], ["s4", "k1"], ["s4", "k2"], ["k2", "k3"],
	["psw", "l1"], ["s3", "l4"],
]


func build_nav() -> void:
	var points: Dictionary = NAV_POINTS.duplicate()
	var edges: Array = NAV_EDGES.duplicate()
	# Lake: the dock, and over the bridge.
	var rot := Basis(Vector3.UP, bridge_yaw)
	var north := lake_c + rot * Vector3(0, 0, -bridge_half - 1.2)
	var south := lake_c + rot * Vector3(0, 0, bridge_half + 1.2)
	points["l2"] = Vector2(dock_shore.x + 2.0, dock_shore.z)
	points["bn"] = Vector2(north.x, north.z)
	points["bm"] = Vector2(lake_c.x, lake_c.z)
	points["bs"] = Vector2(south.x, south.z)
	edges += [["l1", "l2"], ["w2", "bn"], ["bn", "bm"], ["bm", "bs"], ["bs", "l4"], ["l2", "l4"]]
	for key in points:
		var id := nav_ids.size()
		nav_ids[key] = id
		var p: Vector2 = points[key]
		nav.add_point(id, Vector3(p.x, 0, p.y))
		wander.append(Vector3(p.x, 0, p.y))
	for e in edges:
		nav.connect_points(nav_ids[e[0]], nav_ids[e[1]])
		if not (e[0] in ["bn", "bm", "bs"] and e[1] in ["bn", "bm", "bs"]):
			corridor(points[e[0]], points[e[1]], 3.0)
	# Benches, the dance floor and the fishing spots hang off the nearest point.
	var extras: Array[Vector3] = [dance_floor]
	for s in seats:
		extras.append(s.pos)
	for p in extras:
		attach(p)


## Adds `p` to the walkway graph, joined to the nearest point it can walk to
## in a straight line without crossing the lake.
func attach(p: Vector3) -> int:
	var best := -1
	var best_d := INF
	for id in nav.get_point_ids():
		var q := nav.get_point_position(id)
		var d := q.distance_to(p)
		if d < best_d and not crosses_lake(q, p):
			best = id
			best_d = d
	var id := nav.get_available_point_id()
	nav.add_point(id, Vector3(p.x, 0, p.z))
	if best != -1:
		nav.connect_points(id, best)
		corridor(Vector2(p.x, p.z), Vector2(nav.get_point_position(best).x, nav.get_point_position(best).z), 2.5)
	return id


func crosses_lake(a: Vector3, b: Vector3) -> bool:
	for i in 21:
		var p := a.lerp(b, i / 20.0) - lake_c
		var e := Vector2(p.x / (lake_r.x * 1.35), p.z / (lake_r.y * 1.35))
		if e.length() < 1.0:
			return true
	return false


## Points to walk through from `from` to `to` along the walkways.
func route(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := nav.get_closest_point(Vector3(from.x, 0, from.z))
	var b := nav.get_closest_point(Vector3(to.x, 0, to.z))
	for p in nav.get_point_path(a, b):
		out.append(p)
	out.append(Vector3(to.x, 0, to.z))
	return out
