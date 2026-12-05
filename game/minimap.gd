class_name Minimap
extends Control
## A little north-up map in the corner: the village seen from above, with an
## arrow for you and dots for the townsfolk. Tap it for the whole island.
## The picture is rendered once per session from a camera high above.

const SPAN := 44.0          # metres across the small map
const SMALL := 180.0
const DOT := Color(1, 0.92, 0.55)
const ME := Color(1, 0.35, 0.55)
const SEA := Color(0.45, 0.78, 0.9)

static var map_tex: Texture2D
static var map_span := 0.0

var player: Node3D
var others: Array = []
## Area names drawn on the big map: [text, world x, world z].
var names: Array = []
var big := false
## How much of the map the big view shows (0: all of the picture).
var big_span := 0.0
var frame: StyleBoxFlat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	frame = StyleBoxFlat.new()
	frame.bg_color = SEA
	frame.border_color = Color(1, 1, 1, 0.95)
	frame.set_border_width_all(5)
	frame.set_corner_radius_all(20)
	frame.shadow_color = Color(0, 0, 0, 0.2)
	frame.shadow_size = 6


## Renders the map picture of `world` (once), hiding `hide` for that frame.
static func capture(host: Node, span: float, env: Environment, hide: Array) -> void:
	if map_tex != null and is_equal_approx(map_span, span):
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(1024, 1024)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	host.add_child(vp)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = span
	cam.far = 400.0
	var e := env.duplicate() as Environment
	e.fog_enabled = false
	cam.environment = e
	vp.add_child(cam)
	cam.look_at_from_position(Vector3(0, 150, 0), Vector3.ZERO, Vector3(0, 0, -1))
	for n in hide:
		n.visible = false
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	for n in hide:
		if is_instance_valid(n):
			n.visible = true
	var img := vp.get_texture().get_image()
	if img != null and not img.is_empty():
		map_tex = ImageTexture.create_from_image(img)
		map_span = span
	vp.queue_free()


func _gui_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) or \
		(event is InputEventMouseButton and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION)
	if pressed:
		big = not big
		accept_event()


func _process(_delta: float) -> void:
	var view := get_viewport_rect().size
	if big:
		var side := minf(view.x, view.y) * 0.86
		size = Vector2(side, side)
		position = (view - size) / 2
	else:
		size = Vector2(SMALL, SMALL)
		position = Vector2(view.x - SMALL - 16, 100)
	queue_redraw()


## Where a world point lands, for a map of `span` metres centred on `mid`
## drawn in `area`.
func to_map(p: Vector3, mid: Vector2, span: float, area: Rect2) -> Vector2:
	return area.get_center() + (Vector2(p.x, p.z) - mid) / span * area.size.x


func _draw() -> void:
	if player == null:
		return
	var rect := Rect2(Vector2.ZERO, size)
	draw_style_box(frame, rect)
	var inner := rect.grow(-6)
	var me := Vector2(player.global_position.x, player.global_position.z)
	var mid := Vector2.ZERO if big else me
	var span := (big_span if big_span > 0.0 else map_span) if big else SPAN
	if map_tex != null and map_span > 0.0:
		var px := map_tex.get_size() / map_span
		var src := Rect2((mid - Vector2(span, span) / 2 + Vector2(map_span, map_span) / 2) * px, Vector2(span, span) * px)
		draw_texture_rect_region(map_tex, inner, src)
	else:
		span = 136.0 if big else SPAN
	for n in others:
		if is_instance_valid(n):
			var q := to_map(n.global_position, mid, span, inner)
			if inner.has_point(q):
				if str(n.get("request")) not in ["", "<null>"]:
					# Someone with a request for you: a bigger orange dot.
					draw_circle(q, 7.0, Color(1, 0.55, 0.2))
					draw_arc(q, 7.0, 0, TAU, 14, Color.WHITE, 2.0)
					continue
				draw_circle(q, 5.0 if big else 4.0, DOT)
				draw_arc(q, 5.0 if big else 4.0, 0, TAU, 12, Color(0.3, 0.25, 0.3, 0.6), 1.5)
	if big:
		var font := get_theme_default_font()
		for nm in names:
			var q := to_map(Vector3(nm[1], 0, nm[2]), mid, span, inner)
			var w := font.get_string_size(nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
			draw_string_outline(font, q - Vector2(w / 2, 0), nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 8, Color(0.25, 0.2, 0.3))
			draw_string(font, q - Vector2(w / 2, 0), nm[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
	# You: an arrow pointing the way you face.
	var at := to_map(player.global_position, mid, span, inner)
	var yaw: float = player.get("yaw") if player.get("yaw") != null else player.rotation.y
	var f := Vector2(-sin(yaw), -cos(yaw))
	var s := 13.0 if big else 11.0
	var pts := PackedVector2Array([at + f * s, at + f.rotated(2.5) * s * 0.8, at - f * s * 0.3, at + f.rotated(-2.5) * s * 0.8])
	draw_colored_polygon(pts, ME)
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color.WHITE, 2.5)
