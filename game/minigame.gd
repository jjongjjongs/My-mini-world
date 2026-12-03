class_name Minigame
extends World
## The two minigames reached through the plaza portals.
## coin: grab as many coins as you can in 45 seconds on a floating meadow.
## jump: hop up a spiral of cloud platforms to the star at the top.

signal finished(kind: String, coins: int, message: String)

const COIN_TIME := 45.0

var kind := ""
var time_left := 0.0
var elapsed := 0.0
var score := 0
var coins: Array[Node3D] = []
var rng := RandomNumberGenerator.new()
var player: Resident
var checkpoint := Vector3.ZERO
var checkpoints: Array[Vector3] = []
var goal := Vector3.ZERO
var running := false
var coin_mat: StandardMaterial3D
var platforms: Array[Node3D] = []


func build_game(k: String, p: Resident) -> void:
	kind = k
	player = p
	rng.randomize()
	coin_mat = mat(Color(1.0, 0.8, 0.2), 0.25, "coin")
	coin_mat.metallic = 0.6
	coin_mat.emission_enabled = true
	coin_mat.emission = Color(0.6, 0.4, 0.0)
	coin_mat.emission_energy_multiplier = 0.4
	add_clouds(rng, 14, 60.0, -6.0)
	if kind == "coin":
		build_coin()
	else:
		build_jump()


func build_coin() -> void:
	var grass := textured(noise_texture("grass2", Color(0.45, 0.74, 0.36), 0.14, 0.05), 0.2, "grass2")
	mesh_at(self, cyl(13, 9, 3.0, 48), mat(Color(0.86, 0.72, 0.55)), Vector3(0, -1.5, 0), Basis.IDENTITY, Vector3.ONE, false)
	mesh_at(self, cyl(13, 13, 0.04, 48), grass, Vector3(0, 0.0, 0), Basis.IDENTITY, Vector3.ONE, false)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = 13.0
	c.height = 1.0
	shape.shape = c
	shape.position.y = -0.5
	body.add_child(shape)
	add_child(body)
	bounds = 12.6
	for k in 6:
		var a := TAU * k / 6.0 + 0.3
		tree(Vector3(cos(a), 0, sin(a)) * 9.5, rng)
	for k in 4:
		var a := TAU * k / 4.0
		var pad := mesh_at(self, cyl(1.0, 1.0, 0.5, 24), mat(Color(1.0, 0.6, 0.7), 0.5), Vector3(cos(a), 0, sin(a)) * 5.0 + Vector3(0, 0.25, 0))
		pad.name = "pad"
		solid_cyl(Vector3(cos(a), 0, sin(a)) * 5.0, 1.0, 0.5)
	spawn = Vector3(0, 0.2, 0)
	time_left = COIN_TIME
	for k in 14:
		spawn_coin()
	running = true


func spawn_coin() -> void:
	var a := rng.randf() * TAU
	var r := sqrt(rng.randf()) * 11.5
	var p := Vector3(cos(a) * r, 0.7, sin(a) * r)
	for k in 4:
		var pad := Vector3(cos(TAU * k / 4.0), 0, sin(TAU * k / 4.0)) * 5.0
		if Vector2(p.x - pad.x, p.z - pad.z).length() < 1.1:
			p.y = 1.3
	var big := rng.randf() < 0.1
	var c := mesh_at(self, cyl(0.28, 0.28, 0.07, 20), coin_mat, p, Basis(Vector3.RIGHT, PI / 2), Vector3.ONE * (1.5 if big else 1.0))
	c.set_meta("value", 5 if big else 1)
	coins.append(c)


func build_jump() -> void:
	# A spiral of cloud platforms rising around a central pillar.
	var start := Vector3(0, 0, 6)
	add_platform(start, 3.0, Color(1, 1, 1))
	spawn = start + Vector3(0, 0.3, 0)
	var colors := [Color(1.0, 0.8, 0.85), Color(0.8, 0.9, 1.0), Color(1.0, 0.95, 0.75), Color(0.85, 1.0, 0.85)]
	var count := 26
	for k in range(1, count + 1):
		var a := k * 0.55
		var r := 6.0 + sin(k * 0.7) * 0.8
		var p := Vector3(sin(a) * r, k * 0.85, cos(a) * r)
		var size := 1.25 if k % 5 != 0 else 1.9
		add_platform(p, size, colors[k % colors.size()])
		if k % 7 == 0:
			checkpoints.append(p + Vector3(0, 0.3, 0))
			var flag := mesh_at(self, cyl(0.04, 0.04, 1.4), mat(Color(0.9, 0.9, 0.9)), p + Vector3(0.0, 0.85, 0.0))
			flag.name = "flag"
			mesh_at(self, box(Vector3(0.5, 0.32, 0.03)), mat(Color(1.0, 0.45, 0.5)), p + Vector3(0.25, 1.35, 0.0))
		if k == count:
			goal = p + Vector3(0, 1.2, 0)
	mesh_at(self, cyl(1.2, 1.6, count * 0.85, 24), mat(Color(0.95, 0.9, 1.0)), Vector3(0, count * 0.85 / 2.0 - 1.0, 0))
	solid_cyl(Vector3(0, -1.0, 0), 1.25, count * 0.85)
	var star := mat(Color(1.0, 0.85, 0.3), 0.3, "star")
	star.emission_enabled = true
	star.emission = Color(1.0, 0.7, 0.2)
	var s := mesh_at(self, ball(0.45, 16), star, goal)
	s.name = "goal"
	label("골인!", goal + Vector3(0, 1.0, 0), 60, Color.WHITE, Color(0.8, 0.5, 0.1))
	checkpoint = spawn
	bounds = 60.0
	elapsed = 0.0
	running = true


func add_platform(p: Vector3, radius: float, color: Color) -> void:
	var cloud := mat(color, 0.95)
	mesh_at(self, cyl(radius, radius * 0.8, 0.5, 24), cloud, p + Vector3(0, -0.25, 0))
	for k in 5:
		var a := TAU * k / 5.0
		mesh_at(self, ball(radius * 0.35, 10), cloud, p + Vector3(cos(a) * radius * 0.8, -0.3, sin(a) * radius * 0.8), Basis.IDENTITY, Vector3.ONE, false)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = 0.5
	shape.shape = c
	body.position = p + Vector3(0, -0.25, 0)
	body.add_child(shape)
	add_child(body)


func _process(delta: float) -> void:
	for c in coins:
		c.rotate_y(delta * 3.0)
	var g := get_node_or_null("goal") as Node3D
	if g != null:
		g.rotate_y(delta * 2.0)
	if not running or player == null:
		return
	if kind == "coin":
		time_left -= delta
		var pp := player.global_position + Vector3(0, 0.5, 0)
		for c in coins.duplicate():
			if c.global_position.distance_to(pp) < 0.85:
				score += int(c.get_meta("value"))
				coins.erase(c)
				c.queue_free()
				spawn_coin()
		if time_left <= 0.0:
			running = false
			finished.emit(kind, score, "코인 %d개 획득!" % score)
	else:
		elapsed += delta
		for cp in checkpoints:
			if player.global_position.distance_to(cp) < 1.4 and cp.y > checkpoint.y:
				checkpoint = cp
				get_tree().call_group("hud", "toast", "체크포인트!", 1.5)
		if player.global_position.y < -4.0:
			player.global_position = checkpoint
			player.velocity = Vector3.ZERO
		if player.global_position.distance_to(goal) < 1.3:
			running = false
			var reward := 30 + maxi(0, 40 - int(elapsed / 3.0))
			finished.emit(kind, reward, "골인! %d초 · 코인 %d개" % [int(elapsed), reward])


func status() -> String:
	if not running:
		return ""
	if kind == "coin":
		return "남은 시간 %d · 코인 %d" % [ceili(time_left), score]
	return "%.1f초 · 높이 %dm" % [elapsed, int(maxf(0.0, player.global_position.y))]
