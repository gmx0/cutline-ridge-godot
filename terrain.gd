extends RefCounted
## Heights belong to grid vertices; cardinal moves follow exact mesh edges.
const W := 13
const D := 11
const MAX_RISE := 0.56
const START := Vector2i(2, 5)
const EXIT := Vector2i(10, 5)
const DIRS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var heights := PackedFloat32Array()

func reset() -> void:
	heights.resize(W * D)
	heights.fill(0.0)
	for z in range(1, D):
		for x in range(5, 8):
			heights[z * W + x] = 3.0

func valid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < W and c.y < D

func height_at(c: Vector2i) -> float:
	return heights[c.y * W + c.x]

func point(c: Vector2i) -> Vector3:
	return Vector3(c.x, height_at(c), c.y)

func cut(c: Vector2i) -> bool:
	if not valid(c) or height_at(c) < 2.0:
		return false
	heights[c.y * W + c.x] = 1.0 if c.x == 6 else 0.5
	return true

func leg(a: Vector2i, b: Vector2i) -> float:
	var rise := absf(height_at(a) - height_at(b))
	return sqrt(1.0 + rise * rise) * (1.0 + 0.4 * rise)

func route(start: Vector2i, goal: Vector2i) -> Dictionary:
	if not valid(start) or not valid(goal):
		return {}
	var open: Array[Vector2i] = [start]
	var costs: Dictionary = {start: 0.0}
	var parents: Dictionary = {}
	while not open.is_empty():
		var pick := 0
		for i in range(1, open.size()):
			if costs[open[i]] < costs[open[pick]]:
				pick = i
		var c: Vector2i = open.pop_at(pick)
		if c == goal:
			var points: Array[Vector2i] = [c]
			while c != start:
				c = parents[c]
				points.push_front(c)
			return {"points": points, "cost": costs[goal]}
		for dir: Vector2i in DIRS:
			var next := c + dir
			if not valid(next) or absf(height_at(c) - height_at(next)) > MAX_RISE:
				continue
			var cost: float = costs[c] + leg(c, next)
			if cost < float(costs.get(next, INF)):
				costs[next] = cost
				parents[next] = c
				if not open.has(next):
					open.append(next)
	return {}
