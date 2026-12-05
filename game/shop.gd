class_name Shop
extends World
## Inside one of the village shops: a dollhouse room like the home (the wall
## nearest the camera disappears) with a shopkeeper and things to buy.
##   카페: drinks, and tables to sit at     옷가게: a mirror to change clothes
##   가구점: every furniture piece to buy  빵집, 꽃집, 잡화점: bread, flowers, balloons

const ROOM := Vector2(10.0, 8.0)
const H := 3.0
## Per shop (same order as Village.SHOPS): keeper's name, greeting, floor
## colour, what is sold at the counter ("" for none).
const INFO := [
	["모카", "어서 오세요! 시원한 음료 한 잔 어때요?", Color(0.75, 0.6, 0.48), "drink"],
	["리본", "어서 와요~ 거울 앞에서 옷을 갈아입어 봐요!", Color(1.0, 0.86, 0.88), ""],
	["나무", "어서 오세요! 마음에 드는 가구를 골라 봐요.", Color(0.8, 0.62, 0.45), ""],
	["크림", "갓 구운 빵 있어요! 따끈따끈해요~", Color(0.95, 0.85, 0.7), "bread"],
	["새싹", "꽃다발 하나 사서 친구한테 선물해 봐요!", Color(0.86, 0.94, 0.84), "flowers"],
	["방울", "어서 오세요~ 풍선도 있고, 주운 조개도 사요!", Color(0.88, 0.86, 0.98), "balloon"],
]

var index := 0
var title := ""
var keeper: Resident
var accent: Color
## Mannequins and furniture models, kept to look at in tests.
var displays: Array[Node3D] = []


func build_shop(i: int) -> void:
	index = i
	var s: Array = Village.SHOPS[i]
	title = s[0]
	accent = s[3]
	room(s[1], INFO[i][2])
	match i:
		0: build_cafe()
		1: build_clothes()
		2: build_furniture()
		3: build_bakery()
		4: build_florist()
		5: build_variety()
	var sign := label(title, Vector3(0, 2.55, -ROOM.y / 2 + 0.05), 72, Color.WHITE, accent.darkened(0.25))
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	var kind: String = INFO[i][3]
	if kind != "":
		var item: Array = Held.ITEMS[kind]
		spots.append({"kind": "buy", "pos": Vector3(0, 0, -1.9), "radius": 1.3, "data": kind,
			"label": "%s 사기 · 코인 %d" % [item[0], item[1]]})
	spawn = Vector3(0, 0, ROOM.y / 2 - 1.2)
	spawn_yaw = 0.0
	bounds = 30.0


## The shopkeeper, behind the counter (or at `at`), facing the door.
func add_keeper(at := Vector3(0, 0, -3.1)) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + index * 31
	keeper = Resident.new()
	add_child(keeper)
	keeper.setup(INFO[index][0], Avatar.random_look(rng))
	keeper.position = at
	keeper.yaw = PI
	keeper.rotation.y = PI
	keeper.running = false


func greet() -> void:
	if keeper != null:
		keeper.say(INFO[index][1])
		keeper.play_emote("wave")


# ---------------------------------------------------------------- room ---

func room(wall: Color, floor_c: Color) -> void:
	var outside := mat(Color(0.98, 0.82, 0.86), 1.0, "void")
	mesh_at(self, cyl(14, 14, 0.2, 48), outside, Vector3(0, -0.12, 0), Basis.IDENTITY, Vector3.ONE, false)
	var fl := StandardMaterial3D.new()
	fl.albedo_texture = Home.planks() if index != 1 and index != 4 else tiles_texture("shop_tiles", Color(1, 1, 1), floor_c.lightened(0.3), floor_c.darkened(0.1))
	fl.albedo_color = floor_c if index != 1 and index != 4 else Color.WHITE
	fl.uv1_triplanar = true
	fl.uv1_scale = Vector3.ONE * 0.25
	fl.roughness = 0.6
	mesh_at(self, box(Vector3(ROOM.x, 0.1, ROOM.y)), fl, Vector3(0, -0.05, 0), Basis.IDENTITY, Vector3.ONE, false)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(40, 1, 40)
	shape.shape = b
	shape.position = Vector3(0, -0.5, 0)
	body.add_child(shape)
	add_child(body)
	# Inward-facing walls: seen from outside they are culled, so the camera looks in.
	var walls := [
		[Vector3(0, H / 2, -ROOM.y / 2), 0.0, ROOM.x], [Vector3(0, H / 2, ROOM.y / 2), PI, ROOM.x],
		[Vector3(-ROOM.x / 2, H / 2, 0), PI / 2, ROOM.y], [Vector3(ROOM.x / 2, H / 2, 0), -PI / 2, ROOM.y],
	]
	var wm := mat(wall, 0.95)
	for w in walls:
		var q := QuadMesh.new()
		q.size = Vector2(w[2], H)
		var mi := mesh_at(self, q, wm, w[0], Basis(Vector3.UP, w[1]), Vector3.ONE, false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rot := Basis(Vector3.UP, w[1])
		mesh_at(self, box(Vector3(w[2], 0.14, 0.04)), mat(Color.WHITE), (w[0] as Vector3) * Vector3(1, 0, 1) + Vector3(0, 0.07, 0) + rot * Vector3(0, 0, 0.02), rot, Vector3.ONE, false)
		# A stripe of the shop's colour along the top (a one-sided quad, so it
		# disappears with its wall).
		var stripe := QuadMesh.new()
		stripe.size = Vector2(w[2], 0.25)
		mesh_at(self, stripe, mat(accent.lightened(0.2)), (w[0] as Vector3) * Vector3(1, 0, 1) + Vector3(0, H - 0.3, 0) + rot * Vector3(0, 0, 0.01), rot, Vector3.ONE, false)
		solid_box((w[0] as Vector3) + rot * Vector3(0, 0, -0.15), Vector3(w[2], H, 0.3), w[1])
	var door := QuadMesh.new()
	door.size = Vector2(1.2, 2.1)
	mesh_at(self, door, mat(Color(0.75, 0.52, 0.38)), Vector3(0, 1.05, ROOM.y / 2 - 0.02), Basis(Vector3.UP, PI), Vector3.ONE, false)
	spots.append({"kind": "exit", "pos": Vector3(0, 0, ROOM.y / 2 - 0.8), "radius": 1.3, "label": "밖으로 나가기"})
	var light := OmniLight3D.new()
	light.position = Vector3(0, 2.7, 0)
	light.omni_range = 9.0
	light.light_energy = 0.4
	light.light_color = Color(1.0, 0.92, 0.82)
	add_child(light)


func counter(width := 4.0, at := Vector3(0, 0, -2.6)) -> void:
	var wood := Color(0.82, 0.6, 0.42)
	mesh_at(self, box(Vector3(width, 0.7, 0.7)), mat(wood), at + Vector3(0, 0.35, 0))
	mesh_at(self, box(Vector3(width + 0.15, 0.08, 0.8)), mat(Color(0.98, 0.96, 0.92)), at + Vector3(0, 0.74, 0))
	mesh_at(self, box(Vector3(width, 0.22, 0.04)), mat(accent), at + Vector3(0, 0.45, 0.36))
	solid_box(at + Vector3(0, 0.4, 0), Vector3(width + 0.15, 0.8, 0.8))
	# A little till.
	mesh_at(self, box(Vector3(0.4, 0.25, 0.3)), mat(Color(0.95, 0.95, 0.97)), at + Vector3(width / 2 - 0.4, 0.9, 0))
	mesh_at(self, box(Vector3(0.3, 0.12, 0.03)), mat(Color(0.4, 0.75, 0.6)), at + Vector3(width / 2 - 0.4, 1.05, 0.13))


func wall_shelf(at: Vector3, width: float, rows: int, fill: Callable) -> void:
	var wood := Color(0.85, 0.66, 0.48)
	var tall := 0.06 + rows * 0.6
	# Open at the front: a back board and two sides.
	mesh_at(self, box(Vector3(width, tall, 0.05)), mat(wood.lightened(0.15)), at + Vector3(0, tall / 2, -0.2))
	for sx: float in [-1.0, 1.0]:
		mesh_at(self, box(Vector3(0.06, tall, 0.45)), mat(wood.lightened(0.1)), at + Vector3(sx * (width / 2 - 0.03), tall / 2, 0))
	mesh_at(self, box(Vector3(width, 0.06, 0.45)), mat(wood.lightened(0.1)), at + Vector3(0, tall - 0.03, 0))
	for r in rows:
		mesh_at(self, box(Vector3(width - 0.1, 0.05, 0.4)), mat(wood), at + Vector3(0, 0.35 + r * 0.6, 0.03))
		fill.call(at + Vector3(0, 0.38 + r * 0.6, 0.05), r)
	solid_box(at + Vector3(0, rows * 0.3, 0), Vector3(width, rows * 0.6 + 0.06, 0.45))


func table_set(at: Vector3, chairs: int) -> void:
	var white := Color(0.98, 0.97, 0.95)
	mesh_at(self, cyl(0.5, 0.5, 0.05, 20), mat(white), at + Vector3(0, 0.74, 0))
	mesh_at(self, cyl(0.04, 0.04, 0.72, 8), mat(Color(0.4, 0.4, 0.45)), at + Vector3(0, 0.36, 0))
	mesh_at(self, cyl(0.25, 0.25, 0.03, 16), mat(Color(0.4, 0.4, 0.45)), at + Vector3(0, 0.015, 0))
	mesh_at(self, cyl(0.06, 0.05, 0.12, 10), mat(Color.WHITE), at + Vector3(0.15, 0.82, 0.05))
	mesh_at(self, ball(0.05, 8), mat(Color(1, 0.55, 0.6)), at + Vector3(0.15, 0.92, 0.05))
	solid_cyl(at, 0.5, 0.78)
	for k in chairs:
		# Either side of the table (rows of tables sit close front to back).
		var a := TAU * k / chairs
		var p := at + Vector3(cos(a), 0, sin(a)) * 0.95
		# The chair faces the table.
		var yaw := atan2(cos(a), sin(a))
		var n := Node3D.new()
		n.position = p
		n.rotation.y = yaw
		add_child(n)
		var wood := Color(0.82, 0.6, 0.42)
		mesh_at(n, box(Vector3(0.45, 0.07, 0.45)), mat(wood), Vector3(0, 0.42, 0))
		mesh_at(n, box(Vector3(0.45, 0.5, 0.06)), mat(wood), Vector3(0, 0.7, 0.2))
		mesh_at(n, box(Vector3(0.4, 0.05, 0.4)), mat(accent.lightened(0.4)), Vector3(0, 0.47, 0))
		for x: float in [-0.18, 0.18]:
			for z: float in [-0.18, 0.18]:
				mesh_at(n, cyl(0.025, 0.025, 0.42, 6), mat(wood.darkened(0.15)), Vector3(x, 0.21, z))
		seats.append({"pos": p, "yaw": yaw, "height": 0.45})


func pendant(at: Vector3, c: Color) -> void:
	mesh_at(self, cyl(0.01, 0.01, H - at.y, 4), mat(Color(0.3, 0.3, 0.3)), Vector3(at.x, (H + at.y) / 2, at.z), Basis.IDENTITY, Vector3.ONE, false)
	var shade := mat(c, 0.5, "pendant" + c.to_html())
	shade.emission_enabled = true
	shade.emission = c
	shade.emission_energy_multiplier = 0.5
	mesh_at(self, cyl(0.06, 0.25, 0.22, 16), shade, at, Basis.IDENTITY, Vector3.ONE, false)


func plant(at: Vector3) -> void:
	mesh_at(self, cyl(0.22, 0.17, 0.4, 12), mat(Color(0.95, 0.6, 0.45)), at + Vector3(0, 0.2, 0))
	for k in 6:
		var a := TAU * k / 6.0
		mesh_at(self, ball(0.18, 10), mat(Color(0.45, 0.78, 0.45)), at + Vector3(cos(a) * 0.14, 0.62 + (k % 2) * 0.14, sin(a) * 0.14), Basis.IDENTITY, Vector3(1, 1.4, 1))
	solid_cyl(at, 0.25, 1.0)


# ---------------------------------------------------------------- cafe ---

func build_cafe() -> void:
	counter()
	add_keeper()
	# Coffee machine and cups on the counter.
	var top := Vector3(0, 0.78, -2.6)
	mesh_at(self, box(Vector3(0.6, 0.55, 0.45)), mat(Color(0.75, 0.78, 0.82), 0.3), top + Vector3(-1.2, 0.28, -0.05))
	mesh_at(self, box(Vector3(0.45, 0.1, 0.2)), mat(Color(0.3, 0.3, 0.35)), top + Vector3(-1.2, 0.35, 0.22))
	for k in 4:
		mesh_at(self, cyl(0.07, 0.055, 0.15, 10), mat(Color.WHITE), top + Vector3(-0.3 + k * 0.2, 0.08, 0.1))
	# Menu board on the back wall.
	mesh_at(self, box(Vector3(3.0, 1.2, 0.05)), mat(Color(0.25, 0.3, 0.3)), Vector3(-2.6, 1.85, -ROOM.y / 2 + 0.05))
	var menu := label("오늘의 음료\n딸기 라떼 · 레몬에이드\n구름 소다", Vector3(-2.6, 1.85, -ROOM.y / 2 + 0.1), 34, Color.WHITE, Color(0.25, 0.3, 0.3))
	menu.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	for p: Vector3 in [Vector3(-2.8, 0, 0.6), Vector3(2.8, 0, 0.6), Vector3(-2.8, 0, 2.6), Vector3(2.8, 0, 2.6)]:
		table_set(p, 2)
		pendant(p + Vector3(0, 2.1, 0), Color(1.0, 0.85, 0.55))
	plant(Vector3(4.4, 0, -3.4))
	plant(Vector3(-4.4, 0, 3.4))
	# The part-time job: work behind the counter for a minute.
	spots.append({"kind": "job", "pos": Vector3(2.7, 0, -2.3), "radius": 1.0, "label": "아르바이트 하기"})
	var help := label("아르바이트 구해요!", Vector3(2.7, 1.5, -2.55), 30, Color.WHITE, accent.darkened(0.3))
	help.billboard = BaseMaterial3D.BILLBOARD_DISABLED


# ------------------------------------------------------------- clothes ---

func build_clothes() -> void:
	counter(2.6, Vector3(2.6, 0, -2.8))
	add_keeper(Vector3(2.6, 0, -3.4))
	# Racks of tops.
	var cols := [Color(1, 0.5, 0.6), Color(0.5, 0.7, 1), Color(1, 0.85, 0.35), Color(0.55, 0.85, 0.6), Color(0.85, 0.6, 1), Color(1, 0.65, 0.4), Color(1, 1, 1)]
	for r in 2:
		var z := 0.4 + r * 1.9
		var x0 := 2.0
		for sx: float in [-0.9, 0.9]:
			mesh_at(self, cyl(0.03, 0.03, 1.6, 6), mat(Color(0.75, 0.75, 0.8), 0.3), Vector3(x0 + sx, 0.8, z))
		mesh_at(self, cyl(0.025, 0.025, 1.9, 6), mat(Color(0.75, 0.75, 0.8), 0.3), Vector3(x0, 1.55, z), Basis(Vector3.BACK, PI / 2))
		for k in 7:
			var x := x0 - 0.75 + k * 0.25
			var c: Color = cols[(k + r * 3) % cols.size()]
			mesh_at(self, box(Vector3(0.08, 0.6, 0.5)), mat(c), Vector3(x, 1.18, z))
			mesh_at(self, box(Vector3(0.07, 0.2, 0.75)), mat(c), Vector3(x, 1.38, z))
		solid_box(Vector3(x0, 0.8, z), Vector3(2.0, 1.6, 0.7))
	# Two mannequins dressed up, on round stands.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for p: Vector3 in [Vector3(-1.6, 0, -2.6), Vector3(-3.4, 0, -2.6)]:
		mesh_at(self, cyl(0.45, 0.5, 0.2, 20), mat(Color(1, 1, 1)), p + Vector3(0, 0.1, 0))
		var a := Avatar.new()
		add_child(a)
		a.position = p + Vector3(0, 0.2, 0)
		a.rotation.y = PI
		a.apply_look(Avatar.random_look(rng))
		a.emote = "wave" if p.x > -2.0 else ""
		displays.append(a)
		solid_cyl(p, 0.5, 1.4)
	# The mirror on the left wall.
	var mx := -ROOM.x / 2 + 0.08
	mesh_at(self, box(Vector3(0.08, 2.2, 1.3)), mat(accent), Vector3(mx, 1.2, 1.0))
	var glass := mat(Color(0.85, 0.93, 1.0), 0.05, "mirror")
	glass.emission_enabled = true
	glass.emission = Color(0.55, 0.65, 0.75)
	mesh_at(self, box(Vector3(0.05, 2.0, 1.1)), glass, Vector3(mx + 0.04, 1.2, 1.0))
	var l := label("거울", Vector3(mx + 0.1, 2.5, 1.0), 40, Color.WHITE, accent.darkened(0.3))
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation.y = PI / 2
	spots.append({"kind": "dress", "pos": Vector3(mx + 1.0, 0, 1.0), "radius": 1.2, "label": "옷 갈아입기"})
	plant(Vector3(4.4, 0, 3.3))


# ----------------------------------------------------------- furniture ---

func build_furniture() -> void:
	add_keeper(Vector3(4.4, 0, -0.5))
	keeper.yaw = PI / 2
	keeper.rotation.y = keeper.yaw
	var rows := [["shelf", "bed", "sofa", "tv"], ["table", "chair", "lamp", "plant"], ["rug", "bear", "cushion", "bowl"]]
	var maker := Home.new()
	for r in rows.size():
		for c in 4:
			var id: String = rows[r][c]
			var info: Array = Home.CATALOG[id]
			var fp: Vector2 = info[3]
			var p := Vector3(-3.0 + c * 2.0, 0, -2.5 + r * 2.0)
			var stand := Vector2(minf(fp.x * 0.8 + 0.3, 2.0), minf(fp.y * 0.8 + 0.3, 1.8))
			mesh_at(self, box(Vector3(stand.x, 0.08, stand.y)), mat(Color(1, 1, 1)), p + Vector3(0, 0.04, 0))
			var n := Node3D.new()
			n.position = p + Vector3(0, 0.08, 0)
			n.scale = Vector3.ONE * 0.8
			# Shown facing the door.
			n.rotation.y = PI
			add_child(n)
			maker.build_item(n, id)
			n.set_meta("id", id)
			displays.append(n)
			# A price tag at the front of the stand.
			var tag := label("%s · 코인 %d" % [info[0], info[1]], p + Vector3(0, 0.2, stand.y / 2 + 0.05), 28, Color.WHITE, Color(0.5, 0.35, 0.25))
			tag.visibility_range_end = 9.0
			if id != "rug":
				solid_box(p + Vector3(0, 0.45, 0), Vector3(stand.x - 0.2, 0.9, stand.y - 0.2))
			spots.append({"kind": "furniture", "pos": p + Vector3(0, 0, stand.y / 2 + 0.25), "radius": 0.9, "data": id,
				"label": "%s 사기 · 코인 %d" % [info[0], info[1]]})
	maker.free()


# -------------------------------------------------------------- bakery ---

func build_bakery() -> void:
	counter()
	add_keeper()
	var crust := [Color(0.85, 0.58, 0.3), Color(0.92, 0.72, 0.42), Color(0.7, 0.45, 0.25)]
	# Glass display case in front of the counter's left.
	var bread := func(at: Vector3, k: int) -> void:
		mesh_at(self, ball(0.11, 10), mat(crust[k % 3]), at + Vector3(0, 0.07, 0), Basis.IDENTITY, Vector3(1.4, 0.8, 1.0))
	wall_shelf(Vector3(-2.8, 0, -ROOM.y / 2 + 0.3), 3.0, 3, func(at: Vector3, r: int):
		for k in 6:
			mesh_at(self, cyl(0.2, 0.15, 0.12, 12), mat(Color(0.8, 0.6, 0.4)), at + Vector3(-1.2 + k * 0.48, 0.06, 0))
			bread.call(at + Vector3(-1.2 + k * 0.48, 0.06, 0), k + r))
	wall_shelf(Vector3(2.8, 0, -ROOM.y / 2 + 0.3), 3.0, 3, func(at: Vector3, r: int):
		for k in 7:
			bread.call(at + Vector3(-1.25 + k * 0.42, 0, 0), k * 2 + r))
	# A big round loaf and a cake on the counter.
	var top := Vector3(0, 0.78, -2.6)
	mesh_at(self, cyl(0.35, 0.35, 0.25, 20), mat(Color(1, 0.95, 0.95)), top + Vector3(-1.2, 0.13, 0))
	mesh_at(self, cyl(0.36, 0.36, 0.06, 20), mat(Color(1, 0.6, 0.7)), top + Vector3(-1.2, 0.27, 0))
	for k in 6:
		var a := TAU * k / 6.0
		mesh_at(self, ball(0.04, 8), mat(Color(0.9, 0.2, 0.3)), top + Vector3(-1.2 + cos(a) * 0.25, 0.32, sin(a) * 0.25))
	# Display tables of bread in the room.
	for p: Vector3 in [Vector3(-2.6, 0, 1.0), Vector3(2.6, 0, 1.0)]:
		mesh_at(self, box(Vector3(1.8, 0.8, 1.0)), mat(Color(0.85, 0.66, 0.48)), p + Vector3(0, 0.4, 0))
		mesh_at(self, box(Vector3(1.9, 0.06, 1.1)), mat(Color(1, 0.97, 0.9)), p + Vector3(0, 0.82, 0))
		for k in 8:
			bread.call(p + Vector3(-0.6 + (k % 4) * 0.4, 0.85, -0.22 + (k / 4) * 0.44), k)
		solid_box(p + Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 1.1))
	# The oven.
	mesh_at(self, box(Vector3(1.2, 1.6, 0.8)), mat(Color(0.85, 0.5, 0.4)), Vector3(4.3, 0.8, -1.0))
	var glow := mat(Color(1, 0.6, 0.3), 0.5, "oven")
	glow.emission_enabled = true
	glow.emission = Color(1, 0.5, 0.2)
	mesh_at(self, box(Vector3(0.05, 0.5, 0.6)), glow, Vector3(3.68, 0.8, -1.0))
	solid_box(Vector3(4.3, 0.8, -1.0), Vector3(1.2, 1.6, 0.8))


# ------------------------------------------------------------- florist ---

func build_florist() -> void:
	counter()
	add_keeper()
	var cols := [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(1, 1, 1), Color(0.8, 0.55, 1), Color(1, 0.6, 0.4), Color(1, 0.7, 0.85)]
	var bucket := func(at: Vector3, c: Color) -> void:
		mesh_at(self, cyl(0.22, 0.18, 0.35, 12), mat(Color(0.7, 0.75, 0.8), 0.3), at + Vector3(0, 0.18, 0))
		for k in 7:
			var a := TAU * k / 7.0
			mesh_at(self, cyl(0.012, 0.012, 0.4, 4), mat(Color(0.35, 0.65, 0.35)), at + Vector3(cos(a) * 0.1, 0.5, sin(a) * 0.1))
			mesh_at(self, ball(0.08, 8), mat(c), at + Vector3(cos(a) * 0.12, 0.72 + (k % 2) * 0.06, sin(a) * 0.12))
	# Tiered stands of buckets along both side walls.
	for side: float in [-1.0, 1.0]:
		var x := side * (ROOM.x / 2 - 0.7)
		for k in 5:
			var z := -2.6 + k * 1.1
			mesh_at(self, box(Vector3(0.9, 0.3, 0.9)), mat(Color(0.85, 0.66, 0.48)), Vector3(x, 0.15, z))
			bucket.call(Vector3(x, 0.3, z), cols[(k + (2 if side > 0 else 0)) % cols.size()])
		solid_box(Vector3(x, 0.5, -0.4), Vector3(1.0, 1.0, 5.6))
	# A flower arch over the middle of the shop.
	for k in 13:
		var a := PI * k / 12.0
		var p := Vector3(cos(a) * 1.6, 0.4 + sin(a) * 2.0, 0.6)
		mesh_at(self, ball(0.16, 8), mat(Color(0.45, 0.75, 0.45)), p)
		mesh_at(self, ball(0.1, 8), mat(cols[k % cols.size()]), p + Vector3(0, 0.05, 0.12))
	for sx: float in [-1.6, 1.6]:
		solid_cyl(Vector3(sx, 0, 0.6), 0.2, 2.0)
	# Wrapped bouquets on the counter.
	for k in 3:
		var at := Vector3(-1.4 + k * 0.45, 0.78, -2.6)
		mesh_at(self, cyl(0.12, 0.03, 0.28, 10), mat(Color(1, 0.85, 0.88)), at + Vector3(0, 0.14, 0))
		mesh_at(self, ball(0.12, 10), mat(cols[k]), at + Vector3(0, 0.32, 0))


# ------------------------------------------------------------- variety ---

func build_variety() -> void:
	counter()
	add_keeper()
	var cols := [Color(1, 0.5, 0.55), Color(0.45, 0.7, 1), Color(1, 0.85, 0.3), Color(0.55, 0.85, 0.6), Color(0.8, 0.6, 1), Color(1, 0.65, 0.4)]
	var goods := func(at: Vector3, r: int) -> void:
		for k in 8:
			var c: Color = cols[(k + r * 2) % cols.size()]
			if (k + r) % 3 == 0:
				mesh_at(self, cyl(0.08, 0.08, 0.22, 10), mat(c), at + Vector3(-1.05 + k * 0.3, 0.11, 0))
			elif (k + r) % 3 == 1:
				mesh_at(self, box(Vector3(0.22, 0.26, 0.2)), mat(c), at + Vector3(-1.05 + k * 0.3, 0.13, 0))
			else:
				mesh_at(self, ball(0.11, 10), mat(c), at + Vector3(-1.05 + k * 0.3, 0.11, 0))
	# Shelves along the side walls and in an aisle.
	for side: float in [-1.0, 1.0]:
		wall_shelf(Vector3(side * 3.6, 0, -ROOM.y / 2 + 0.3), 2.4, 3, goods)
	for x: float in [-2.0, 2.0]:
		wall_shelf(Vector3(x, 0, 0.8), 2.6, 2, goods)
	# Where shells and clovers you picked up are bought.
	spots.append({"kind": "sell", "pos": Vector3(-1.5, 0, -1.9), "radius": 0.9, "label": "주운 것 팔기"})
	var sign := label("조개·클로버 삽니다", Vector3(-1.5, 1.25, -2.25), 30, Color.WHITE, accent.darkened(0.3))
	sign.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	# A bunch of balloons tied to the counter.
	for k in 7:
		var a := TAU * k / 7.0
		var p := Vector3(1.6 + cos(a) * 0.3, 2.3 + (k % 3) * 0.18, -2.6 + sin(a) * 0.3)
		var m := StandardMaterial3D.new()
		m.albedo_color = Held.BALLOON_COLORS[k % Held.BALLOON_COLORS.size()]
		m.roughness = 0.2
		m.metallic_specular = 0.8
		mesh_at(self, ball(0.24, 14), m, p, Basis.IDENTITY, Vector3(1, 1.18, 1))
		var d := Vector3(1.6, 0.8, -2.6) - p
		mesh_at(self, cyl(0.005, 0.005, d.length(), 4), mat(Color.WHITE), (p + Vector3(1.6, 0.8, -2.6)) / 2,
			Basis.looking_at(d.normalized(), Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2), Vector3.ONE, false)
