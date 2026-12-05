extends RefCounted
class_name WalkGrid

## RPG Maker 风格格子碰撞：一格能走 / 不能走，点地走 BFS。
const CELL := 16

var origin := Vector2.ZERO
var width := 0
var height := 0
## 1 = 可走，0 = 不可走
var passable := PackedByteArray()


func setup(world_min: Vector2, world_max: Vector2, default_walkable := false) -> void:
	origin = world_min
	width = maxi(ceili((world_max.x - world_min.x) / float(CELL)), 1)
	height = maxi(ceili((world_max.y - world_min.y) / float(CELL)), 1)
	passable.resize(width * height)
	passable.fill(1 if default_walkable else 0)


func world_to_cell(p: Vector2) -> Vector2i:
	return Vector2i(
		clampi(int(floor((p.x - origin.x) / float(CELL))), 0, width - 1),
		clampi(int(floor((p.y - origin.y) / float(CELL))), 0, height - 1)
	)


func cell_center(c: Vector2i) -> Vector2:
	return origin + Vector2((float(c.x) + 0.5) * float(CELL), (float(c.y) + 0.5) * float(CELL))


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func idx(c: Vector2i) -> int:
	return c.y * width + c.x


func is_passable(c: Vector2i) -> bool:
	if not in_bounds(c):
		return false
	return passable[idx(c)] != 0


func is_passable_world(p: Vector2) -> bool:
	return is_passable(world_to_cell(p))


func set_cell(c: Vector2i, walk: bool) -> void:
	if not in_bounds(c):
		return
	passable[idx(c)] = 1 if walk else 0


func fill_rect(rect: Rect2, walk: bool) -> void:
	var x0 := clampi(int(floor((rect.position.x - origin.x) / float(CELL))), 0, width - 1)
	var y0 := clampi(int(floor((rect.position.y - origin.y) / float(CELL))), 0, height - 1)
	var x1 := clampi(int(floor((rect.end.x - origin.x - 0.001) / float(CELL))), 0, width - 1)
	var y1 := clampi(int(floor((rect.end.y - origin.y - 0.001) / float(CELL))), 0, height - 1)
	if x1 < x0 or y1 < y0:
		return
	var v := 1 if walk else 0
	for y in range(y0, y1 + 1):
		var row := y * width
		for x in range(x0, x1 + 1):
			passable[row + x] = v


## 以圆心半径盖住的格子标为不可走（或可走）。
func stamp_circle(center: Vector2, radius: float, walk: bool) -> void:
	if radius <= 0.0:
		return
	var r2 := radius * radius
	var min_c := world_to_cell(center - Vector2(radius, radius))
	var max_c := world_to_cell(center + Vector2(radius, radius))
	var v := 1 if walk else 0
	for y in range(min_c.y, max_c.y + 1):
		for x in range(min_c.x, max_c.x + 1):
			var c := Vector2i(x, y)
			if not in_bounds(c):
				continue
			if cell_center(c).distance_squared_to(center) <= r2:
				passable[idx(c)] = v


## 沿折线用圆盘刷可走/阻挡（路廊、河岸）。
func stamp_polyline(points: Array, radius: float, walk: bool, step := 8.0) -> void:
	if points.size() < 2 or radius <= 0.0:
		return
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var dist := a.distance_to(b)
		var n := maxi(ceili(dist / step), 1)
		for k in n + 1:
			stamp_circle(a.lerp(b, float(k) / float(n)), radius, walk)


func nearest_passable(c: Vector2i, max_r := 12) -> Vector2i:
	if is_passable(c):
		return c
	for r in range(1, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := Vector2i(c.x + dx, c.y + dy)
				if is_passable(n):
					return n
	return c


## 四向 BFS。返回含起点的格子路径；失败为空数组。
func find_path(start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	start = nearest_passable(start)
	goal = nearest_passable(goal)
	var empty: Array[Vector2i] = []
	if not is_passable(start) or not is_passable(goal):
		return empty
	if start == goal:
		return [start]
	var came := {}
	var q: Array[Vector2i] = [start]
	came[start] = start
	var head := 0
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < q.size():
		var cur: Vector2i = q[head]
		head += 1
		if cur == goal:
			break
		for d in dirs:
			var n: Vector2i = cur + d
			if came.has(n) or not is_passable(n):
				continue
			came[n] = cur
			q.append(n)
	if not came.has(goal):
		return empty
	var path: Array[Vector2i] = []
	var step := goal
	while true:
		path.push_front(step)
		if step == start:
			break
		step = came[step]
	return path
