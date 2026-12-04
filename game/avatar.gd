class_name Avatar
extends Node3D
## A cute, customisable chibi resident (about 1.15 m tall, big head, glossy
## eyes). Built from soft rounded shapes on a small pivot rig, posed
## procedurally: idle, walk, run, jump, sit and emotes. Forward is -Z.

const SKIN_TONES := [
	Color(1.0, 0.87, 0.78), Color(0.98, 0.8, 0.68), Color(0.9, 0.7, 0.55),
	Color(0.74, 0.53, 0.38), Color(0.52, 0.36, 0.26),
]
const HAIR_STYLES := ["short", "spiky", "bob", "twintails", "bun", "long"]
const HATS := ["none", "cap", "beanie", "cat", "bunny", "flower"]
const TOPS := ["tee", "hoodie", "sweater", "dress"]
const BOTTOMS := ["pants", "shorts", "skirt"]
const EMOTES := ["wave", "dance", "clap", "cheer", "sit"]
const PALETTE := [
	Color(0.98, 0.98, 0.96), Color(0.18, 0.18, 0.22), Color(0.95, 0.42, 0.45), Color(1.0, 0.7, 0.75),
	Color(1.0, 0.83, 0.38), Color(0.55, 0.82, 0.55), Color(0.45, 0.72, 0.95), Color(0.33, 0.43, 0.7),
	Color(0.7, 0.55, 0.9), Color(0.98, 0.62, 0.35), Color(0.62, 0.45, 0.33), Color(0.55, 0.85, 0.85),
]
const HAIR_COLORS := [
	Color(0.2, 0.15, 0.13), Color(0.45, 0.3, 0.2), Color(0.85, 0.65, 0.4), Color(0.95, 0.85, 0.6),
	Color(0.9, 0.5, 0.35), Color(1.0, 0.65, 0.75), Color(0.55, 0.65, 0.95), Color(0.6, 0.85, 0.7),
]
const EYE_COLORS := [Color(0.22, 0.14, 0.1), Color(0.2, 0.35, 0.6), Color(0.25, 0.45, 0.3), Color(0.5, 0.25, 0.5)]

const HEAD_R := 0.27
const HEAD_Y := 0.87
const HIP_Y := 0.31

static var mats := {}
static var meshes := {}

var look := {}
var rig: Node3D
var hips: Node3D
var torso: Node3D
var head: Node3D
var arm := {}
var elbow := {}
var leg := {}
var knee := {}
var eyes: Array[Node3D] = []
var mouth: Node3D

## Animation state, set by whoever owns the avatar.
var speed := 0.0
var airborne := false
var emote := ""
var emote_time := 0.0
var sit_height := 0.0
var swimming := false
var stroke := 0.0
var look_yaw := 0.0
var talking := 0.0
var phase := 0.0
var clock := 0.0
var blend_move := 0.0
var blink := 3.0


static func default_look() -> Dictionary:
	return {
		"skin": 1, "eyes": 0, "hair": "short", "hair_color": HAIR_COLORS[1], "hat": "none",
		"hat_color": PALETTE[2], "top": "tee", "top_color": PALETTE[6], "bottom": "pants",
		"bottom_color": PALETTE[7], "shoe_color": PALETTE[0],
	}


static func random_look(rng: RandomNumberGenerator) -> Dictionary:
	var pick := func(list: Array): return list[rng.randi() % list.size()]
	return {
		"skin": rng.randi() % 4, "eyes": rng.randi() % EYE_COLORS.size(), "hair": pick.call(HAIR_STYLES),
		"hair_color": HAIR_COLORS[rng.randi() % (HAIR_COLORS.size() if rng.randf() < 0.4 else 3)],
		"hat": "none" if rng.randf() < 0.55 else pick.call(HATS), "hat_color": pick.call(PALETTE),
		"top": pick.call(TOPS), "top_color": pick.call(PALETTE), "bottom": pick.call(BOTTOMS),
		"bottom_color": pick.call(PALETTE), "shoe_color": pick.call(PALETTE),
	}


# ------------------------------------------------------------ materials ---

static func mat(color: Color, kind := "soft") -> StandardMaterial3D:
	var key := kind + color.to_html()
	if mats.has(key):
		return mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	match kind:
		"soft":
			m.roughness = 0.9
			m.metallic_specular = 0.25
			m.rim_enabled = true
			m.rim = 0.12
			m.rim_tint = 0.5
		"skin":
			m.roughness = 0.75
			m.metallic_specular = 0.3
			m.rim_enabled = true
			m.rim = 0.15
			m.rim_tint = 0.3
		"hair":
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.roughness = 0.5
			m.metallic_specular = 0.4
			m.rim_enabled = true
			m.rim = 0.12
			m.rim_tint = 0.8
		"gloss":
			m.roughness = 0.12
			m.metallic_specular = 1.0
		"flat":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"blush":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color.a = 0.45
	mats[key] = m
	return m


static func sphere(hemi := false) -> Mesh:
	var key := "hemi" if hemi else "sphere"
	if not meshes.has(key):
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 1.0 if hemi else 2.0
		s.is_hemisphere = hemi
		s.radial_segments = 24
		s.rings = 12 if hemi else 16
		meshes[key] = s
	return meshes[key]


static func capsule(radius: float, height: float) -> Mesh:
	var key := "cap_%.3f_%.3f" % [radius, height]
	if not meshes.has(key):
		var c := CapsuleMesh.new()
		c.radius = radius
		c.height = height
		c.radial_segments = 16
		c.rings = 6
		meshes[key] = c
	return meshes[key]


static func cone(bottom: float, top: float, height: float) -> Mesh:
	var key := "cone_%.3f_%.3f_%.3f" % [bottom, top, height]
	if not meshes.has(key):
		var c := CylinderMesh.new()
		c.bottom_radius = bottom
		c.top_radius = top
		c.height = height
		c.radial_segments = 20
		c.rings = 1
		meshes[key] = c
	return meshes[key]


static func torus(inner: float, outer: float) -> Mesh:
	var key := "torus_%.3f_%.3f" % [inner, outer]
	if not meshes.has(key):
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = 20
		t.ring_segments = 10
		meshes[key] = t
	return meshes[key]


func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, size := Vector3.ONE,
		rot := Basis.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = Transform3D(rot * Basis.from_scale(size), pos)
	# Residents use a round blob shadow (see Resident), which is far cheaper.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func pivot(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## A point on the head's surface in direction `dir` (head space) and a basis whose +Z faces outward.
func on_head(dir: Vector3, lift := 0.0) -> Array:
	dir = dir.normalized()
	return [dir * (HEAD_R + lift), Basis.looking_at(-dir, Vector3.UP if absf(dir.y) < 0.95 else Vector3.FORWARD)]


# ---------------------------------------------------------------- build ---

func apply_look(new_look: Dictionary) -> void:
	var merged := default_look()
	merged.merge(new_look, true)
	look = merged
	if rig != null:
		rig.free()
	build()
	pose(0.0)


func build() -> void:
	var skin := mat(SKIN_TONES[clampi(int(look.skin), 0, SKIN_TONES.size() - 1)], "skin")
	var top_c: Color = look.top_color
	var top := mat(top_c)
	var bottom := mat(look.bottom_color)
	var shoe := mat(look.shoe_color)
	var hair := mat(look.hair_color, "hair")
	var dress: bool = look.top == "dress"
	rig = Node3D.new()
	add_child(rig)
	hips = pivot(rig, Vector3(0, HIP_Y, 0))
	torso = pivot(hips, Vector3.ZERO)
	# Body: a soft bean; the lower part is the trousers.
	part(torso, capsule(0.15, 0.36), top, Vector3(0, 0.15, 0), Vector3(1.0, 1.0, 0.82))
	if not dress:
		part(torso, capsule(0.152, 0.2), bottom, Vector3(0, 0.03, 0), Vector3(1.0, 1.0, 0.84))
	match look.top:
		"hoodie":
			part(torso, torus(0.07, 0.13), top, Vector3(0, 0.29, 0.03), Vector3(1.0, 1.4, 1.0), Basis(Vector3.RIGHT, 0.35))
			part(torso, sphere(), mat(top_c.darkened(0.08)), Vector3(0, 0.1, -0.118), Vector3(0.085, 0.05, 0.015))
			for sx in [-1.0, 1.0]:
				part(torso, capsule(0.008, 0.09), mat(Color.WHITE), Vector3(0.03 * sx, 0.2, -0.128))
		"sweater":
			for k in 2:
				part(torso, torus(0.13, 0.158), mat(top_c.lightened(0.5)), Vector3(0, 0.13 + 0.07 * k, 0),
					Vector3(1.0, 0.6, 0.83))
		"tee":
			part(torso, torus(0.06, 0.085), mat(top_c.darkened(0.1)), Vector3(0, 0.3, 0), Vector3(1, 0.5, 0.85))
		"dress":
			part(torso, cone(0.25, 0.14, 0.24), top, Vector3(0, -0.02, 0), Vector3(1.0, 1.0, 0.9))
			part(torso, torus(0.24, 0.26), mat(top_c.lightened(0.5)), Vector3(0, -0.135, 0), Vector3(1.0, 1.0, 0.9))
	if look.bottom == "skirt" and not dress:
		part(torso, cone(0.23, 0.15, 0.17), bottom, Vector3(0, -0.02, 0), Vector3(1.0, 1.0, 0.9))
	# Head.
	head = pivot(torso, Vector3(0, HEAD_Y - HIP_Y, 0))
	part(head, sphere(), skin, Vector3.ZERO, Vector3(HEAD_R, HEAD_R * 0.96, HEAD_R * 0.97))
	if not look.hair in ["bob", "long"]:
		for sx in [-1.0, 1.0]:
			part(head, sphere(), skin, Vector3(HEAD_R * 0.97 * sx, -0.02, 0.0), Vector3(0.035, 0.05, 0.03))
	build_face()
	build_hair(hair)
	build_hat()
	var long_sleeve: bool = look.top in ["hoodie", "sweater"]
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		# Arms: shoulder pivot, sleeve, elbow pivot, forearm, mitten hand.
		var a := pivot(torso, Vector3(0.14 * sx, 0.27, 0))
		arm[side] = a
		part(a, capsule(0.052, 0.17), top, Vector3(0, -0.06, 0))
		var e := pivot(a, Vector3(0, -0.12, 0))
		elbow[side] = e
		part(e, capsule(0.045, 0.14), top if long_sleeve else skin, Vector3(0, -0.05, 0))
		part(e, sphere(), skin, Vector3(0, -0.125, 0), Vector3(0.052, 0.058, 0.048))
		# Legs.
		var l := pivot(hips, Vector3(0.075 * sx, 0.0, 0))
		leg[side] = l
		var thigh_mat := skin if look.bottom == "skirt" or dress else bottom
		part(l, capsule(0.065, 0.18), thigh_mat, Vector3(0, -0.07, 0))
		var k := pivot(l, Vector3(0, -0.13, 0))
		knee[side] = k
		var shin_mat := bottom if look.bottom == "pants" and not dress else skin
		part(k, capsule(0.058, 0.16), shin_mat, Vector3(0, -0.06, 0))
		part(k, sphere(), shoe, Vector3(0, -0.15, -0.025), Vector3(0.07, 0.05, 0.1))
		part(k, cone(0.072, 0.072, 0.018), mat(Color(0.97, 0.97, 0.95)), Vector3(0, -0.172, -0.025), Vector3(1.0, 1.0, 1.4))
	merge_parts(rig)
	# Eyes and mouth are a few pixels across from far away: skip drawing them there.
	for n in eyes + [mouth]:
		for c in (n as Node).find_children("*", "MeshInstance3D", true, false):
			(c as MeshInstance3D).visibility_range_end = 16.0


## Combines each pivot's shapes into one mesh (a surface per material) to keep draw calls low.
func merge_parts(node: Node) -> void:
	for child in node.get_children():
		if not child is MeshInstance3D:
			merge_parts(child)
	var groups := {}
	for child in node.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			var key := mi.material_override.get_instance_id()
			if not groups.has(key):
				groups[key] = []
			groups[key].append(mi)
	if groups.size() == 0 or node.get_child_count() <= 1:
		return
	var combined := ArrayMesh.new()
	for key in groups:
		var st := SurfaceTool.new()
		var first: MeshInstance3D = groups[key][0]
		for mi in groups[key]:
			st.append_from((mi as MeshInstance3D).mesh, 0, (mi as MeshInstance3D).transform)
		st.set_material(first.material_override)
		st.commit(combined)
		for mi in groups[key]:
			node.remove_child(mi)
			mi.queue_free()
	var out := MeshInstance3D.new()
	out.mesh = combined
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(out)


func build_face() -> void:
	eyes.clear()
	var iris: Color = EYE_COLORS[clampi(int(look.eyes), 0, EYE_COLORS.size() - 1)]
	for sx in [-1.0, 1.0]:
		var at: Array = on_head(Vector3(0.36 * sx, -0.04, -1.0), -0.006)
		var e := Node3D.new()
		e.transform = Transform3D(at[1], at[0])
		head.add_child(e)
		eyes.append(e)
		# Flattened onto the face so the eyes do not bulge out in profile.
		var flat := pivot(e, Vector3.ZERO)
		flat.scale = Vector3(1.1, 1.1, 0.45)
		part(flat, sphere(), mat(Color(0.08, 0.06, 0.07), "gloss"), Vector3.ZERO, Vector3(0.045, 0.062, 0.025))
		part(flat, sphere(), mat(iris.lightened(0.15), "gloss"), Vector3(0, -0.014, 0.012), Vector3(0.03, 0.033, 0.016))
		part(flat, sphere(), mat(Color.WHITE, "flat"), Vector3(-0.013 * sx, 0.02, 0.022), Vector3(0.015, 0.018, 0.006))
		part(flat, sphere(), mat(Color.WHITE, "flat"), Vector3(0.012 * sx, -0.022, 0.024), Vector3(0.007, 0.007, 0.004))
		var b: Array = on_head(Vector3(0.62 * sx, -0.3, -0.85), -0.004)
		part(head, sphere(), mat(Color(1.0, 0.45, 0.5), "blush"), b[0], Vector3(0.045, 0.025, 0.01), b[1])
		var br: Array = on_head(Vector3(0.36 * sx, 0.3, -1.0), 0.0)
		part(head, capsule(0.008, 0.06), mat((look.hair_color as Color).darkened(0.2), "flat"), br[0], Vector3.ONE,
			br[1] * Basis(Vector3.FORWARD, PI / 2 - 0.15 * sx))
	var m: Array = on_head(Vector3(0.0, -0.36, -1.0), -0.006)
	mouth = Node3D.new()
	mouth.transform = Transform3D(m[1], m[0])
	head.add_child(mouth)
	part(mouth, sphere(), mat(Color(0.55, 0.2, 0.22), "flat"), Vector3.ZERO, Vector3(0.028, 0.014, 0.012))
	part(head, sphere(), mat((SKIN_TONES[clampi(int(look.skin), 0, 4)] as Color).darkened(0.08), "skin"),
		on_head(Vector3(0, -0.15, -1.0), -0.01)[0], Vector3(0.018, 0.014, 0.014))


## Hair shapes: the hairline as polar angles from the crown (degrees; the eyes
## sit near 92), bang scallops, how far the side hair flares out, and where
## the side hair starts (degrees round from the nose).
const HAIR_SHAPES := {
	"short": {"front": 64.0, "bangs": 12.0, "side": 94.0, "back": 140.0, "flare": 0.0, "side_from": 48.0},
	"spiky": {"front": 58.0, "bangs": 20.0, "side": 92.0, "back": 128.0, "flare": 0.0, "side_from": 46.0, "sharp": 3.0},
	"bob": {"front": 67.0, "bangs": 6.0, "side": 126.0, "back": 126.0, "flare": 0.2, "side_from": 54.0},
	"twintails": {"front": 64.0, "bangs": 11.0, "side": 92.0, "back": 134.0, "flare": 0.0, "side_from": 48.0},
	"bun": {"front": 62.0, "bangs": 9.0, "side": 90.0, "back": 124.0, "flare": 0.0, "side_from": 48.0},
	"long": {"front": 66.0, "bangs": 8.0, "side": 130.0, "back": 132.0, "flare": 0.06, "side_from": 54.0},
}


func build_hair(hair: Material) -> void:
	var style: String = look.hair
	var shape: Dictionary = HAIR_SHAPES.get(style, HAIR_SHAPES.short)
	var shell := MeshInstance3D.new()
	shell.mesh = hair_shell(shape)
	shell.material_override = hair
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(shell)
	var hatted: bool = look.hat in ["cap", "beanie"]
	match style:
		"spiky" when not hatted:
			# Tufts sweeping up and back from the crown.
			for k in 5:
				var x := (k - 2) * 0.32
				var dir := Vector3(x, 0.9 - absf(x) * 0.3, 0.15 + absf(x) * 0.2).normalized()
				var tip := (dir + Vector3(0, 0.2, 0.9)).normalized()
				part(head, cone(0.085, 0.0, 0.15), hair, dir * HEAD_R * 1.06 + tip * 0.05, Vector3(1.0, 1.0, 0.5),
					Basis(Quaternion(Vector3.UP, tip)))
		"twintails":
			for sx in [-1.0, 1.0]:
				var root := Vector3(0.235 * sx, 0.06, 0.1)
				part(head, sphere(), mat(look.hat_color), root, Vector3(0.042, 0.042, 0.042))
				part(head, capsule(0.075, 0.34), hair, root + Vector3(0.07 * sx, -0.15, 0.03), Vector3(1.0, 1.0, 0.85),
					Basis(Vector3.FORWARD, -0.3 * sx))
				part(head, sphere(), hair, root + Vector3(0.13 * sx, -0.3, 0.04), Vector3(0.06, 0.06, 0.055))
		"bun" when not hatted:
			part(head, sphere(), hair, Vector3(0, 0.27, 0.1), Vector3(0.11, 0.1, 0.11))
			part(head, torus(0.09, 0.115), mat(look.hat_color), Vector3(0, 0.2, 0.08), Vector3.ONE, Basis(Vector3.RIGHT, -0.4))
		"long":
			# Hair down the back, wider than the body so it frames the shoulders.
			part(head, capsule(0.2, 0.56), hair, Vector3(0, -0.27, 0.15), Vector3(1.0, 1.0, 0.4))


## A smooth cap of hair over the head. Each column runs from the crown down
## to the hairline, so the edge is a clean curve: scalloped bangs at the
## front, longer at the sides and back. It hugs the head at the edge and
## swells to full thickness above it.
func hair_shell(shape: Dictionary) -> ArrayMesh:
	var cols := 72
	var rows := 16
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for c in cols + 1:
		var az := -PI + TAU * c / cols
		for r in rows + 1:
			var s := float(r) / rows
			var p := hair_point(shape, az, s)
			# Normal from the surface's own slope, so the rounded edge shades right.
			var du := hair_point(shape, az + 0.01, s) - hair_point(shape, az - 0.01, s)
			var dv := hair_point(shape, az, minf(s + 0.01, 1.0)) - hair_point(shape, az, maxf(s - 0.01, 0.0))
			var n := du.cross(dv).normalized()
			if s < 0.02 or not n.is_finite():
				n = Vector3.UP
			elif n.dot(p) < 0.0:
				n = -n
			st.set_normal(n)
			st.add_vertex(p)
	for c in cols:
		for r in rows:
			var i := c * (rows + 1) + r
			var j := i + rows + 1
			for k in [i, j, i + 1, i + 1, j, j + 1]:
				st.add_index(k)
	return st.commit()


## A point on the hair surface: `az` is the angle round from the nose, `s`
## runs from the crown (0) to the hairline (1).
func hair_point(shape: Dictionary, az: float, s: float) -> Vector3:
	var a := absf(wrapf(az, -PI, PI))
	var side_from := deg_to_rad(shape.side_from)
	var to_side := smoothstep(side_from - 0.2, side_from + 0.25, a)
	var to_back := smoothstep(deg_to_rad(95.0), deg_to_rad(140.0), a)
	# Bangs: rounded locks that end in soft points.
	var lock := absf(sin(az * 5.5 + 0.5))
	var line := deg_to_rad(shape.front) + deg_to_rad(shape.bangs) * pow(1.0 - lock, shape.get("sharp", 1.6)) * (1.0 - to_side)
	line = lerpf(lerpf(line, deg_to_rad(shape.side), to_side), deg_to_rad(shape.back), to_back)
	var polar := line * s
	var dir := Vector3(sin(polar) * sin(az), cos(polar), -sin(polar) * cos(az))
	# Full volume over the crown, rolling in to hug the head at the hairline.
	var thick := 0.012 + 0.1 * (1.0 - pow(s, 7.0))
	thick += float(shape.flare) * smoothstep(1.45, 2.2, polar) * (1.0 - pow(s, 7.0) * 0.6)
	return dir * Vector3(1.0, 0.96, 0.97) * HEAD_R * (1.0 + thick)


func build_hat() -> void:
	var c: Color = look.hat_color
	match look.hat:
		"cap":
			part(head, sphere(true), mat(c), Vector3(0, 0.07, 0.02), Vector3(1.17, 0.98, 1.17) * HEAD_R)
			part(head, cone(0.16, 0.16, 0.015), mat(c.darkened(0.15)), Vector3(0, 0.075, -0.27), Vector3(1.0, 1.0, 0.8),
				Basis(Vector3.RIGHT, -0.12))
			part(head, sphere(), mat(c.darkened(0.15)), Vector3(0, 0.07 + HEAD_R * 0.98, 0.02), Vector3(0.025, 0.015, 0.025))
		"beanie":
			part(head, sphere(true), mat(c), Vector3(0, 0.06, 0.02), Vector3(1.16, 1.08, 1.16) * HEAD_R)
			part(head, torus(0.27, 0.33), mat(c.darkened(0.12)), Vector3(0, 0.08, 0.02), Vector3(1.0, 1.4, 1.0))
			part(head, sphere(), mat(c.lightened(0.4)), Vector3(0, 0.38, 0.02), Vector3(0.06, 0.06, 0.06))
		"cat":
			for sx in [-1.0, 1.0]:
				var d := Vector3(0.55 * sx, 0.8, 0.05).normalized()
				part(head, cone(0.07, 0.0, 0.13), mat(look.hair_color, "hair"), d * HEAD_R * 1.12, Vector3(1.0, 1.0, 0.55),
					Basis(Quaternion(Vector3.UP, d)))
				part(head, cone(0.04, 0.0, 0.08), mat(Color(1.0, 0.7, 0.75)), d * HEAD_R * 1.14 + Vector3(0, 0, -0.012),
					Vector3(1.0, 1.0, 0.4), Basis(Quaternion(Vector3.UP, d)))
		"bunny":
			for sx in [-1.0, 1.0]:
				var d := Vector3(0.3 * sx, 1.0, 0.1).normalized()
				part(head, capsule(0.045, 0.3), mat(c), d * (HEAD_R + 0.12), Vector3(1.0, 1.0, 0.55),
					Basis(Quaternion(Vector3.UP, d)))
				part(head, capsule(0.025, 0.22), mat(Color(1.0, 0.72, 0.78)), d * (HEAD_R + 0.12) + Vector3(0, 0, -0.018),
					Vector3(1.0, 1.0, 0.4), Basis(Quaternion(Vector3.UP, d)))
		"flower":
			var at: Array = on_head(Vector3(0.5, 0.75, -0.3), 0.034)
			var fl := Node3D.new()
			fl.transform = Transform3D(at[1], at[0])
			head.add_child(fl)
			for k in 5:
				var a := TAU * k / 5.0
				part(fl, sphere(), mat(c), Vector3(cos(a), sin(a), 0) * 0.035, Vector3(0.028, 0.028, 0.012))
			part(fl, sphere(), mat(Color(1.0, 0.85, 0.3)), Vector3(0, 0, 0.008), Vector3(0.022, 0.022, 0.012))


## Height of the top of the head, for name tags and chat bubbles.
func head_top() -> float:
	return HEAD_Y + HEAD_R + (0.2 if look.get("hat", "none") == "bunny" else 0.04)


# ------------------------------------------------------------- posing ---

func _process(delta: float) -> void:
	pose(delta)


func pose(delta: float) -> void:
	if rig == null:
		return
	clock += delta
	if emote != "":
		emote_time += delta
	var run := clampf((speed - 2.6) / 2.0, 0.0, 1.0)
	blend_move = move_toward(blend_move, clampf(speed / 1.5, 0.0, 1.0), delta * 5.0)
	var m := blend_move
	phase = fmod(phase + delta * lerpf(9.0, 13.0, run) * (1.0 if speed > 0.05 else 0.0), TAU * 16.0)
	var bounce := absf(sin(phase)) * 0.035 * m
	var breathe := sin(clock * 2.0) * 0.008
	hips.position = Vector3(0, HIP_Y + bounce - 0.01 * m, 0)
	hips.rotation = Vector3.ZERO
	torso.rotation = Vector3(-0.08 * m - run * 0.15, sin(phase) * 0.12 * m, 0)
	torso.scale = Vector3(1.0, 1.0 + breathe, 1.0)
	head.rotation = Vector3(0.06 * m + sin(clock * 0.8) * 0.03, look_yaw, sin(clock * 0.6) * 0.04 * (1.0 - m))
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var ph := phase + (0.0 if side == "r" else PI)
		var swing := sin(ph) * lerpf(0.65, 0.95, run) * m
		(leg[side] as Node3D).rotation = Vector3(swing, 0, 0.02 * sx)
		(knee[side] as Node3D).rotation = Vector3(-maxf(0.0, -sin(ph + 0.6)) * lerpf(0.9, 1.5, run) * m, 0, 0)
		(arm[side] as Node3D).rotation = Vector3(-swing * 0.9, 0, (0.22 + breathe * 2.0) * sx)
		(elbow[side] as Node3D).rotation = Vector3(0.25 + run * 0.9 * m, 0, 0)
		if airborne:
			(leg[side] as Node3D).rotation = Vector3(0.5 if side == "r" else 0.1, 0, 0.05 * sx)
			(knee[side] as Node3D).rotation = Vector3(-0.9 if side == "r" else -0.4, 0, 0)
			(arm[side] as Node3D).rotation = Vector3(0.2, 0, 1.2 * sx)
	if swimming:
		pose_swim(delta, m)
	elif emote != "":
		pose_emote()
	# Blink every few seconds; move the mouth while talking.
	blink -= delta
	var lid := 1.0
	if blink < 0.12:
		lid = 0.1
		if blink < 0.0:
			blink = randf_range(2.0, 5.0)
	for e in eyes:
		e.scale = Vector3(1.0, lid, 1.0)
	talking = maxf(0.0, talking - delta)
	var open := 1.0 + (absf(sin(clock * 14.0)) * 1.8 if talking > 0.0 else 0.0)
	if emote == "cheer" or emote == "dance":
		open = 2.2
	mouth.scale = Vector3(1.0, open, 1.0)


## In deep water: treading water when still, a front crawl when moving.
func pose_swim(delta: float, m: float) -> void:
	stroke = fmod(stroke + delta * lerpf(2.0, 4.5, m), TAU)
	hips.position = Vector3(0, HIP_Y + 0.12 * m + sin(clock * 2.0) * 0.025, 0)
	hips.rotation = Vector3(-1.25 * m, 0, sin(stroke) * 0.25 * m)
	torso.rotation = Vector3.ZERO
	head.rotation = Vector3(0.95 * m, look_yaw * (1.0 - m), -sin(stroke) * 0.2 * m)
	var crawl := m > 0.3
	for side in ["l", "r"]:
		var sx := -1.0 if side == "l" else 1.0
		var off := 0.0 if side == "r" else PI
		if crawl:
			# Each arm circles over the head and pulls back through the water.
			(arm[side] as Node3D).rotation = Vector3(-fmod(stroke + off, TAU), 0, 0.12 * sx)
			(elbow[side] as Node3D).rotation = Vector3(0.3, 0, 0)
			(leg[side] as Node3D).rotation = Vector3(sin(stroke * 3.0 + off) * 0.35, 0, 0.04 * sx)
			(knee[side] as Node3D).rotation = Vector3(-0.25, 0, 0)
		else:
			(arm[side] as Node3D).rotation = Vector3(0.3, 0, (1.15 + sin(clock * 4.0 + off) * 0.25) * sx)
			(elbow[side] as Node3D).rotation = Vector3(0.5, 0, 0)
			(leg[side] as Node3D).rotation = Vector3(sin(clock * 3.0 + off) * 0.4, 0, 0.06 * sx)
			(knee[side] as Node3D).rotation = Vector3(-0.5 - sin(clock * 3.0 + off) * 0.3, 0, 0)


func pose_emote() -> void:
	var t := emote_time
	match emote:
		"wave":
			(arm["r"] as Node3D).rotation = Vector3(0.0, 0.0, 2.6)
			(elbow["r"] as Node3D).rotation = Vector3(0.0, 0.0, sin(t * 9.0) * 0.5 + 0.2)
			head.rotation.z = -0.08
		"cheer":
			hips.position.y = HIP_Y + absf(sin(t * 7.0)) * 0.12
			for side in ["l", "r"]:
				var sx := -1.0 if side == "l" else 1.0
				(arm[side] as Node3D).rotation = Vector3(0.0, 0.0, (2.5 + sin(t * 14.0) * 0.2) * sx)
				(elbow[side] as Node3D).rotation = Vector3.ZERO
		"dance":
			var beat := t * 5.0
			hips.position.y = HIP_Y - absf(sin(beat)) * 0.04
			hips.rotation = Vector3(0, sin(beat * 0.5) * 0.35, 0)
			torso.rotation = Vector3(0, 0, sin(beat) * 0.12)
			head.rotation = Vector3(0, 0, -sin(beat) * 0.15)
			for side in ["l", "r"]:
				var sx := -1.0 if side == "l" else 1.0
				var up := sin(beat + (0.0 if side == "r" else PI))
				(arm[side] as Node3D).rotation = Vector3(0.6 + up * 0.5, 0, (1.0 + up * 0.6) * sx)
				(elbow[side] as Node3D).rotation = Vector3(1.0, 0, 0)
				(leg[side] as Node3D).rotation = Vector3(maxf(0.0, up) * 0.5, 0, 0.05 * sx)
				(knee[side] as Node3D).rotation = Vector3(-maxf(0.0, up) * 0.8, 0, 0)
		"eat":
			# Right hand up to the mouth, with a little nibble.
			(arm["r"] as Node3D).rotation = Vector3(1.0, 0.0, -0.25)
			(elbow["r"] as Node3D).rotation = Vector3(1.9 + sin(t * 10.0) * 0.08, 0.0, 0.0)
			head.rotation.x = 0.12
			talking = 0.2
		"clap":
			var gap := absf(sin(t * 6.0))
			for side in ["l", "r"]:
				var sx := -1.0 if side == "l" else 1.0
				(arm[side] as Node3D).rotation = Vector3(-1.1, -0.5 * sx * (1.0 - gap * 0.4), 0.15 * sx)
				(elbow[side] as Node3D).rotation = Vector3(0.0, 0, -0.9 * sx)
		"sit":
			var seat := sit_height if sit_height > 0.05 else 0.0
			hips.position = Vector3(0, seat + 0.08, 0.04)
			for side in ["l", "r"]:
				var sx := -1.0 if side == "l" else 1.0
				(leg[side] as Node3D).rotation = Vector3(1.55, 0, 0.12 * sx)
				# On a chair the lower legs hang forward a little; on a cushion or the ground they stretch out.
				(knee[side] as Node3D).rotation = Vector3(-1.15 if seat > 0.3 else -0.15, 0, 0)
				(arm[side] as Node3D).rotation = Vector3(0.5, 0, 0.15 * sx)
				(elbow[side] as Node3D).rotation = Vector3(0.6, 0, 0)
		"lie":
			# On the back, head propped on a pillow, hands behind the head.
			hips.position = Vector3(0, sit_height + 0.13, 0)
			hips.rotation = Vector3(PI / 2, 0, 0)
			torso.rotation = Vector3(-0.35, 0, 0)
			torso.scale = Vector3(1.0, 1.0 + sin(clock * 1.4) * 0.012, 1.0)
			head.rotation = Vector3(-0.25, look_yaw * 0.5, 0)
			for side in ["l", "r"]:
				var sx := -1.0 if side == "l" else 1.0
				(leg[side] as Node3D).rotation = Vector3(0.35 if side == "r" else 0.0, 0, 0.08 * sx)
				(knee[side] as Node3D).rotation = Vector3(-0.7 if side == "r" else 0.0, 0, 0)
				(arm[side] as Node3D).rotation = Vector3(0.3, 0, 2.6 * sx)
				(elbow[side] as Node3D).rotation = Vector3(0, 0, 1.9 * sx)
