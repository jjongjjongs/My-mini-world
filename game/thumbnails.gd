class_name Thumbnails
extends Node
## Small pictures of each piece of furniture for the shop list. Each is
## drawn once in its own little 3D world (a SubViewport that renders a
## single frame) and the texture is reused from then on.

const SIZE := 128

var cache := {}
var builder := Home.new()


func _exit_tree() -> void:
	builder.free()


func texture(id: String) -> Texture2D:
	if cache.has(id):
		return cache[id]
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(1.0, 0.96, 0.95)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(-30), 0)
	sun.light_energy = 0.8
	vp.add_child(sun)
	var item := Node3D.new()
	vp.add_child(item)
	builder.build_item(item, id)
	# Frame the item from the front corner, a little above.
	var box := AABB()
	var first := true
	for mi in item.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).transform * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(box.size.length() * 0.92, 0.5)
	var center := box.get_center()
	var dir := Vector3(-0.5, 0.55, -0.95).normalized()  # Furniture faces -Z.
	vp.add_child(cam)
	cam.look_at_from_position(center + dir * 6.0, center)
	cache[id] = vp.get_texture()
	return cache[id]
