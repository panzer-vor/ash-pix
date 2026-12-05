class_name ClickMarker
extends RefCounted

## 各地图共用的点地落点环。素材是 CC0 的暖色像素冲击环，贴在地面上播一次就消失。

const SHEET := "res://assets/fx/click-ring-ember.png"
const FRAME_SIZE := 32
const FRAME_COUNT := 8
const FPS := 14.0
## 32 像素环在地面上的直径（米）。比旧的实心黄片略大，中心是空的，不挡角色身体。
const GROUND_DIAMETER := 0.9

static var _frames: SpriteFrames


static func frames() -> SpriteFrames:
	if _frames != null:
		return _frames
	var tex := load(SHEET) as Texture2D
	var sf := SpriteFrames.new()
	sf.add_animation(&"pop")
	sf.set_animation_loop(&"pop", false)
	sf.set_animation_speed(&"pop", FPS)
	for i in FRAME_COUNT:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
		sf.add_frame(&"pop", atlas)
	_frames = sf
	return sf


static func make_ground() -> Ground:
	return Ground.new()


static func make_flat() -> Flat:
	return Flat.new()


class Ground extends AnimatedSprite3D:
	func _ready() -> void:
		sprite_frames = ClickMarker.frames()
		animation = &"pop"
		centered = true
		axis = Vector3.AXIS_Y
		pixel_size = ClickMarker.GROUND_DIAMETER / float(ClickMarker.FRAME_SIZE)
		texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		shaded = false
		alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		modulate = Color(1.18, 1.04, 0.78)
		visible = false
		animation_finished.connect(_hide)


	func show_at(world: Vector3) -> void:
		position = world
		visible = true
		stop()
		frame = 0
		frame_progress = 0.0
		play(&"pop")


	func _hide() -> void:
		visible = false


class Flat extends AnimatedSprite2D:
	func _ready() -> void:
		sprite_frames = ClickMarker.frames()
		animation = &"pop"
		centered = true
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		z_index = -1
		visible = false
		animation_finished.connect(_hide)


	func show_at(point: Vector2) -> void:
		position = point
		visible = true
		stop()
		frame = 0
		frame_progress = 0.0
		play(&"pop")


	func _hide() -> void:
		visible = false
