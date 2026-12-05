extends Node2D

const SPEED := 220.0
const STRIDE := 16.0
const FRAME_COUNT := 8
const DIRS: Array[String] = [
	"east", "south-east", "south", "south-west",
	"west", "north-west", "north", "north-east",
]

var target := Vector2.ZERO
var moving := false
var carry := 0.0
var frame_index := 0
var facing := "south"
var frozen := false
# 后退时保持朝向，别转身
var hold_facing := false
# 兼容旧接口：无格子时仍可被场景写入，但优先走 WalkGrid。
var blocks: Array[Vector3] = []
var bound_min := Vector2(48, 48)
var bound_max := Vector2(912, 592)
var road_lines: Array = []
var road_hw := 46.0
var extra_blocked := Callable()
var trail := PackedVector2Array()
## 格子地图（RPG Maker 风格）。有格子时点地走 BFS，站位吸附格心。
var grid: WalkGrid = null
var _path: Array[Vector2i] = []
var _path_i := 0

var _sprite: AnimatedSprite2D


func _ready() -> void:
	_sprite = _make_sprite()
	add_child(_make_shadow())
	add_child(_sprite)


func set_blocks(list: Array[Vector3]) -> void:
	blocks = list


func set_bounds(min_x: float, max_x: float, min_y: float, max_y: float) -> void:
	bound_min = Vector2(min_x, min_y)
	bound_max = Vector2(max_x, max_y)


func set_road_corridors(lines: Array, hw: float) -> void:
	road_lines = lines
	road_hw = hw


func set_extra_blocked(test: Callable) -> void:
	extra_blocked = test


func set_grid(g: WalkGrid) -> void:
	grid = g
	snap_to_grid()


func snap_to_grid() -> void:
	if grid == null:
		return
	var c := grid.nearest_passable(grid.world_to_cell(position))
	position = grid.cell_center(c)


func blocked(point: Vector2) -> bool:
	if grid != null:
		return not grid.is_passable_world(point)
	if point.x < bound_min.x or point.x > bound_max.x:
		return true
	if point.y < bound_min.y or point.y > bound_max.y:
		return true
	if not road_lines.is_empty() and not _point_in_road(point):
		return true
	if extra_blocked.is_valid() and bool(extra_blocked.call(point)):
		return true
	for block in blocks:
		if point.distance_to(Vector2(block.x, block.y)) < block.z:
			return true
	return false


func _point_in_road(point: Vector2) -> bool:
	for line in road_lines:
		for i in range(line.size() - 1):
			var a: Vector2 = line[i]
			var b: Vector2 = line[i + 1]
			var d := b - a
			var l2 := d.length_squared()
			if l2 < 0.01:
				continue
			var t := clampf((point - a).dot(d) / l2, 0.0, 1.0)
			if point.distance_to(a + d * t) <= road_hw:
				return true
	return false


func walk_to(where: Vector2) -> void:
	_remember(position)
	if grid != null:
		var start := grid.world_to_cell(position)
		var goal := grid.nearest_passable(grid.world_to_cell(where))
		_path = grid.find_path(start, goal)
		_path_i = 0
		if _path.is_empty():
			moving = false
			return
		# 已在起点，从下一格开始
		if _path.size() > 1:
			_path_i = 1
		target = grid.cell_center(_path[_path_i])
		moving = position.distance_to(target) > 1.0 or _path_i < _path.size() - 1
		return
	target = where
	moving = position.distance_to(target) > 4.0


func retreat_spot(away_from: Vector2) -> Vector2:
	for i in range(trail.size() - 1, -1, -1):
		var point: Vector2 = trail[i]
		if point.distance_to(away_from) >= 72.0 and not blocked(point):
			return point
	if grid != null:
		var here := grid.world_to_cell(position)
		var best := position
		var best_d := -1.0
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var n := Vector2i(here.x + dx, here.y + dy)
				if not grid.is_passable(n):
					continue
				var p := grid.cell_center(n)
				var d := p.distance_to(away_from)
				if d >= 72.0 and d > best_d:
					best_d = d
					best = p
		return best
	var away := position - away_from
	if away.length_squared() < 1.0:
		away = Vector2(0, 1)
	var back := position + away.normalized() * 80.0
	if blocked(back):
		return position
	return back


func _remember(point: Vector2) -> void:
	if not trail.is_empty() and trail[trail.size() - 1].distance_squared_to(point) < 1024.0:
		return
	trail.append(point)
	if trail.size() > 16:
		trail.remove_at(0)


func _process(delta: float) -> void:
	if frozen:
		return
	if not moving:
		_sprite.frame = 0
		frame_index = 0
		carry = 0.0
		return
	if grid != null:
		_process_grid(delta)
		return
	_process_free(delta)


func _process_grid(delta: float) -> void:
	if _path.is_empty() or _path_i >= _path.size():
		moving = false
		_sprite.frame = 0
		frame_index = 0
		return
	target = grid.cell_center(_path[_path_i])
	var to := target - position
	if to.length() <= 1.5:
		position = target
		_remember(position)
		if _path_i >= _path.size() - 1:
			moving = false
			_sprite.frame = 0
			frame_index = 0
			carry = 0.0
			return
		_path_i += 1
		target = grid.cell_center(_path[_path_i])
		to = target - position
	var step := to.limit_length(SPEED * delta)
	position += step
	_remember(position)
	if not hold_facing:
		_face(step.x, step.y)
	carry += step.length()
	while carry >= STRIDE:
		carry -= STRIDE
		frame_index = (frame_index + 1) % FRAME_COUNT
		_sprite.frame = frame_index


func _process_free(delta: float) -> void:
	var to := target - position
	if to.length() < 4.0:
		if blocked(target):
			moving = false
			_sprite.frame = 0
			frame_index = 0
			return
		position = target
		moving = false
		_sprite.frame = 0
		frame_index = 0
		return
	var pos := position
	var budget := minf(SPEED * delta, to.length())
	while budget > 0.01:
		var piece := minf(4.0, budget)
		var rest := target - pos
		if rest.length() < 4.0:
			break
		var next := _slide(pos, rest.normalized() * piece)
		if next.distance_to(pos) <= 0.01:
			break
		pos = next
		budget -= piece
	var moved := pos - position
	if moved.length() <= 0.01:
		moving = false
		_sprite.frame = 0
		frame_index = 0
		carry = 0.0
		return
	position = pos
	_remember(position)
	if not hold_facing:
		_face(moved.x, moved.y)
	carry += moved.length()
	while carry >= STRIDE:
		carry -= STRIDE
		frame_index = (frame_index + 1) % FRAME_COUNT
		_sprite.frame = frame_index
	if position.distance_to(target) < 4.0:
		moving = false
		_sprite.frame = 0
		frame_index = 0


func _slide(from: Vector2, step: Vector2) -> Vector2:
	var direct := from + step
	if not blocked(direct):
		return direct
	var best := from
	var best_dist := from.distance_to(target)
	var along_x := from + Vector2(step.x, 0.0)
	if not blocked(along_x):
		var dist_x := along_x.distance_to(target)
		if dist_x < best_dist - 0.4:
			best = along_x
			best_dist = dist_x
	var along_y := from + Vector2(0.0, step.y)
	if not blocked(along_y):
		var dist_y := along_y.distance_to(target)
		if dist_y < best_dist - 0.4:
			best = along_y
	return best


func face(dir_name: String) -> void:
	if not DIRS.has(dir_name):
		return
	facing = dir_name
	if _sprite != null and _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(dir_name):
		_sprite.animation = dir_name
		_sprite.frame = frame_index


## 剧情用一次性短动画（播完回原朝向站立）。folder 形如 res://assets/kaz-green/anim-nod-north
func play_oneshot(folder: String, fps := 8.0) -> float:
	if _sprite == null or _sprite.sprite_frames == null:
		return 0.0
	var frames := SpriteFrames.new()
	frames.add_animation("oneshot")
	frames.set_animation_loop("oneshot", false)
	frames.set_animation_speed("oneshot", fps)
	var added := 0
	for i in 16:
		var path := "%s/%d.png" % [folder, i]
		if not ResourceLoader.exists(path):
			break
		frames.add_frame("oneshot", load(path))
		added += 1
	if added <= 0:
		return 0.0
	_sprite.sprite_frames = frames
	_sprite.animation = "oneshot"
	_sprite.frame = 0
	_sprite.play("oneshot")
	var dur := float(added) / maxf(fps, 0.1)
	get_tree().create_timer(dur).timeout.connect(_restore_walk_frames, CONNECT_ONE_SHOT)
	return dur


func _restore_walk_frames() -> void:
	if _sprite == null:
		return
	var rebuilt := _make_sprite()
	_sprite.sprite_frames = rebuilt.sprite_frames
	rebuilt.free()
	if _sprite.sprite_frames.has_animation(facing):
		_sprite.animation = facing
	_sprite.frame = 0
	_sprite.stop()


func _face(dx: float, dy: float) -> void:
	# 屏幕右是东，屏幕下是南，和走路图一致
	var step := roundi(atan2(dy, dx) / (PI / 4.0))
	var index := ((step % 8) + 8) % 8
	var dir_name: String = DIRS[index]
	if facing == dir_name:
		return
	face(dir_name)


func _make_sprite() -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	for dir_name in DIRS:
		frames.add_animation(dir_name)
		frames.set_animation_loop(dir_name, true)
		frames.set_animation_speed(dir_name, 0.0)
		for i in FRAME_COUNT:
			var texture: Texture2D = load("res://assets/kaz-green/walk/walk-%s-%d.png" % [dir_name, i])
			frames.add_frame(dir_name, texture)
	var node := AnimatedSprite2D.new()
	node.sprite_frames = frames
	node.animation = facing
	node.frame = 0
	node.centered = true
	# 脚在图的偏下沿，原点放在脚上，好和树按脚排序
	node.offset = Vector2(0, -26)
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return node


func _make_shadow() -> Sprite2D:
	var image := Image.create(28, 12, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in 12:
		for x in 28:
			var nx := (float(x) - 13.5) / 13.5
			var ny := (float(y) - 5.5) / 5.5
			if nx * nx + ny * ny <= 1.0:
				image.set_pixel(x, y, Color(0, 0, 0, 0.35))
	var node := Sprite2D.new()
	node.texture = ImageTexture.create_from_image(image)
	node.centered = true
	node.position = Vector2(0, -2)
	node.z_index = -1
	return node
