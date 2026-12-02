extends Node3D
const Terrain = preload("res://terrain.gd")
const SPEED := 2.7
const START_FUEL := 11.0
const NONE := Vector2i(-1, -1)
const TEAL := Color("#72efc5")
const GOLD := Color("#ffc270")
const RED := Color("#ff807c")
var land := Terrain.new()
var ground := MeshInstance3D.new()
var contours := MeshInstance3D.new()
var cut_points := MeshInstance3D.new()
var trail := MeshInstance3D.new()
var marker := MeshInstance3D.new()
var camera := Camera3D.new()
var crawler := Node3D.new()
var station := Node3D.new()
var hud: Label
var status: Label
var banner: Label
var at: Vector2i
var hovered := NONE
var selected := true
var grading := false
var delivered := false
var charges := 3
var fuel := START_FUEL
var queue: Array[Vector2i] = []
var progress := 0.0
var turn := false

func _ready() -> void:
	var env := WorldEnvironment.new()
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("#0d1720")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#d5f2ff")
	sky.ambient_light_energy = 0.8
	env.environment = sky
	add_child(env)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-49, -32, 0)
	light.light_color = Color("#ffd5af")
	light.light_energy = 1.15
	add_child(light)
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17.0
	_set_camera()
	camera.make_current()
	box(self, Vector3(6, -0.41, 5), Vector3(12.13, 0.75, 10.13), Color("#202d38"))
	add_child(ground)
	add_child(contours)
	add_child(cut_points)
	add_child(trail)
	add_child(marker)
	marker.mesh = TorusMesh.new()
	marker.scale = Vector3(1.0, 0.16, 1.0)
	add_child(crawler)
	box(crawler, Vector3(0.0, 0.24, 0.0), Vector3(0.64, 0.38, 0.64), Color("#e38d47"))
	box(crawler, Vector3(0.0, 0.49, -0.04), Vector3(0.39, 0.21, 0.41), TEAL)
	for x: float in [-0.35, 0.35]:
		box(crawler, Vector3(x, 0.13, 0.0), Vector3(0.16, 0.24, 0.73), Color("#1c2630"))
	add_child(station)
	box(station, Vector3(0, 0.09, 0), Vector3(0.86, 0.17, 0.86), Color("#193946"))
	for x: float in [-0.31, 0.31]:
		box(station, Vector3(x, 0.50, 0.22), Vector3(0.10, 1.0, 0.11), TEAL)
	box(station, Vector3(0, 1.0, 0.22), Vector3(0.72, 0.13, 0.15), TEAL)
	_label_world(station, "RELAY", Vector3(0, 1.65, 0), TEAL)
	var gate := Node3D.new()
	add_child(gate)
	gate.position = Vector3(6, 0, 0)
	_label_world(gate, "NORTH DETOUR", Vector3(0, 0.8, 0), GOLD)
	_make_hud()
	reset()

func _label_world(anchor: Node3D, caption: String, pos: Vector3, tint: Color) -> void:
	var plate := Label3D.new()
	plate.text = caption
	plate.position = pos
	plate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	plate.pixel_size = 0.009
	plate.font_size = 28
	plate.outline_size = 8
	plate.modulate = tint
	anchor.add_child(plate)

func _set_camera() -> void:
	if grading:
		camera.position = Vector3(6, 24, 5)
		camera.look_at(Vector3(6, 0, 5), Vector3.FORWARD if not turn else Vector3.BACK)
		return
	camera.position = Vector3(6, 15, 18) if not turn else Vector3(6, 15, -8)
	camera.look_at(Vector3(6, 0.0, 5))

func material(tint: Color, flat: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	if flat:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat

func box(owner_node: Node3D, pos: Vector3, size: Vector3, tint: Color) -> void:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	part.mesh = shape
	part.material_override = material(tint)
	owner_node.add_child(part)
	part.position = pos

func _make_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var frame := MarginContainer.new()
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_theme_constant_override("margin_left", 25)
	frame.add_theme_constant_override("margin_right", 25)
	frame.add_theme_constant_override("margin_top", 18)
	frame.add_theme_constant_override("margin_bottom", 16)
	var stack := VBoxContainer.new()
	frame.add_child(stack)
	banner = _label(stack, 30, Color("#f3f9fa"))
	banner.text = "CUTLINE RIDGE"
	hud = _label(stack, 17, TEAL)
	_label(stack, 14, Color("#afc5d0")).text = "Deliver the survey crawler to the green relay. The north detour costs more fuel than you have."
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(spacer)
	status = _label(stack, 17, GOLD)
	_label(stack, 14, Color("#afc5d0")).text = "LMB select  •  RMB drive  •  G grade mode / LMB cut  •  Tab reverse view  •  R restart"
	for control in [frame, stack, banner, hud, status, spacer, stack.get_child(2), stack.get_child(5)]:
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _label(stack: VBoxContainer, px: int, tint: Color) -> Label:
	var label := Label.new()
	stack.add_child(label)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_color_override("font_shadow_color", Color("#0a121a"))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	return label

func reset() -> void:
	land.reset()
	at = Terrain.START
	station.position = land.point(Terrain.EXIT)
	crawler.position = land.point(at)
	charges = 3
	fuel = START_FUEL
	progress = 0.0
	queue.clear()
	delivered = false
	grading = false
	selected = true
	hovered = NONE
	turn = false
	_set_camera()
	status.text = "Start here: hover over the relay to preview the drive. Cut three ridge points in a straight line."
	_rebuild()
	_refresh()

func _triangles(x: int, z: int) -> Array[Vector3]:
	var a := land.point(Vector2i(x, z))
	var b := land.point(Vector2i(x + 1, z))
	var c := land.point(Vector2i(x, z + 1))
	var d := land.point(Vector2i(x + 1, z + 1))
	return [a, b, c, b, d, c]

func _rebuild() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(Terrain.D - 1):
		for x in range(Terrain.W - 1):
			for p in _triangles(x, z):
				var tint := Color("#304d53").lerp(Color("#bc7155"), p.y / 3.0)
				if p.y > 0.1 and p.y < 1.1:
					tint = Color("#887e54")
				surface.set_color(tint.darkened(0.10 * ((x + z) % 2)))
				surface.add_vertex(p)
	surface.generate_normals()
	ground.mesh = surface.commit()
	var mat := material(Color.WHITE)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	ground.material_override = mat
	var grid := ImmediateMesh.new()
	grid.surface_begin(Mesh.PRIMITIVE_LINES, material(Color("#34474c"), true))
	for z in range(Terrain.D):
		for x in range(Terrain.W):
			var cell := Vector2i(x, z)
			for n: Vector2i in [Vector2i(x + 1, z), Vector2i(x, z + 1)]:
				if land.valid(n):
					grid.surface_add_vertex(land.point(cell) + Vector3.UP * 0.015)
					grid.surface_add_vertex(land.point(n) + Vector3.UP * 0.015)
	grid.surface_end()
	contours.mesh = grid
	var handles := ImmediateMesh.new()
	for z in range(1, Terrain.D):
		for x in range(5, 8):
			var p := land.point(Vector2i(x, z)) + Vector3.UP * 0.06
			if p.y < 2.0:
				continue
			handles.surface_begin(Mesh.PRIMITIVE_LINES, material(GOLD, true))
			for offset: Vector3 in [Vector3.LEFT, Vector3.FORWARD]:
				handles.surface_add_vertex(p + offset * 0.14)
				handles.surface_add_vertex(p - offset * 0.14)
			handles.surface_end()
	cut_points.mesh = handles

func _pick(screen: Vector2) -> Vector2i:
	var origin := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var distance := INF
	var result := NONE
	for z in range(Terrain.D - 1):
		for x in range(Terrain.W - 1):
			var t := _triangles(x, z)
			for i in [0, 3]:
				var hit: Variant = Geometry3D.ray_intersects_triangle(origin, dir, t[i], t[i + 1], t[i + 2])
				if hit is Vector3 and origin.distance_squared_to(hit) < distance:
					distance = origin.distance_squared_to(hit)
					result = Vector2i(roundi(hit.x), roundi(hit.z))
	return result

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_R: reset()
			KEY_TAB:
				turn = not turn
				_set_camera()
				hovered = NONE
			KEY_G:
				if not delivered and queue.is_empty():
					grading = not grading
					hovered = NONE
					_set_camera()
					status.text = "Grade mode: click an orange ridge point. Cut three in one row for a pass." if grading else "Drive mode: right-click a destination."
		_refresh()
	if event is InputEventMouseMotion:
		hovered = _pick(event.position)
		_refresh()
	if not event is InputEventMouseButton or not event.pressed or delivered:
		return
	var target := _pick(event.position)
	if event.button_index == MOUSE_BUTTON_LEFT and grading:
		if not queue.is_empty():
			status.text = "Wait for the crawler to stop."
		elif charges <= 0:
			status.text = "No cuts left. Press R to try another line."
		elif land.cut(target):
			charges -= 1
			_rebuild()
			hovered = _pick(event.position)
			status.text = "Ridge lowered. Press G to drive, or keep cutting."
		else:
			status.text = "Choose an untouched orange ridge point. No cut spent."
	elif event.button_index == MOUSE_BUTTON_LEFT:
		selected = target == at or event.position.distance_to(camera.unproject_position(crawler.position + Vector3.UP * 0.4)) < 27.0
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if grading:
			status.text = "Press G to exit grade mode before driving."
		elif not selected:
			status.text = "Left-click the crawler to select it."
		elif not queue.is_empty():
			status.text = "Wait for the crawler to finish this order."
		else:
			var plan := land.route(at, target)
			if plan.is_empty():
				status.text = "No drivable route. Grade the ridge or choose another point."
			elif float(plan.cost) > fuel + 0.001:
				status.text = "Not enough fuel for that route. Cut a shorter pass."
			elif target != at:
				queue.assign(plan.points)
				queue.pop_front()
				status.text = "Order accepted. Crossing slope takes longer than flat ground."
	_refresh()

func _process(delta: float) -> void:
	var remaining := delta * SPEED
	while remaining > 0.0 and not queue.is_empty():
		var next := queue[0]
		var length := land.leg(at, next)
		var spent := minf(remaining, length - progress)
		remaining -= spent
		progress += spent
		fuel = maxf(0.0, fuel - spent)
		crawler.position = land.point(at).lerp(land.point(next), progress / length)
		if progress >= length - 0.00001:
			at = next
			queue.pop_front()
			progress = 0.0
			crawler.position = land.point(at)
			if at == Terrain.EXIT and queue.is_empty():
				delivered = true
				status.text = "DELIVERED. Survey complete with %.1f fuel left. Press R to play again." % fuel
		if queue.is_empty() or Engine.get_process_frames() % 6 == 0:
			_refresh()

func _refresh() -> void:
	var mode := "GRADE" if grading else ("DRIVE" if selected else "SELECT CRAWLER")
	if delivered:
		mode = "SURVEY COMPLETE"
	var summary := "%s   /   CUTS %d   /   FUEL %.1f" % [mode, charges, fuel]
	var points: Array[Vector2i] = []
	var tint := TEAL
	if not queue.is_empty():
		points.assign(queue)
	elif selected and not grading and not delivered and land.valid(hovered):
		var plan := land.route(at, hovered)
		if not plan.is_empty():
			points.assign(plan.points)
			points.pop_front()
			if float(plan.cost) > fuel + 0.001:
				tint = RED
			summary += "   /   ROUTE %.1f" % float(plan.cost)
		else:
			tint = RED
			summary += "   /   BLOCKED"
	hud.text = summary
	cut_points.visible = grading
	marker.visible = land.valid(hovered) and grading
	if marker.visible:
		marker.position = land.point(hovered) + Vector3.UP * 0.06
		marker.material_override = material(GOLD if land.height_at(hovered) > 2.0 and charges > 0 else RED, true)
	trail.visible = not points.is_empty()
	if trail.visible:
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES, material(tint, true))
		var last := crawler.position + Vector3.UP * 0.08
		for p: Vector2i in points:
			var end := land.point(p) + Vector3.UP * 0.08
			im.surface_add_vertex(last)
			im.surface_add_vertex(end)
			last = end
		im.surface_end()
		trail.mesh = im
