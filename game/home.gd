class_name Home
extends World
## The player's room: dollhouse walls (the wall nearest the camera disappears),
## furniture built from soft shapes, placed and saved by the player.

const ROOM := Vector2(10.0, 8.0)
const WALLS := [Color(1.0, 0.93, 0.88), Color(0.88, 0.94, 1.0), Color(0.93, 1.0, 0.9), Color(1.0, 0.9, 0.95), Color(0.95, 0.92, 1.0), Color(1.0, 0.98, 0.85)]
const FLOORS := [Color(0.85, 0.65, 0.45), Color(0.7, 0.5, 0.35), Color(0.95, 0.85, 0.7), Color(0.75, 0.78, 0.85), Color(1.0, 0.8, 0.82)]
## id: [name, price, seat height (0 = not a seat), footprint]
const CATALOG := {
	"chair": ["의자", 30, 0.45, Vector2(0.6, 0.6)],
	"table": ["테이블", 50, 0.0, Vector2(1.2, 0.9)],
	"sofa": ["소파", 120, 0.42, Vector2(2.0, 0.9)],
	"bed": ["침대", 150, 0.55, Vector2(1.6, 2.2)],
	"lamp": ["스탠드", 40, 0.0, Vector2(0.5, 0.5)],
	"plant": ["화분", 25, 0.0, Vector2(0.6, 0.6)],
	"shelf": ["책장", 80, 0.0, Vector2(1.4, 0.45)],
	"tv": ["TV", 140, 0.0, Vector2(1.6, 0.5)],
	"rug": ["러그", 35, 0.0, Vector2(2.4, 1.6)],
	"bear": ["곰인형", 60, 0.0, Vector2(0.6, 0.6)],
	"cushion": ["방석", 20, 0.12, Vector2(0.7, 0.7)],
	"bowl": ["어항", 70, 0.0, Vector2(0.7, 0.7)],
}

var save: SaveData
var items: Array[Node3D] = []
var wall_mats: Array[StandardMaterial3D] = []
var floor_mat: StandardMaterial3D
var selected: Node3D
## Edit mode: floor grid, and the cells under the selected piece (green: fits, red: blocked).
var grid: MeshInstance3D
var cells: MeshInstance3D
var cells_ok: StandardMaterial3D
var cells_bad: StandardMaterial3D
var dragging := false
var drag_from := Vector3.ZERO
var drag_ok := true


func build_home(s: SaveData) -> void:
	save = s
	bounds = 30.0
	var outside := mat(Color(0.98, 0.82, 0.86), 1.0, "void")
	mesh_at(self, cyl(14, 14, 0.2, 48), outside, Vector3(0, -0.12, 0), Basis.IDENTITY, Vector3.ONE, false)
	floor_mat = StandardMaterial3D.new()
	floor_mat.albedo_texture = planks()
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3.ONE * 0.25
	floor_mat.roughness = 0.6
	mesh_at(self, box(Vector3(ROOM.x, 0.1, ROOM.y)), floor_mat, Vector3(0, -0.05, 0), Basis.IDENTITY, Vector3.ONE, false)
	ground_body()
	# Four inward-facing walls: seen from outside they are culled, so the camera looks in.
	var h := 3.0
	var walls := [
		[Vector3(0, h / 2, -ROOM.y / 2), 0.0, ROOM.x], [Vector3(0, h / 2, ROOM.y / 2), PI, ROOM.x],
		[Vector3(-ROOM.x / 2, h / 2, 0), PI / 2, ROOM.y], [Vector3(ROOM.x / 2, h / 2, 0), -PI / 2, ROOM.y],
	]
	for w in walls:
		var q := QuadMesh.new()
		q.size = Vector2(w[2], h)
		var m := StandardMaterial3D.new()
		m.roughness = 0.95
		wall_mats.append(m)
		var mi := mesh_at(self, q, m, w[0], Basis(Vector3.UP, w[1]), Vector3.ONE, false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Skirting board.
		var rot := Basis(Vector3.UP, w[1])
		mesh_at(self, box(Vector3(w[2], 0.14, 0.04)), mat(Color(1, 1, 1)), (w[0] as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0.07, 0) + rot * Vector3(0, 0, 0.02), rot, Vector3.ONE, false)
		solid_box((w[0] as Vector3) + rot * Vector3(0, 0, -0.15), Vector3(w[2], h, 0.3), w[1])
	# Window on the back wall, door on the front wall.
	mesh_at(self, box(Vector3(2.2, 1.4, 0.05)), mat(Color(0.7, 0.88, 1.0), 0.1, "glass"), Vector3(2.0, 1.7, -ROOM.y / 2 + 0.03), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, box(Vector3(2.4, 0.12, 0.12)), mat(Color.WHITE), Vector3(2.0, 0.98, -ROOM.y / 2 + 0.06), Basis.IDENTITY, Vector3.ONE, false)
	var door := QuadMesh.new()
	door.size = Vector2(1.2, 2.1)
	mesh_at(self, door, mat(Color(0.75, 0.52, 0.38)), Vector3(0, 1.05, ROOM.y / 2 - 0.02), Basis(Vector3.UP, PI), Vector3.ONE, false)
	spots.append({"kind": "exit", "pos": Vector3(0, 0, ROOM.y / 2 - 0.8), "radius": 1.3, "label": "밖으로 나가기"})
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.7, 0)
	light.omni_range = 9.0
	light.light_energy = 0.35
	light.light_color = Color(1.0, 0.9, 0.8)
	add_child(light)
	build_grid()
	spawn = Vector3(0, 0, ROOM.y / 2 - 1.4)
	spawn_yaw = 0.0
	bounds = 30.0
	apply_colors()
	for f in save.furniture:
		var id := str(f.id)
		if not CATALOG.has(id):
			continue
		# Quarter turns on the grid (older saves could hold any spot).
		var rot := wrapf(snappedf(float(f.rot), PI / 2), 0.0, TAU)
		spawn_item(id, snap_pos(Vector3(float(f.x), 0, float(f.z)), id, rot), rot)


func ground_body() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(40, 1, 40)
	shape.shape = b
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	add_child(body)


static func planks() -> Texture2D:
	if textures.has("planks"):
		return textures["planks"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.frequency = 0.03
	for y in size:
		for x in size:
			var row := y / 32
			var grain := n.get_noise_2d(x * 0.15 + row * 50.0, y * 2.0) * 0.5 + 0.5
			var g := 0.85 + grain * 0.15 - (0.05 if row % 2 == 0 else 0.0)
			if y % 32 < 2 or (x + row * 97) % 256 < 2:
				g = 0.65
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	textures["planks"] = ImageTexture.create_from_image(img)
	return textures["planks"]


func apply_colors() -> void:
	for m in wall_mats:
		m.albedo_color = WALLS[save.wall % WALLS.size()]
	floor_mat.albedo_color = FLOORS[save.floor_style % FLOORS.size()]


# ----------------------------------------------------------- furniture ---

func spawn_item(id: String, pos: Vector3, rot: float) -> Node3D:
	var n := Node3D.new()
	n.set_meta("id", id)
	n.position = pos
	n.rotation.y = rot
	add_child(n)
	build_item(n, id)
	var info: Array = CATALOG.get(id, ["", 0, 0.0, Vector2.ONE])
	if not id in ["rug", "cushion"]:
		var body := StaticBody3D.new()
		body.set_meta("item", n)
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		var fp: Vector2 = info[3]
		b.size = Vector3(fp.x, 0.9, fp.y)
		shape.shape = b
		shape.position.y = 0.45
		body.add_child(shape)
		n.add_child(body)
	else:
		var area := StaticBody3D.new()
		area.collision_layer = 2
		area.set_meta("item", n)
		var shape := CollisionShape3D.new()
		var b := BoxShape3D.new()
		var fp: Vector2 = info[3]
		b.size = Vector3(fp.x, 0.1, fp.y)
		shape.shape = b
		area.add_child(shape)
		n.add_child(area)
	items.append(n)
	return n


func part(n: Node3D, mesh: Mesh, color: Color, pos: Vector3, size := Vector3.ONE, rot := Basis.IDENTITY) -> void:
	mesh_at(n, mesh, mat(color, 0.8), pos, rot, size)


func build_item(n: Node3D, id: String) -> void:
	var wood := Color(0.85, 0.62, 0.42)
	match id:
		"chair":
			part(n, box(Vector3(0.5, 0.08, 0.5)), wood, Vector3(0, 0.42, 0))
			part(n, box(Vector3(0.5, 0.55, 0.07)), wood, Vector3(0, 0.72, 0.22))
			for x in [-0.2, 0.2]:
				for z in [-0.2, 0.2]:
					part(n, cyl(0.03, 0.03, 0.42), wood.darkened(0.1), Vector3(x, 0.21, z))
			part(n, box(Vector3(0.44, 0.06, 0.44)), Color(1.0, 0.7, 0.75), Vector3(0, 0.48, 0))
		"table":
			part(n, box(Vector3(1.2, 0.08, 0.9)), wood, Vector3(0, 0.72, 0))
			for x in [-0.5, 0.5]:
				for z in [-0.35, 0.35]:
					part(n, cyl(0.04, 0.04, 0.72), wood.darkened(0.1), Vector3(x, 0.36, z))
			part(n, cyl(0.08, 0.06, 0.12), Color(1, 1, 1), Vector3(0.2, 0.82, 0))
			part(n, ball(0.08, 10), Color(1.0, 0.45, 0.5), Vector3(0.2, 0.95, 0))
		"sofa":
			var c := Color(0.55, 0.75, 0.95)
			part(n, box(Vector3(2.0, 0.4, 0.9)), c, Vector3(0, 0.2, 0))
			part(n, box(Vector3(2.0, 0.6, 0.25)), c, Vector3(0, 0.6, 0.33))
			for x in [-0.95, 0.95]:
				part(n, box(Vector3(0.22, 0.55, 0.9)), c.darkened(0.08), Vector3(x, 0.4, 0))
			for x in [-0.45, 0.45]:
				part(n, box(Vector3(0.85, 0.14, 0.7)), c.lightened(0.2), Vector3(x, 0.45, -0.05))
		"bed":
			part(n, box(Vector3(1.6, 0.35, 2.2)), wood, Vector3(0, 0.18, 0))
			part(n, box(Vector3(1.5, 0.2, 2.05)), Color(1, 1, 1), Vector3(0, 0.45, 0.02))
			part(n, box(Vector3(1.55, 0.12, 1.3)), Color(1.0, 0.75, 0.8), Vector3(0, 0.56, -0.35))
			part(n, box(Vector3(0.6, 0.15, 0.35)), Color(1, 1, 1), Vector3(0, 0.62, 0.78))
			part(n, box(Vector3(1.6, 0.9, 0.1)), wood.darkened(0.08), Vector3(0, 0.45, 1.1))
		"lamp":
			part(n, cyl(0.18, 0.2, 0.05), Color(0.95, 0.95, 0.95), Vector3(0, 0.03, 0))
			part(n, cyl(0.025, 0.025, 1.3), Color(0.9, 0.85, 0.7), Vector3(0, 0.65, 0))
			var shade := mat(Color(1.0, 0.92, 0.7), 0.6, "lampshade")
			shade.emission_enabled = true
			shade.emission = Color(1.0, 0.85, 0.55)
			shade.emission_energy_multiplier = 0.8
			mesh_at(n, cyl(0.16, 0.26, 0.3), shade, Vector3(0, 1.4, 0))
		"plant":
			part(n, cyl(0.22, 0.17, 0.35), Color(0.95, 0.6, 0.45), Vector3(0, 0.18, 0))
			for k in 6:
				var a := TAU * k / 6.0
				part(n, ball(0.16, 10), Color(0.45, 0.78, 0.45), Vector3(cos(a) * 0.12, 0.55 + (k % 2) * 0.12, sin(a) * 0.12), Vector3(1, 1.4, 1))
			part(n, ball(0.18, 10), Color(0.5, 0.82, 0.48), Vector3(0, 0.78, 0))
		"shelf":
			part(n, box(Vector3(1.4, 1.8, 0.4)), wood.lightened(0.1), Vector3(0, 0.9, 0))
			var colors := [Color(1, 0.5, 0.5), Color(0.5, 0.7, 1), Color(1, 0.85, 0.4), Color(0.6, 0.85, 0.6), Color(0.8, 0.6, 1)]
			for r in 3:
				part(n, box(Vector3(1.3, 0.04, 0.36)), wood, Vector3(0, 0.35 + r * 0.55, -0.03))
				for b in 6:
					part(n, box(Vector3(0.1, 0.36, 0.28)), colors[(b + r) % 5], Vector3(-0.5 + b * 0.18, 0.56 + r * 0.55, -0.05))
		"tv":
			part(n, box(Vector3(1.6, 0.5, 0.5)), Color(0.95, 0.95, 0.97), Vector3(0, 0.25, 0))
			part(n, box(Vector3(1.3, 0.75, 0.06)), Color(0.15, 0.15, 0.2), Vector3(0, 0.95, 0.05))
			var screen := mat(Color(0.5, 0.8, 1.0), 0.2, "screen")
			screen.emission_enabled = true
			screen.emission = Color(0.45, 0.7, 1.0)
			mesh_at(n, box(Vector3(1.2, 0.66, 0.02)), screen, Vector3(0, 0.95, 0.015))
		"rug":
			part(n, cyl(1.2, 1.2, 0.03, 40), Color(1.0, 0.82, 0.6), Vector3(0, 0.015, 0), Vector3(1, 1, 0.67))
			part(n, cyl(0.9, 0.9, 0.035, 40), Color(1.0, 0.7, 0.75), Vector3(0, 0.02, 0), Vector3(1, 1, 0.67))
		"bear":
			var fur := Color(0.78, 0.58, 0.4)
			part(n, ball(0.22, 14), fur, Vector3(0, 0.22, 0))
			part(n, ball(0.17, 14), fur, Vector3(0, 0.55, 0))
			for sx in [-1.0, 1.0]:
				part(n, ball(0.07, 10), fur, Vector3(0.13 * sx, 0.69, 0))
				part(n, ball(0.08, 10), fur, Vector3(0.2 * sx, 0.3, -0.05))
				part(n, ball(0.08, 10), fur, Vector3(0.12 * sx, 0.07, -0.12))
				part(n, ball(0.02, 6), Color(0.1, 0.08, 0.08), Vector3(0.06 * sx, 0.58, -0.155))
			part(n, ball(0.06, 10), fur.lightened(0.3), Vector3(0, 0.52, -0.14))
			part(n, ball(0.03, 8), Color(1.0, 0.5, 0.6), Vector3(0, 0.38, -0.2))
		"cushion":
			part(n, cyl(0.35, 0.35, 0.12, 24), Color(1.0, 0.75, 0.35), Vector3(0, 0.06, 0), Vector3(1, 1, 1))
		"bowl":
			part(n, cyl(0.25, 0.25, 0.5), Color(0.95, 0.95, 0.97), Vector3(0, 0.25, 0))
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(0.6, 0.85, 1.0, 0.45)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.roughness = 0.05
			mesh_at(n, ball(0.32, 16), glass, Vector3(0, 0.8, 0), Basis.IDENTITY, Vector3.ONE, false)
			part(n, ball(0.06, 8), Color(1.0, 0.55, 0.2), Vector3(0.08, 0.8, 0), Vector3(1.4, 1, 0.6))
			part(n, ball(0.05, 8), Color(1.0, 0.8, 0.2), Vector3(-0.1, 0.72, 0.05), Vector3(1.4, 1, 0.6))


func store() -> void:
	save.furniture = []
	for n in items:
		save.furniture.append({"id": n.get_meta("id"), "x": snappedf(n.position.x, 0.01), "z": snappedf(n.position.z, 0.01), "rot": snappedf(n.rotation.y, 0.001)})
	save.save()


const CELL := 0.5
const LIFT := 0.15
## Pieces that lie flat on the floor: others may stand on them.
const FLAT := ["rug"]


func build_grid() -> void:
	grid = MeshInstance3D.new()
	var p := PlaneMesh.new()
	p.size = ROOM
	grid.mesh = p
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 c = wp.xz / %.2f;
	vec2 g = abs(fract(c + 0.5) - 0.5) / (fwidth(c) * 1.6);
	ALBEDO = vec3(1.0, 0.98, 0.92);
	ALPHA = (1.0 - clamp(min(g.x, g.y), 0.0, 1.0)) * 0.75;
}
""" % CELL
	var m := ShaderMaterial.new()
	m.shader = sh
	grid.material_override = m
	grid.position.y = 0.012
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.visible = false
	add_child(grid)
	cells = MeshInstance3D.new()
	cells.mesh = PlaneMesh.new()
	cells.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cells.visible = false
	add_child(cells)
	cells_ok = cell_mat(Color(0.25, 0.85, 0.4, 0.7))
	cells_bad = cell_mat(Color(1.0, 0.25, 0.25, 0.7))


func cell_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = c
	# Drawn over the piece standing on it, so the whole footprint shows.
	m.no_depth_test = true
	m.render_priority = 10
	return m


func show_grid(on: bool) -> void:
	grid.visible = on
	update_cells()


## Size of a piece on the grid, in whole cells, for the turn `rot`.
func cell_size(id: String, rot: float) -> Vector2:
	var fp: Vector2 = CATALOG[id][3]
	var s := Vector2(ceilf(fp.x / CELL - 0.01), ceilf(fp.y / CELL - 0.01)) * CELL
	return Vector2(s.y, s.x) if posmod(roundi(rot / (PI / 2)), 2) == 1 else s


## The grid position nearest `p` for a piece, kept inside the room.
func snap_pos(p: Vector3, id: String, rot: float) -> Vector3:
	var s := cell_size(id, rot)
	var x0 := clampf(snappedf(p.x - s.x / 2, CELL), -ROOM.x / 2, ROOM.x / 2 - s.x)
	var z0 := clampf(snappedf(p.z - s.y / 2, CELL), -ROOM.y / 2, ROOM.y / 2 - s.y)
	return Vector3(x0 + s.x / 2, 0, z0 + s.y / 2)


func rect_at(id: String, pos: Vector3, rot: float) -> Rect2:
	var s := cell_size(id, rot)
	return Rect2(Vector2(pos.x - s.x / 2, pos.z - s.y / 2), s)


func rect_of(n: Node3D) -> Rect2:
	return rect_at(n.get_meta("id"), n.position, n.rotation.y)


## Whether a piece fits at `pos`: inside the room, and not on another piece
## (rugs lie flat, so anything may stand on them).
func fits(id: String, pos: Vector3, rot: float, ignore: Node3D = null) -> bool:
	var r := rect_at(id, pos, rot).grow(-0.01)
	if not Rect2(-ROOM / 2, ROOM).encloses(r):
		return false
	if id in FLAT:
		return true
	for o in items:
		if o != ignore and not o.get_meta("id") in FLAT and r.intersects(rect_of(o).grow(-0.01)):
			return false
	return true


## The free grid spot nearest `near`, or null when the room is full.
func free_spot(id: String, rot: float, near: Vector3, ignore: Node3D = null) -> Variant:
	var best: Variant = null
	var best_d := INF
	var s := cell_size(id, rot)
	for i in int(ROOM.x / CELL) + 1:
		for j in int(ROOM.y / CELL) + 1:
			var p := Vector3(-ROOM.x / 2 + i * CELL + s.x / 2, 0, -ROOM.y / 2 + j * CELL + s.y / 2)
			var d := Vector2(p.x - near.x, p.z - near.z).length()
			if d < best_d and fits(id, p, rot, ignore):
				best = p
				best_d = d
	return best


## The piece whose floor cells contain `p` (smallest first, so a cushion on a rug wins).
func item_on_floor(p: Vector3) -> Node3D:
	var best: Node3D = null
	for n in items:
		var r := rect_of(n)
		if r.has_point(Vector2(p.x, p.z)) and (best == null or r.get_area() < rect_of(best).get_area()):
			best = n
	return best


func update_cells() -> void:
	cells.visible = grid.visible and selected != null
	if not cells.visible:
		return
	var id: String = selected.get_meta("id")
	(cells.mesh as PlaneMesh).size = cell_size(id, selected.rotation.y)
	cells.position = Vector3(selected.position.x, 0.02, selected.position.z)
	var ok := drag_ok if dragging else true
	cells.material_override = cells_ok if ok else cells_bad


func place_new(id: String) -> Node3D:
	var spot: Variant = free_spot(id, 0.0, Vector3.ZERO)
	var n := spawn_item(id, spot if spot != null else snap_pos(Vector3.ZERO, id, 0.0), 0.0)
	select(n)
	store()
	return n


func select(n: Node3D) -> void:
	selected = n
	update_cells()


## Turns the selected piece a quarter turn; if it no longer fits it moves to the
## nearest free spot. Returns false (and leaves it) when there is no room.
func rotate_selected() -> bool:
	if selected == null:
		return false
	var id: String = selected.get_meta("id")
	var rot := fmod(selected.rotation.y + PI / 2, TAU)
	var pos := snap_pos(selected.position, id, rot)
	if not fits(id, pos, rot, selected):
		var spot: Variant = free_spot(id, rot, selected.position, selected)
		if spot == null:
			return false
		pos = spot
	selected.rotation.y = rot
	selected.position = pos
	update_cells()
	store()
	return true


func begin_drag() -> void:
	if selected == null:
		return
	dragging = true
	drag_from = selected.position
	drag_ok = true


## Moves the dragged piece over floor point `p` (snapped to the grid, lifted a
## little). Returns whether it could be put down there.
func drag_to(p: Vector3) -> bool:
	if not dragging:
		return false
	var id: String = selected.get_meta("id")
	var pos := snap_pos(p, id, selected.rotation.y)
	drag_ok = fits(id, pos, selected.rotation.y, selected)
	selected.position = pos + Vector3(0, LIFT, 0)
	update_cells()
	return drag_ok


## Puts the dragged piece down, or back where it was if the spot is blocked.
func end_drag() -> bool:
	if not dragging:
		return false
	dragging = false
	var ok := drag_ok
	if ok:
		selected.position.y = 0.0
		store()
	else:
		selected.position = drag_from
	drag_ok = true
	update_cells()
	return ok


func pack_selected() -> void:
	if selected == null:
		return
	var id: String = selected.get_meta("id")
	save.inventory[id] = int(save.inventory.get(id, 0)) + 1
	items.erase(selected)
	selected.queue_free()
	select(null)
	store()


## Seats offered by sittable furniture.
func furniture_seats() -> Array:
	var out := []
	for n in items:
		var info: Array = CATALOG[n.get_meta("id")]
		if float(info[2]) > 0.0:
			# Near the front edge, so the lower legs hang clear of the seat.
			var front := 0.0 if float(info[2]) < 0.3 else -(info[3] as Vector2).y * 0.5 + 0.03
			out.append({"pos": n.position + Basis(Vector3.UP, n.rotation.y) * Vector3(0, 0, front), "yaw": n.rotation.y,
				"height": info[2]})
	return out
