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
var marker: MeshInstance3D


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
	var arrow := mat(Color(1, 0.45, 0.6), 0.5, "sel")
	arrow.emission_enabled = true
	arrow.emission = Color(1, 0.35, 0.5)
	marker = mesh_at(self, World.cyl(0.22, 0.0, 0.4, 16), arrow, Vector3.ZERO, Basis(Vector3.RIGHT, PI), Vector3.ONE, false)
	marker.visible = false
	spawn = Vector3(0, 0, ROOM.y / 2 - 1.4)
	spawn_yaw = 0.0
	bounds = 30.0
	apply_colors()
	for f in save.furniture:
		spawn_item(str(f.id), Vector3(float(f.x), 0, float(f.z)), float(f.rot))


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


func _process(delta: float) -> void:
	if marker != null and marker.visible and selected != null:
		marker.position.y = 1.9 + sin(Time.get_ticks_msec() * 0.006) * 0.12
		marker.rotate_y(delta * 2.0)


func clamp_in_room(p: Vector3, id: String) -> Vector3:
	var fp: Vector2 = CATALOG[id][3]
	var r := maxf(fp.x, fp.y) * 0.5
	return Vector3(clampf(snappedf(p.x, 0.25), -ROOM.x / 2 + r, ROOM.x / 2 - r), 0, clampf(snappedf(p.z, 0.25), -ROOM.y / 2 + r, ROOM.y / 2 - r))


func place_new(id: String, near: Vector3, facing: float) -> Node3D:
	var p := near + Basis(Vector3.UP, facing) * Vector3(0, 0, -1.5)
	var n := spawn_item(id, clamp_in_room(p, id), snappedf(facing + PI, PI / 2))
	select(n)
	store()
	return n


func select(n: Node3D) -> void:
	selected = n
	marker.visible = n != null
	if n != null:
		marker.position = n.position + Vector3(0, 2.0, 0)


func rotate_selected() -> void:
	if selected != null:
		selected.rotation.y = fmod(selected.rotation.y + PI / 2, TAU)
		store()


func move_selected(near: Vector3, facing: float) -> void:
	if selected != null:
		selected.position = clamp_in_room(near + Basis(Vector3.UP, facing) * Vector3(0, 0, -1.5), selected.get_meta("id"))
		select(selected)
		store()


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
