class_name Resident
extends CharacterBody3D
## Someone on the island: an avatar with a name tag and speech bubbles that
## walks with simple physics. The player and the NPC townsfolk both use it.

const GRAVITY := 18.0
const JUMP := 6.2
const WALK := 2.4
const RUN := 4.6
const SWIM := 2.1
## How far under the surface your feet hang while swimming, and the water
## depths where you start swimming (going out) and find your feet (coming back).
const FLOAT := 0.45
const SWIM_IN := 0.65
const SWIM_OUT := 0.55

static var blob_shared: QuadMesh
var blob: MeshInstance3D
var floor_y := 0.0
var avatar: Avatar
var nickname := ""
var tag: Label3D
var bubble: Label3D
var bubble_time := 0.0
var yaw := 0.0
var move_dir := Vector3.ZERO     # desired horizontal direction (length <= 1)
var running := true
var seat := {}                   # the seat we're sitting on, if any
var bounds := 32.0
## The place we are in: keeps us inside it and knows where the sea is.
var world: World
var in_water := false
var swimming := false
## What we carry in the right hand (bought in a shop), if anything.
var held: Held
var held_kind := ""
var splash: CPUParticles3D


func setup(name_: String, look: Dictionary) -> void:
	nickname = name_
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.15
	shape.shape = cap
	shape.position = Vector3(0, 0.575, 0)
	add_child(shape)
	floor_snap_length = 0.3
	avatar = Avatar.new()
	add_child(avatar)
	avatar.apply_look(look)
	blob = MeshInstance3D.new()
	blob.mesh = blob_mesh()
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.position.y = 0.05
	add_child(blob)
	tag = make_label(name_, 40, Color(1, 1, 1), Color(0.3, 0.25, 0.4))
	bubble = make_label("", 36, Color(0.2, 0.18, 0.25), Color(1, 1, 1))
	bubble.outline_size = 22
	bubble.visible = false
	place_labels()


## A soft dark disc under the feet: residents use this instead of real
## shadows, which cost a draw per body part.
static func blob_mesh() -> QuadMesh:
	if blob_shared == null:
		var g := Gradient.new()
		g.set_color(0, Color(0.15, 0.12, 0.2, 0.42))
		g.set_color(1, Color(0.15, 0.12, 0.2, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = tex
		m.render_priority = -1
		blob_shared = QuadMesh.new()
		blob_shared.size = Vector2(0.75, 0.75)
		blob_shared.orientation = PlaneMesh.FACE_Y
		blob_shared.material = m
	return blob_shared


func make_label(text: String, size: int, color: Color, outline: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = World.FONT
	l.font_size = size
	l.outline_size = 12
	l.modulate = color
	l.outline_modulate = outline
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = false
	l.fixed_size = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.width = 420
	add_child(l)
	return l


func place_labels() -> void:
	var top := avatar.head_top()
	tag.position = Vector3(0, top + 0.18, 0)
	bubble.position = Vector3(0, top + 0.55, 0)


func set_look(look: Dictionary) -> void:
	avatar.apply_look(look)
	place_labels()
	# The hand was rebuilt with the rest of the body.
	if held_kind != "":
		hold(held_kind)


## Takes something in the right hand ("" to empty it).
func hold(kind: String) -> void:
	drop_held()
	held_kind = kind
	if kind == "":
		return
	held = Held.make(kind)
	(avatar.elbow["r"] as Node3D).add_child(held)
	held.position = Vector3(0, -0.16, -0.04)
	held.scale = Vector3.ONE * 1.35


func drop_held() -> void:
	if held != null and is_instance_valid(held):
		held.queue_free()
	held = null
	held_kind = ""


## Drinks the drink, eats the bread or lets the balloon go.
func use_held() -> void:
	var h := held
	var kind := held_kind
	held = null
	held_kind = ""
	if h == null:
		return
	match kind:
		"drink", "bread":
			play_emote("eat")
			var tw := h.create_tween()
			tw.tween_interval(0.5)
			tw.tween_property(h, "scale", Vector3.ONE * 0.05, 1.0)
			tw.tween_callback(h.queue_free)
			get_tree().create_timer(1.6).timeout.connect(func():
				if is_instance_valid(self):
					say("시원해!" if kind == "drink" else "냠냠, 맛있다!")
					if avatar.emote == "eat":
						avatar.emote = "")
		"balloon":
			h.reparent(get_parent())
			h.release()
		_:
			h.queue_free()


func say(text: String) -> void:
	bubble.text = text
	bubble.visible = true
	bubble_time = 4.0 + text.length() * 0.08
	avatar.talking = minf(2.0, 0.6 + text.length() * 0.06)


func play_emote(name_: String) -> void:
	avatar.emote = name_
	avatar.emote_time = 0.0
	if name_ != "sit":
		seat = {}


func sit_on(s: Dictionary) -> void:
	seat = s
	global_position = s.pos
	yaw = s.yaw
	velocity = Vector3.ZERO
	avatar.sit_height = s.height
	avatar.emote = "lie" if s.get("lie", false) else "sit"
	if s.get("lie", false):
		tag.position.y = 0.9
		bubble.position.y = 1.25
	avatar.emote_time = 0.0


func stand_up() -> void:
	if not seat.is_empty():
		var step := -1.1 if seat.get("lie", false) else -0.6
		global_position += Basis(Vector3.UP, yaw) * Vector3(0, 0, step)
	seat = {}
	avatar.sit_height = 0.0
	place_labels()
	if avatar.emote in ["sit", "lie"]:
		avatar.emote = ""


func _physics_process(delta: float) -> void:
	if bubble.visible:
		bubble_time -= delta
		if bubble_time <= 0.0:
			bubble.visible = false
	if not seat.is_empty():
		rotation.y = yaw
		avatar.speed = 0.0
		return
	var target_speed := (RUN if running else WALK) * minf(move_dir.length(), 1.0)
	if swimming:
		target_speed = (SWIM if running else SWIM * 0.6) * minf(move_dir.length(), 1.0)
	elif in_water:
		target_speed *= 0.6
	var flat := move_dir.normalized() * target_speed if move_dir.length() > 0.05 else Vector3.ZERO
	velocity.x = move_toward(velocity.x, flat.x, delta * 30.0)
	velocity.z = move_toward(velocity.z, flat.z, delta * 30.0)
	if swimming:
		# Float with the head and shoulders out of the water.
		velocity.y = (world.sea_y - FLOAT - global_position.y) * 4.0
	elif not is_on_floor():
		velocity.y -= GRAVITY * delta
	move_and_slide()
	# Stay on the island (or in the shallows).
	if world != null:
		global_position = world.keep_inside(global_position)
	else:
		var h := Vector2(global_position.x, global_position.z)
		if h.length() > bounds:
			h = h.normalized() * bounds
			global_position.x = h.x
			global_position.z = h.y
	update_water()
	if global_position.y < -6.0:
		fell()
	var hv := Vector2(velocity.x, velocity.z)
	if hv.length() > 0.3:
		yaw = lerp_angle(yaw, atan2(-hv.x, -hv.y), minf(1.0, delta * 12.0))
		if avatar.emote != "":
			avatar.emote = ""
	rotation.y = yaw
	avatar.speed = hv.length()
	avatar.airborne = not is_on_floor() and not swimming
	avatar.swimming = swimming
	# Keep the blob on the ground while jumping, shrinking with height.
	if is_on_floor():
		floor_y = global_position.y
	var above := global_position.y - floor_y
	blob.position.y = 0.05 - above
	blob.scale = Vector3.ONE * clampf(1.0 - above * 0.25, 0.4, 1.0)
	blob.visible = above < 6.0 and not swimming


## Wading is slower, with splashes around the feet while moving; out of
## your depth you swim.
func update_water() -> void:
	var sea := world.sea_y if world != null else -INF
	var depth := world.depth_at(global_position) if world != null else 0.0
	if swimming:
		swimming = depth > SWIM_OUT
	else:
		swimming = depth > SWIM_IN and global_position.y < sea
	in_water = swimming or global_position.y < sea - 0.03
	var moving := Vector2(velocity.x, velocity.z).length() > 0.6
	if in_water and splash == null:
		splash = make_splash()
	if splash != null:
		splash.global_position = Vector3(global_position.x, sea, global_position.z)
		splash.emitting = in_water and moving


static var splash_mesh: SphereMesh


func make_splash() -> CPUParticles3D:
	if splash_mesh == null:
		splash_mesh = SphereMesh.new()
		splash_mesh.radius = 0.07
		splash_mesh.height = 0.14
		splash_mesh.radial_segments = 6
		splash_mesh.rings = 3
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1, 1, 1, 0.95)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		splash_mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = splash_mesh
	p.amount = 18
	p.lifetime = 0.55
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.3
	p.emission_ring_inner_radius = 0.15
	p.emission_ring_height = 0.0
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 1.2
	p.initial_velocity_max = 2.4
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	p.emitting = false
	p.top_level = true
	add_child(p)
	return p


func jump() -> void:
	if not seat.is_empty():
		stand_up()
		return
	if is_on_floor() and not swimming:
		velocity.y = JUMP
		avatar.emote = ""


func fell() -> void:
	global_position = Vector3(0, 1, 8)
	velocity = Vector3.ZERO
