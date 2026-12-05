extends Sprite2D

# 大陆 POI：图标按屏幕像素固定大小，状态与地形素材分离。
var camera: Camera2D
var target: Sprite2D
var anchor := Vector2.ZERO
var kind := "town"
var available := false
var minor := false
var active := false
var hovered := false
var ring: Sprite2D
var echo: Sprite2D
var _time := 0.0


func configure(cam: Camera2D, pin: Sprite2D, at: Vector2, icon_kind: String, unlocked: bool, is_minor: bool) -> void:
	camera = cam
	target = pin
	anchor = at
	kind = icon_kind
	available = unlocked
	minor = is_minor
	centered = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture = _paint_icon(kind, available)
	z_index = 8
	ring = Sprite2D.new()
	ring.texture = _paint_ring(available)
	ring.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ring.z_index = -1
	add_child(ring)
	if available:
		echo = Sprite2D.new()
		echo.texture = ring.texture
		echo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		echo.z_index = -2
		add_child(echo)
	add_to_group("map_poi")


func set_active(value: bool) -> void:
	active = value


func _process(delta: float) -> void:
	if camera == null:
		return
	visible = active and (not minor or camera.zoom.x >= 1.55)
	if not visible:
		return
	_time += delta
	var zoom := camera.zoom.x
	if target != null and target.texture != null:
		var half_h := target.texture.get_height() * target.scale.y * 0.5
		anchor = target.position - Vector2(0.0, half_h)
		position = anchor + Vector2(0.0, -18.0 / zoom)
	else:
		position = anchor
	# 图标和热区始终维持屏幕尺寸；悬停只放大图标，不改变建筑本身比例。
	scale = Vector2.ONE / zoom * (1.2 if hovered else 1.0)
	var wave := sin(_time * 2.6)
	ring.scale = Vector2.ONE * (1.0 + wave * 0.045) if available else Vector2.ONE
	ring.modulate = Color(1, 1, 1, (0.68 + wave * 0.18) if available or hovered else 0.28)
	if echo != null:
		var phase := fmod(_time, 1.6) / 1.6
		echo.scale = Vector2.ONE * (0.85 + phase * 0.65)
		echo.modulate = Color(1, 1, 1, (1.0 - phase) * 0.46)


func _paint_icon(icon_kind: String, unlocked: bool) -> Texture2D:
	var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var edge := Color(0.12, 0.12, 0.13)
	var color := Color(1.0, 0.76, 0.25) if unlocked else Color(0.53, 0.57, 0.59)
	var light := Color(1.0, 0.91, 0.56) if unlocked else Color(0.72, 0.75, 0.75)
	match icon_kind:
		"town":
			_rect(image, 3, 2, 2, 14, edge)
			_rect(image, 4, 3, 1, 12, light)
			_rect(image, 5, 2, 10, 8, edge)
			_rect(image, 6, 3, 8, 6, color)
			_rect(image, 12, 7, 3, 3, Color(0, 0, 0, 0))
			_rect(image, 2, 15, 5, 2, edge)
		"village":
			for y in range(3, 9):
				var half := 8 - absi(6 - y)
				_rect(image, 9 - half, y, half * 2 + 1, 1, edge)
			_rect(image, 5, 5, 9, 3, color)
			_rect(image, 4, 8, 11, 8, edge)
			_rect(image, 5, 9, 9, 6, light)
			_rect(image, 8, 11, 3, 5, edge)
		"cave":
			for y in range(3, 16):
				var half := mini(8, 3 + int((y - 3) * 0.55))
				_rect(image, 9 - half, y, half * 2 + 1, 1, edge)
			_rect(image, 6, 9, 7, 7, color)
			_rect(image, 7, 10, 5, 6, edge)
		"water":
			for row in range(3):
				var y := 5 + row * 4
				for x in range(2, 16):
					if (x + row * 2) % 6 in [0, 1, 2]:
						image.set_pixel(x, y, edge)
						if y + 1 < 18:
							image.set_pixel(x, y + 1, color)
		"camp":
			for y in range(4, 15):
				var half := int((y - 4) * 0.65)
				_rect(image, 9 - half, y, half * 2 + 1, 1, edge)
				if y > 6 and half > 2:
					_rect(image, 10 - half, y, half * 2 - 1, 1, color)
			_rect(image, 8, 10, 3, 5, edge)
		_:
			# 副本与遗迹使用硬边菱形，不和城镇旗混淆。
			for y in range(1, 17):
				var half := 8 - absi(8 - y)
				if half > 0:
					_rect(image, 9 - half, y, half * 2 + 1, 1, edge)
			for y in range(4, 14):
				var half := 5 - absi(8 - y)
				if half > 0:
					_rect(image, 9 - half, y, half * 2 + 1, 1, color)
			_rect(image, 8, 6, 2, 5, light)
	return ImageTexture.create_from_image(image)


func _paint_ring(unlocked: bool) -> Texture2D:
	var image := Image.create(28, 28, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var edge := Color(0.15, 0.12, 0.08, 0.85)
	var color := Color(1.0, 0.75, 0.24, 0.95) if unlocked else Color(0.48, 0.51, 0.52, 0.75)
	for y in range(28):
		for x in range(28):
			var dx := absf(x - 13.5)
			var dy := absf(y - 13.5)
			var radius := maxf(dx, dy) + minf(dx, dy) * 0.35
			if radius >= 11.0 and radius < 12.6:
				image.set_pixel(x, y, edge)
			elif radius >= 9.8 and radius < 11.0:
				image.set_pixel(x, y, color)
	return ImageTexture.create_from_image(image)


func _rect(image: Image, x: int, y: int, width: int, height: int, color: Color) -> void:
	image.fill_rect(Rect2i(x, y, width, height), color)
