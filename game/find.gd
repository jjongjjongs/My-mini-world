class_name Find
extends Node3D
## Something lying on the ground to pick up: a shell, a conch, a starfish or
## a four-leaf clover. It turns slowly and twinkles so it can be spotted.

var model: Node3D
var twinkle: MeshInstance3D
var t := randf() * TAU


static func make(name: String) -> Find:
	var f := Find.new()
	f.build(name)
	return f


func part(mesh: Mesh, color: Color, pos: Vector3, size := Vector3.ONE, rot := Basis.IDENTITY) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = World.mat(color, 0.5)
	mi.transform = Transform3D(rot * Basis.from_scale(size), pos)
	model.add_child(mi)


func build(name: String) -> void:
	model = Node3D.new()
	add_child(model)
	match name:
		"조개":
			for k in 5:
				var a := -0.8 + k * 0.4
				part(World.box(Vector3(0.07, 0.03, 0.22)), Color(1, 0.82, 0.78).lerp(Color(1, 0.65, 0.6), k % 2), Vector3(sin(a) * 0.08, 0.04, -cos(a) * 0.08), Vector3.ONE, Basis(Vector3.UP, -a))
			part(World.ball(0.05, 8), Color(1, 0.85, 0.8), Vector3(0, 0.04, 0.02))
		"소라":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.1
			cone.height = 0.26
			cone.radial_segments = 10
			part(cone, Color(0.95, 0.8, 0.6), Vector3(0, 0.1, 0), Vector3.ONE, Basis(Vector3.BACK, 1.2))
			part(World.ball(0.08, 10), Color(1, 0.7, 0.6), Vector3(-0.06, 0.06, 0))
		"불가사리":
			for k in 5:
				var a := TAU * k / 5.0
				part(World.box(Vector3(0.07, 0.04, 0.2)), Color(1, 0.55, 0.35), Vector3(sin(a), 0, cos(a)) * 0.09 + Vector3(0, 0.03, 0), Vector3.ONE, Basis(Vector3.UP, a))
			part(World.ball(0.05, 8), Color(1, 0.6, 0.4), Vector3(0, 0.04, 0))
		"네잎클로버":
			part(World.cyl(0.01, 0.01, 0.25, 4), Color(0.35, 0.65, 0.3), Vector3(0, 0.12, 0))
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				part(World.ball(0.07, 8), Color(0.35, 0.8, 0.35), Vector3(cos(a) * 0.07, 0.25, sin(a) * 0.07), Vector3(1, 0.3, 1))
	# A little four-pointed twinkle above it.
	twinkle = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.28, 0.28)
	twinkle.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = sparkle_texture()
	twinkle.material_override = m
	twinkle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twinkle.position = Vector3(0, 0.45, 0)
	add_child(twinkle)


static var sparkle: Texture2D


static func sparkle_texture() -> Texture2D:
	if sparkle != null:
		return sparkle
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2 + 0.5, y - size / 2 + 0.5) / (size / 2)
			# A four-pointed star: bright where |x|·|y| is small, fading outwards.
			var star := clampf(1.0 - (absf(d.x * d.y) * 18.0 + d.length() * 0.9), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 0.85, star))
	sparkle = ImageTexture.create_from_image(img)
	return sparkle


func _process(delta: float) -> void:
	t += delta
	model.rotation.y += delta * 0.8
	model.position.y = 0.04 + sin(t * 2.0) * 0.03
	var s := 0.6 + absf(sin(t * 1.7)) * 0.6
	twinkle.scale = Vector3.ONE * s
