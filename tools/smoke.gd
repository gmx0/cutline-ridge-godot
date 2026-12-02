extends SceneTree

var failures := 0
var view: SubViewport
var game: Node3D

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	view.push_input(event, true)

func click(button: MouseButton, cell: Vector2i) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = button
	event.position = game.camera.unproject_position(game.land.point(cell))
	view.push_input(event, true)

func hover(cell: Vector2i) -> void:
	var event := InputEventMouseMotion.new()
	event.position = game.camera.unproject_position(game.land.point(cell))
	view.push_input(event, true)

func run() -> void:
	view = SubViewport.new()
	view.size = Vector2i(1000, 680)
	root.add_child(view)
	game = (load("res://ridge.tscn") as PackedScene).instantiate()
	view.add_child(game)
	await process_frame
	var start := Vector2i(2, 5)
	var goal := Vector2i(10, 5)
	var detour: Dictionary = game.land.route(start, goal)
	check(detour.get("points", []).size() == 19 and is_equal_approx(float(detour.get("cost", -1)), 18.0), "Intact ridge forces the 18-leg north detour")
	hover(goal)
	check(game.hovered == goal and "ROUTE 18.0" in game.hud.text, "Projected hover previews the exact detour")
	click(MOUSE_BUTTON_RIGHT, goal)
	check(game.queue.is_empty() and "Not enough fuel" in game.status.text and game.fuel == 11.0, "Unaffordable order rejected without spending fuel")
	click(MOUSE_BUTTON_LEFT, goal)
	check(not game.selected, "Clicking away clears selection")
	click(MOUSE_BUTTON_LEFT, start)
	check(game.selected, "Clicking crawler selects it")
	key(KEY_G)
	click(MOUSE_BUTTON_LEFT, start)
	check(game.charges == 3, "Invalid cut does not consume charge")
	for x in range(5, 8):
		click(MOUSE_BUTTON_LEFT, Vector2i(x, 5))
		check(game.charges == 7 - x, "Screen click edits intended ridge point x=%d" % x)
		if x == 5:
			click(MOUSE_BUTTON_LEFT, Vector2i(x, 5))
			check(game.charges == 2, "Repeated cut does not consume charge")
	var pass_route: Dictionary = game.land.route(start, goal)
	var expected := 4.0 + 4.0 * sqrt(1.25) * 1.2
	check(pass_route.get("points", []).size() == 9 and is_equal_approx(float(pass_route.get("cost", -1)), expected), "Grading creates an eight-leg route with slope cost")
	key(KEY_G)
	key(KEY_TAB)
	hover(goal)
	check(game.turn and game.hovered == goal and "ROUTE 9.4" in game.hud.text, "Reverse camera still previews correct terrain")
	click(MOUSE_BUTTON_RIGHT, goal)
	check(game.queue.size() == 8, "Reissued order uses the new pass")
	var seen := {}
	for n in range(360):
		await process_frame
		seen[game.at] = true
		if game.delivered:
			break
	check(game.delivered and game.at == goal and game.queue.is_empty(), "Crawler completes the route with no more input")
	check(seen.has(Vector2i(6, 5)), "Crawler really traverses the lowered ridge")
	check(game.crawler.position.is_equal_approx(game.land.point(goal)), "Crawler rests on the mesh at destination")
	check(is_equal_approx(game.fuel, 11.0 - expected), "Fuel spent reflects exact graded-route cost")
	key(KEY_R)
	check(not game.delivered and not game.turn and game.at == start and game.charges == 3 and game.fuel == 11.0 and game.land.height_at(Vector2i(6, 5)) == 3.0, "Restart restores terrain, camera, crawler, fuel and charges")
	print("CUTLINE_SMOKE_%s failures=%d" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(0 if failures == 0 else 1)
