class_name Held
extends Node3D
## Something bought in a shop and carried in the right hand: a drink, a
## bread roll, a bouquet or a balloon on a string.

## kind: [name, price, what the action button does with it]
const ITEMS := {
	"drink": ["음료", 5, "마시기"],
	"bread": ["빵", 5, "먹기"],
	"flowers": ["꽃다발", 10, "선물하기"],
	"balloon": ["풍선", 8, "놓아주기"],
}
const BALLOON_COLORS := [Color(1, 0.45, 0.55), Color(0.45, 0.7, 1), Color(1, 0.85, 0.3), Color(0.6, 0.9, 0.55), Color(0.8, 0.6, 1)]

var kind := ""
## Balloons float above the hand on a string, trailing a little.
var balloon: Node3D
var string: MeshInstance3D
var free_flying := false


static func make(kind_: String) -> Held:
	var h := Held.new()
	h.kind = kind_
	h.build()
	return h


func part(mesh: Mesh, color: Color, pos: Vector3, size := Vector3.ONE, rot := Basis.IDENTITY, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = World.mat(color, 0.6)
	mi.transform = Transform3D(rot * Basis.from_scale(size), pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func build() -> void:
	match kind:
		"drink":
			part(World.cyl(0.07, 0.055, 0.17, 12), Color(0.98, 0.98, 1.0), Vector3(0, 0.02, 0))
			part(World.cyl(0.072, 0.065, 0.07, 12), Color(0.45, 0.72, 0.95), Vector3(0, 0.0, 0))
			part(World.cyl(0.075, 0.075, 0.025, 12), Color(1, 1, 1), Vector3(0, 0.115, 0))
			part(World.cyl(0.012, 0.012, 0.16, 6), Color(1, 0.5, 0.6), Vector3(0.02, 0.18, 0), Vector3.ONE, Basis(Vector3.FORWARD, 0.2))
		"bread":
			var crust := Color(0.85, 0.58, 0.3)
			part(World.ball(0.075, 10), crust, Vector3(0, 0.03, 0), Vector3(1.3, 0.9, 0.9))
			for sx: float in [-1.0, 1.0]:
				part(World.ball(0.055, 8), crust.darkened(0.08), Vector3(0.09 * sx, 0.0, 0), Vector3(1.2, 0.8, 0.8), Basis(Vector3.BACK, 0.5 * sx))
		"flowers":
			var cone := CylinderMesh.new()
			cone.top_radius = 0.13
			cone.bottom_radius = 0.02
			cone.height = 0.26
			cone.radial_segments = 10
			part(cone, Color(1, 0.8, 0.85), Vector3(0, 0.06, 0))
			var cols := [Color(1, 0.4, 0.5), Color(1, 0.85, 0.3), Color(1, 1, 1), Color(0.8, 0.55, 1), Color(1, 0.6, 0.4)]
			for k in 5:
				var a := TAU * k / 5.0
				part(World.ball(0.06, 8), cols[k], Vector3(cos(a) * 0.07, 0.22, sin(a) * 0.07))
				part(World.ball(0.035, 6), Color(0.45, 0.75, 0.4), Vector3(cos(a + 0.6) * 0.1, 0.18, sin(a + 0.6) * 0.1))
			part(World.ball(0.06, 8), Color(1, 0.55, 0.7), Vector3(0, 0.26, 0))
			part(World.box(Vector3(0.2, 0.05, 0.02)), Color(0.95, 0.35, 0.5), Vector3(0, 0.0, -0.1))
		"balloon":
			balloon = Node3D.new()
			balloon.top_level = true
			add_child(balloon)
			var c: Color = BALLOON_COLORS[randi() % BALLOON_COLORS.size()]
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.roughness = 0.2
			m.metallic_specular = 0.8
			m.rim_enabled = true
			m.rim = 0.3
			var b := MeshInstance3D.new()
			b.mesh = World.ball(0.22, 16)
			b.material_override = m
			b.scale = Vector3(1, 1.18, 1)
			balloon.add_child(b)
			part(World.cyl(0.0, 0.04, 0.06, 8), c.darkened(0.1), Vector3(0, -0.27, 0), Vector3.ONE, Basis.IDENTITY, balloon)
			string = MeshInstance3D.new()
			string.mesh = World.cyl(0.005, 0.005, 1.0, 4)
			string.material_override = World.mat(Color(0.95, 0.95, 0.95), 0.6)
			string.top_level = true
			add_child(string)


func _process(delta: float) -> void:
	if balloon == null:
		return
	var hand := global_position
	if free_flying:
		balloon.global_position += Vector3(sin(Time.get_ticks_msec() * 0.002) * 0.3, 1.6, 0) * delta
		string.global_position = balloon.global_position + Vector3(0, -0.85, 0)
		string.global_basis = Basis.IDENTITY
		return
	var want := hand + Vector3(0, 1.6, 0)
	if not balloon.is_inside_tree() or balloon.global_position == Vector3.ZERO:
		balloon.global_position = want
	balloon.global_position = balloon.global_position.lerp(want, minf(1.0, delta * 4.0))
	balloon.global_position.y = want.y + sin(Time.get_ticks_msec() * 0.003) * 0.05
	var a := hand
	var b := balloon.global_position + Vector3(0, -0.29, 0)
	var d := b - a
	string.global_position = (a + b) / 2
	string.global_basis = Basis.looking_at(d.normalized(), Vector3.RIGHT if absf(d.normalized().y) > 0.99 else Vector3.UP) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, d.length(), 1))


## Lets go of the balloon: it drifts up into the sky and is gone.
func release() -> void:
	free_flying = true
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_callback(queue_free)
