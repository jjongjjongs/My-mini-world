class_name Fishing
extends Node3D
## Fishing at the lake: cast, wait for a bite, then pull in time.
## The float bobs on the water while waiting; when a fish bites it dips and
## there is a moment to pull. Owned by main, which routes the action button.

signal caught(fish: Array)
signal missed(text: String)

## [name, colour, coins, how common]
const FISH := [
	["송사리", Color(0.75, 0.8, 0.85), 3, 30],
	["붕어", Color(0.7, 0.62, 0.4), 5, 30],
	["잉어", Color(0.85, 0.55, 0.35), 8, 18],
	["메기", Color(0.45, 0.42, 0.4), 12, 10],
	["금붕어", Color(1.0, 0.45, 0.25), 15, 8],
	["황금 잉어", Color(1.0, 0.82, 0.2), 40, 4],
]
const BITE_WINDOW := 1.3

var state := ""             # "", "wait", "bite"
var timer := 0.0
var player: Resident
var bobber: Node3D
var bobber_at := Vector3.ZERO
var line: MeshInstance3D
var rod: Node3D
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()


## Whether a Korean word ends in a vowel (picks 를 over 을).
static func ends_in_vowel(word: String) -> bool:
	var code := word.unicode_at(word.length() - 1)
	return code < 0xAC00 or code > 0xD7A3 or (code - 0xAC00) % 28 == 0


func active() -> bool:
	return state != ""


## Starts fishing from a spot: {pos, data: {yaw, bobber}}.
func start(who: Resident, spot: Dictionary) -> void:
	stop()
	player = who
	player.stand_up()
	player.global_position = spot.pos
	player.velocity = Vector3.ZERO
	player.yaw = spot.data.yaw
	player.rotation.y = player.yaw
	bobber_at = spot.data.bobber
	build_gear()
	state = "wait"
	timer = rng.randf_range(2.5, 6.0)


func build_gear() -> void:
	var wood := World.mat(Color(0.55, 0.38, 0.25))
	rod = Node3D.new()
	player.add_child(rod)
	rod.position = Vector3(0.22, 0.55, -0.1)
	# Held out over the water, in front.
	rod.rotation = Vector3(-0.9, 0, 0)
	var stick := MeshInstance3D.new()
	stick.mesh = World.cyl(0.015, 0.03, 1.6, 6)
	stick.material_override = wood
	stick.position.y = 0.8
	rod.add_child(stick)
	bobber = Node3D.new()
	add_child(bobber)
	var top := MeshInstance3D.new()
	top.mesh = World.ball(0.09, 10)
	top.material_override = World.mat(Color(1, 0.3, 0.35), 0.4)
	top.position.y = 0.05
	bobber.add_child(top)
	var bottom := MeshInstance3D.new()
	bottom.mesh = World.ball(0.09, 10)
	bottom.material_override = World.mat(Color.WHITE, 0.4)
	bottom.scale = Vector3(1, 0.6, 1)
	bobber.add_child(bottom)
	bobber.global_position = bobber_at
	line = MeshInstance3D.new()
	line.mesh = World.cyl(0.006, 0.006, 1.0, 4)
	line.material_override = World.mat(Color(0.95, 0.95, 0.95), 0.5)
	add_child(line)


func tip() -> Vector3:
	return rod.global_transform * Vector3(0, 1.6, 0)


func _process(delta: float) -> void:
	if state == "":
		return
	if not is_instance_valid(player):
		stop()
		return
	timer -= delta
	var t := Time.get_ticks_msec() * 0.001
	if state == "wait":
		bobber.global_position = bobber_at + Vector3(0, sin(t * 2.5) * 0.03, 0)
		if timer <= 0.0:
			state = "bite"
			timer = BITE_WINDOW
			player.say("!")
	elif state == "bite":
		bobber.global_position = bobber_at + Vector3(0, -0.12 + sin(t * 30.0) * 0.04, 0)
		if timer <= 0.0:
			stop()
			missed.emit("앗, 물고기가 도망갔어요…")
			return
	# The line from the rod tip to the float.
	var a := tip()
	var b := bobber.global_position + Vector3(0, 0.1, 0)
	var d := b - a
	line.global_position = (a + b) / 2
	line.global_basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, d.length(), 1))


## The action button: pull. Too early scares the fish away.
func press() -> void:
	match state:
		"wait":
			stop()
			missed.emit("너무 일찍 당겼어요. 찌가 쏙 들어가면 당겨요!")
		"bite":
			var fish := pick()
			stop()
			caught.emit(fish)


func pick() -> Array:
	var total := 0
	for f in FISH:
		total += int(f[3])
	var roll := rng.randi_range(1, total)
	for f in FISH:
		roll -= int(f[3])
		if roll <= 0:
			return f
	return FISH[0]


func stop() -> void:
	state = ""
	for n in [rod, bobber, line]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	rod = null
	bobber = null
	line = null


## A little fish held up over someone's head for a moment.
static func show_fish(who: Node3D, fish: Array) -> void:
	var n := Node3D.new()
	who.add_child(n)
	n.position = Vector3(0, 1.75, 0)
	var c: Color = fish[1]
	var body := MeshInstance3D.new()
	body.mesh = World.ball(0.2, 12)
	body.material_override = World.mat(c, 0.4)
	body.scale = Vector3(1.6, 0.9, 0.6)
	n.add_child(body)
	var tail := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.3, 0.25, 0.06)
	tail.mesh = prism
	tail.material_override = World.mat(c.darkened(0.15), 0.4)
	tail.position = Vector3(-0.38, 0, 0)
	tail.rotation.z = PI / 2
	n.add_child(tail)
	for sx: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = World.ball(0.035, 8)
		eye.material_override = World.mat(Color(0.1, 0.1, 0.15), 0.3)
		eye.position = Vector3(0.2, 0.05, sx * 0.1)
		n.add_child(eye)
	var tw := n.create_tween()
	tw.tween_property(n, "rotation:y", TAU * 2, 2.2)
	tw.tween_callback(n.queue_free)
