extends Node

## 全局 UI 按钮交互反馈（Autoload）
## 灵感与基础音效来自 MIT 开源插件 ProgrammerOnCoffee/Button-Feedback，
## 扩展为监听场景树动态节点 + HD-2D 克制微抬/按压回弹/禁用轻抖 + 可选悬停微光扫过。

const HOVER_SFX_PATH := "res://assets/sfx/ui/button_hover.wav"
const DOWN_SFX_PATH := "res://assets/sfx/ui/button_down.wav"
const PRESS_SFX_PATH := "res://assets/sfx/ui/button_pressed.wav"
const VICTORY_COIN_SFX_PATH := "res://assets/sfx/battle/victory_coin.wav"
const COIN_ICON_PATH := "res://assets/ui/battle-icons/coin.png"
const SHINE_SHADER := preload("res://shaders/ui_shine.gdshader")
const EMOTE_PATHS := {
	"alert": "res://assets/ui/emotes/alert.png",
	"question": "res://assets/ui/emotes/question.png",
	"ellipsis": "res://assets/ui/emotes/ellipsis.png",
	"sweat": "res://assets/ui/emotes/sweat.png",
	"anger": "res://assets/ui/emotes/anger.png",
}
const EMOTE_ALIASES := {
	"!": "alert",
	"excl": "alert",
	"惊": "alert",
	"?": "question",
	"quest": "question",
	"问": "question",
	"...": "ellipsis",
	"dots": "ellipsis",
	"沉默": "ellipsis",
	"汗": "sweat",
	"怒": "anger",
}

# HD-2D 偏精致克制的反馈参数（避免过于卡通的大幅弹跳）
const HOVER_SCALE := 1.035
const PRESS_SCALE := 0.96
const HOVER_DURATION := 0.08
const PRESS_DURATION := 0.045
const RELEASE_DURATION := 0.10

const TINT_NORMAL := Color(1.0, 1.0, 1.0, 1.0)
const TINT_HOVER := Color(1.12, 1.09, 1.03, 1.0)
const TINT_PRESS := Color(0.92, 0.90, 0.88, 1.0)

const META_BOUND := &"_ui_fb_bound"
const META_TWEEN := &"_ui_fb_tween"
const META_SHAKE := &"_ui_fb_shake"
const META_SHINE_MAT := &"_ui_fb_shine_mat"
const META_SHINE_TWEEN := &"_ui_fb_shine_tw"

var _hover_player: AudioStreamPlayer
var _down_player: AudioStreamPlayer
var _press_player: AudioStreamPlayer
var _victory_coin_player: AudioStreamPlayer
var _toast_layer: CanvasLayer
var _victory_toast: Control
var _victory_tween: Tween
var _emote_cache: Dictionary = {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_hover_player = _make_player(HOVER_SFX_PATH, -14.0, 1.8)
	_down_player = _make_player(DOWN_SFX_PATH, -10.0, 1.6)
	_press_player = _make_player(PRESS_SFX_PATH, -9.0, 1.85)
	_victory_coin_player = _make_player(VICTORY_COIN_SFX_PATH, -5.0, 1.0)
	_toast_layer = CanvasLayer.new()
	_toast_layer.layer = 120
	add_child(_toast_layer)
	# 绑定当前已有按钮，并监听后续所有动态生成的按钮
	bind_recursive(get_tree().root)
	get_tree().node_added.connect(_on_node_added)


func _make_player(path: String, volume_db: float, pitch: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	player.volume_db = volume_db
	player.pitch_scale = pitch
	if ResourceLoader.exists(path):
		player.stream = load(path) as AudioStream
	add_child(player)
	return player


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		bind_button(node as BaseButton)


## 递归绑定指定子树内所有 BaseButton
func bind_recursive(root: Node) -> void:
	if root == null:
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is BaseButton:
			bind_button(cur as BaseButton)
		for child in cur.get_children():
			stack.append(child)


## 绑定单个按钮的音效与缓动反馈（幂等）
func bind_button(button: BaseButton) -> void:
	if button == null or not is_instance_valid(button):
		return
	if button.get_meta(META_BOUND, false):
		return
	if button.get_meta(&"no_ui_feedback", false):
		return
	button.set_meta(META_BOUND, true)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_sync_pivot(button)
	button.resized.connect(_sync_pivot.bind(button))
	button.mouse_entered.connect(_on_hover.bind(button))
	button.mouse_exited.connect(_on_unhover.bind(button))
	button.button_down.connect(_on_down.bind(button))
	button.button_up.connect(_on_up.bind(button))
	if not button.is_class("OptionButton"):
		button.pressed.connect(_on_pressed.bind(button))
	button.gui_input.connect(_on_gui_input.bind(button))


## 为重点按钮附加悬停淡金扫光（使用独立叠层，不干扰 StyleBoxFlat/Texture）
func attach_shine(button: BaseButton, color := Color(1.0, 0.94, 0.78, 1.0), intensity := 0.30) -> void:
	if button == null or not is_instance_valid(button):
		return
	if button.has_meta(META_SHINE_MAT):
		return
	button.clip_contents = true
	var mat := ShaderMaterial.new()
	mat.shader = SHINE_SHADER
	mat.set_shader_parameter("shine_color", color)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("progress", -0.5)
	var overlay := ColorRect.new()
	overlay.name = "_UiShineOverlay"
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.color = Color(1, 1, 1, 1)
	overlay.material = mat
	button.add_child(overlay)
	button.set_meta(META_SHINE_MAT, mat)


## 手动触发一次按钮扫光
func play_shine(button: BaseButton, duration := 0.42) -> void:
	if button == null or not is_instance_valid(button):
		return
	if not button.has_meta(META_SHINE_MAT):
		return
	var mat := button.get_meta(META_SHINE_MAT) as ShaderMaterial
	if mat == null:
		return
	var old_tw: Variant = button.get_meta(META_SHINE_TWEEN, null)
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	mat.set_shader_parameter("progress", -0.25)
	var tw := button.create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("progress", v), -0.25, 1.35, duration)
	button.set_meta(META_SHINE_TWEEN, tw)


func _sync_pivot(button: BaseButton) -> void:
	if is_instance_valid(button):
		button.pivot_offset = button.size * 0.5


func _allow_scale(button: BaseButton) -> bool:
	# 避开尺寸异常大（整屏热区等）或显式关闭缩放的按钮
	if not button.get_meta(&"ui_feedback_scale", true):
		return false
	return button.size.x <= 240.0 and button.size.y <= 140.0


func _tween_state(button: BaseButton, target_scale: float, target_tint: Color, duration: float) -> void:
	var old_tw: Variant = button.get_meta(META_TWEEN, null)
	if old_tw is Tween and (old_tw as Tween).is_valid():
		(old_tw as Tween).kill()
	var tw := button.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if _allow_scale(button):
		_sync_pivot(button)
		tw.tween_property(button, "scale", Vector2.ONE * target_scale, duration)
	tw.tween_property(button, "self_modulate", target_tint, duration)
	button.set_meta(META_TWEEN, tw)


func _on_hover(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.disabled or not button.can_process():
		return
	if _hover_player.stream != null:
		_hover_player.pitch_scale = _rng.randf_range(1.72, 1.88)
		_hover_player.play()
	_tween_state(button, HOVER_SCALE, TINT_HOVER, HOVER_DURATION)
	play_shine(button)


func _on_unhover(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	_tween_state(button, 1.0, TINT_NORMAL, RELEASE_DURATION)


func _on_down(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.disabled:
		return
	if _down_player.stream != null:
		_down_player.play()
	_tween_state(button, PRESS_SCALE, TINT_PRESS, PRESS_DURATION)


func _on_up(button: BaseButton) -> void:
	if not is_instance_valid(button):
		return
	var hovered := button.is_hovered() and not button.disabled
	_tween_state(button, HOVER_SCALE if hovered else 1.0, TINT_HOVER if hovered else TINT_NORMAL, RELEASE_DURATION)


func _on_pressed(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.disabled:
		return
	if _press_player.stream != null:
		_press_player.play()


func _on_gui_input(event: InputEvent, button: BaseButton) -> void:
	if not is_instance_valid(button) or not button.disabled:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_shake_disabled(button)


func _shake_disabled(button: BaseButton) -> void:
	var old_tw: Variant = button.get_meta(META_SHAKE, null)
	if old_tw is Tween and (old_tw as Tween).is_valid():
		return
	var base_x := button.position.x
	var tw := button.create_tween()
	tw.tween_property(button, "position:x", base_x - 2.0, 0.035)
	tw.tween_property(button, "position:x", base_x + 2.0, 0.045)
	tw.tween_property(button, "position:x", base_x - 1.0, 0.035)
	tw.tween_property(button, "position:x", base_x, 0.03)
	button.set_meta(META_SHAKE, tw)


## 统一 HD-2D 面板样式（深靛蓝灰半透明底 + 1px 暖象牙金细框 + 微投影）
func make_hd2d_box(
	bg := Color(0.06, 0.08, 0.13, 0.90),
	border := Color(0.84, 0.74, 0.50, 0.85),
	radius := 3,
	border_w := 1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	return sb


## 为任意 Control 添加四角精致暖金 L 形细折角装饰（不拦截点击）
func add_gold_corners(host: Control, color := Color(0.95, 0.85, 0.58, 0.92), arm := 5.0, inset := 3.0) -> void:
	if host == null:
		return
	var holder := Control.new()
	holder.name = "_Hd2dCorners"
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(holder)
	# 用 anchor 贴合四角，host 改尺寸时自动跟随
	var defs := [
		[0.0, 0.0, inset, inset, arm, 1.0],
		[0.0, 0.0, inset, inset, 1.0, arm],
		[1.0, 0.0, -inset - arm, inset, arm, 1.0],
		[1.0, 0.0, -inset - 1.0, inset, 1.0, arm],
		[0.0, 1.0, inset, -inset - 1.0, arm, 1.0],
		[0.0, 1.0, inset, -inset - arm, 1.0, arm],
		[1.0, 1.0, -inset - arm, -inset - 1.0, arm, 1.0],
		[1.0, 1.0, -inset - 1.0, -inset - arm, 1.0, arm],
	]
	for d in defs:
		var bar := ColorRect.new()
		bar.color = color
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = float(d[0])
		bar.anchor_right = float(d[0])
		bar.anchor_top = float(d[1])
		bar.anchor_bottom = float(d[1])
		bar.offset_left = float(d[2])
		bar.offset_top = float(d[3])
		bar.offset_right = float(d[2]) + float(d[4])
		bar.offset_bottom = float(d[3]) + float(d[5])
		holder.add_child(bar)


## 战斗胜利非阻断浮窗：显示「胜利」+ 金币图标与数值，不阻断地图操作，1.8s 后轻盈上浮淡出
func show_victory_banner(gold: int) -> void:
	if _victory_coin_player != null and _victory_coin_player.stream != null:
		_victory_coin_player.play()
	if _victory_tween != null and _victory_tween.is_valid():
		_victory_tween.kill()
	if _victory_toast != null and is_instance_valid(_victory_toast):
		_victory_toast.queue_free()
	var card := PanelContainer.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", make_hd2d_box(
		Color(0.06, 0.08, 0.13, 0.90),
		Color(0.92, 0.80, 0.50, 0.92),
		3, 1
	))
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 6)
	card.add_child(margin)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)
	var title := Label.new()
	title.text = "胜利"
	title.add_theme_font_size_override("font_size", 13)
	title.add_theme_color_override("font_color", Color(0.98, 0.92, 0.72))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(title)
	if gold > 0:
		var sep := ColorRect.new()
		sep.custom_minimum_size = Vector2(1, 12)
		sep.color = Color(0.84, 0.74, 0.50, 0.45)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(sep)
		var coin_box := HBoxContainer.new()
		coin_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin_box.add_theme_constant_override("separation", 4)
		row.add_child(coin_box)
		if ResourceLoader.exists(COIN_ICON_PATH):
			var icon := TextureRect.new()
			icon.texture = load(COIN_ICON_PATH) as Texture2D
			icon.custom_minimum_size = Vector2(16, 16)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			coin_box.add_child(icon)
		var val := Label.new()
		val.text = "+%d" % gold
		val.add_theme_font_size_override("font_size", 13)
		val.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
		val.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin_box.add_child(val)
	add_gold_corners(card, Color(0.96, 0.86, 0.58, 0.90), 4.0, 2.0)
	_toast_layer.add_child(card)
	_victory_toast = card
	# 居中偏上轻量展示，不挡中心角色与底部交互
	var sz := card.get_combined_minimum_size()
	card.size = sz
	var target_pos := Vector2(round((640.0 - sz.x) * 0.5), 42.0)
	card.position = target_pos + Vector2(0, 8)
	card.modulate.a = 0.0
	_victory_tween = create_tween()
	_victory_tween.tween_property(card, "modulate:a", 1.0, 0.16).set_ease(Tween.EASE_OUT)
	_victory_tween.parallel().tween_property(card, "position:y", target_pos.y, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_victory_tween.tween_interval(1.35)
	_victory_tween.tween_property(card, "position:y", target_pos.y - 10.0, 0.32).set_ease(Tween.EASE_IN)
	_victory_tween.parallel().tween_property(card, "modulate:a", 0.0, 0.30)
	_victory_tween.tween_callback(func() -> void:
		if is_instance_valid(card):
			card.queue_free()
	)


## 《八方旅人》风格自适应精致对话气泡：严格按文字数量缩放尺寸，带独立名签、双框细饰、小尖尾/思考泡与呼吸菱形。
class TalkBubble extends RefCounted:
	var layer: CanvasLayer
	var root: Control
	var _plate: Control
	var _body_panel: Panel
	var _inner_line: Control
	var _name_panel: Panel
	var _name_label: Label
	var _line_label: RichTextLabel
	var _tail_rim: Polygon2D
	var _tail_fill: Polygon2D
	var _puffs: Array[Control] = []
	var _caret: Polygon2D
	var _caret_tween: Tween
	var _pop_tween: Tween
	var _font: Font
	var _size := Vector2(140, 42)
	var _thought := false

	const FONT_SIZE := 11
	const NAME_FONT_SIZE := 10
	const MAX_TEXT_W := 236.0
	const MIN_BOX_W := 84.0
	const PAD_X := 11.0
	const PAD_TOP := 9.0
	const PAD_BOT := 8.0
	const LINE_H := 15.0

	func setup(parent: Node, z_layer: int, on_advance: Callable, font: Font = null) -> void:
		_font = font
		if _font == null:
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
			_font = sf
		layer = CanvasLayer.new()
		layer.layer = z_layer
		layer.visible = false
		parent.add_child(layer)
		if on_advance.is_valid():
			var catcher := ColorRect.new()
			catcher.color = Color(0, 0, 0, 0)
			catcher.size = Vector2(640, 360)
			catcher.mouse_filter = Control.MOUSE_FILTER_STOP
			catcher.gui_input.connect(func(event: InputEvent) -> void:
				if not layer.visible:
					return
				var ok := false
				if event is InputEventMouseButton:
					var m := event as InputEventMouseButton
					ok = m.pressed and m.button_index == MOUSE_BUTTON_LEFT
				elif event is InputEventKey:
					var k := event as InputEventKey
					ok = k.pressed and not k.echo and k.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z]
				if ok:
					on_advance.call()
					catcher.accept_event()
			)
			layer.add_child(catcher)
		root = Control.new()
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(root)
		# 尖尾放在气泡背板之下，再叠一层填充无缝衔接边框
		_tail_rim = Polygon2D.new()
		_tail_rim.color = Color(0.28, 0.21, 0.14, 0.96)
		_tail_rim.z_index = 0
		root.add_child(_tail_rim)
		_plate = Control.new()
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_plate.z_index = 1
		root.add_child(_plate)
		_body_panel = Panel.new()
		_body_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_body_panel.add_theme_stylebox_override("panel", _make_body_style(false))
		_plate.add_child(_body_panel)
		_tail_fill = Polygon2D.new()
		_tail_fill.color = Color(0.96, 0.93, 0.85, 0.97)
		_tail_fill.z_index = 2
		root.add_child(_tail_fill)
		# 精细内缩细金线 + 四角小折角 + 顶部微高光
		_inner_line = Control.new()
		_inner_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_inner_line.z_index = 3
		_inner_line.draw.connect(_draw_details)
		root.add_child(_inner_line)
		# 浮雕名签（左上微嵌）
		_name_panel = Panel.new()
		_name_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_panel.z_index = 4
		var name_sb := StyleBoxFlat.new()
		name_sb.bg_color = Color(0.11, 0.14, 0.21, 0.95)
		name_sb.border_color = Color(0.86, 0.75, 0.50, 0.94)
		name_sb.set_border_width_all(1)
		name_sb.set_corner_radius_all(2)
		name_sb.shadow_color = Color(0, 0, 0, 0.30)
		name_sb.shadow_size = 2
		name_sb.shadow_offset = Vector2(0, 1)
		_name_panel.add_theme_stylebox_override("panel", name_sb)
		root.add_child(_name_panel)
		_name_label = Label.new()
		_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_name_label.add_theme_font_override("font", _font)
		_name_label.add_theme_font_size_override("font_size", NAME_FONT_SIZE)
		_name_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.78))
		_name_panel.add_child(_name_label)
		# 对话正文
		_line_label = RichTextLabel.new()
		_line_label.bbcode_enabled = true
		_line_label.scroll_active = false
		_line_label.fit_content = false
		_line_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_line_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_line_label.z_index = 4
		_line_label.add_theme_font_override("normal_font", _font)
		_line_label.add_theme_font_size_override("normal_font_size", FONT_SIZE)
		_line_label.add_theme_constant_override("line_separation", 2)
		_line_label.add_theme_color_override("default_color", Color(0.20, 0.14, 0.10))
		root.add_child(_line_label)
		# 心想思考圆泡（3 颗递减）
		for r in [4.0, 2.8, 1.8]:
			var puff := Panel.new()
			puff.mouse_filter = Control.MOUSE_FILTER_IGNORE
			puff.size = Vector2(r * 2.0, r * 2.0)
			var psb := StyleBoxFlat.new()
			psb.bg_color = Color(0.92, 0.94, 0.98, 0.94)
			psb.border_color = Color(0.32, 0.38, 0.50, 0.90)
			psb.set_border_width_all(1)
			psb.set_corner_radius_all(int(ceil(r)))
			puff.add_theme_stylebox_override("panel", psb)
			puff.visible = false
			puff.z_index = 2
			root.add_child(puff)
			_puffs.append(puff)
		# 右下角呼吸继续小菱形
		_caret = Polygon2D.new()
		_caret.polygon = PackedVector2Array([Vector2(0, -3), Vector2(3, 0), Vector2(0, 3), Vector2(-3, 0)])
		_caret.color = Color(0.78, 0.56, 0.24, 0.92)
		_caret.z_index = 5
		root.add_child(_caret)

	func _make_body_style(thought: bool) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		if thought:
			sb.bg_color = Color(0.92, 0.94, 0.98, 0.94)
			sb.border_color = Color(0.34, 0.40, 0.52, 0.95)
			sb.set_corner_radius_all(7)
		else:
			sb.bg_color = Color(0.96, 0.93, 0.85, 0.96)
			sb.border_color = Color(0.32, 0.23, 0.15, 0.96)
			sb.set_corner_radius_all(4)
		sb.set_border_width_all(1)
		sb.shadow_color = Color(0.02, 0.02, 0.04, 0.36)
		sb.shadow_size = 5
		sb.shadow_offset = Vector2(0, 2)
		return sb

	func _draw_details() -> void:
		var w := _size.x
		var h := _size.y
		# 内嵌 1px 浅金/浅蓝装饰框线
		var line_col := Color(0.56, 0.64, 0.78, 0.45) if _thought else Color(0.76, 0.64, 0.42, 0.55)
		_inner_line.draw_rect(Rect2(Vector2(2.5, 2.5), Vector2(w - 5.0, h - 5.0)), line_col, false, 1.0)
		# 顶部 1px 温润纸面高光
		_inner_line.draw_line(Vector2(5, 1.5), Vector2(w - 5, 1.5), Color(1.0, 0.99, 0.95, 0.65), 1.0)
		# 四角古典小折角
		var c := Color(0.42, 0.50, 0.66, 0.82) if _thought else Color(0.68, 0.52, 0.28, 0.86)
		var l := 4.0
		_inner_line.draw_line(Vector2(3, 3), Vector2(3 + l, 3), c, 1.0)
		_inner_line.draw_line(Vector2(3, 3), Vector2(3, 3 + l), c, 1.0)
		_inner_line.draw_line(Vector2(w - 3, 3), Vector2(w - 3 - l, 3), c, 1.0)
		_inner_line.draw_line(Vector2(w - 3, 3), Vector2(w - 3, 3 + l), c, 1.0)
		_inner_line.draw_line(Vector2(3, h - 3), Vector2(3 + l, h - 3), c, 1.0)
		_inner_line.draw_line(Vector2(3, h - 3), Vector2(3, h - 3 - l), c, 1.0)
		_inner_line.draw_line(Vector2(w - 3, h - 3), Vector2(w - 3 - l, h - 3), c, 1.0)
		_inner_line.draw_line(Vector2(w - 3, h - 3), Vector2(w - 3, h - 3 - l), c, 1.0)

	func _strip_bbcode(s: String) -> String:
		var out := ""
		var inside := false
		for i in s.length():
			var ch := s.substr(i, 1)
			if ch == "[":
				inside = true
			elif ch == "]":
				inside = false
			elif not inside:
				out += ch
		return out

	func show_line(who: String, line: String, screen_head: Vector2, anchor_bottom := false) -> void:
		_thought = line.contains("（心想）")
		var clean := _strip_bbcode(line)
		# 按真实字符宽度自动排版，严格随字数决定气泡尺寸
		var single_w := _font.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var text_w := clampf(single_w + 6.0, 56.0, MAX_TEXT_W)
		var lines_cnt := 1
		var cur_w := 0.0
		for i in clean.length():
			var ch := clean.substr(i, 1)
			if ch == "\n":
				lines_cnt += 1
				cur_w = 0.0
				continue
			var cw := _font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			if cur_w + cw > text_w and cur_w > 0.0:
				lines_cnt += 1
				cur_w = cw
			else:
				cur_w += cw
		var has_name := who.strip_edges() != ""
		var name_w := (_font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, NAME_FONT_SIZE).x + 14.0) if has_name else 0.0
		var box_w := roundf(maxf(MIN_BOX_W, maxf(text_w + PAD_X * 2.0 + 6.0, name_w + 18.0)))
		var text_h := ceilf(float(lines_cnt) * LINE_H + 3.0)
		var box_h := roundf(PAD_TOP + text_h + PAD_BOT)
		_size = Vector2(box_w, box_h)
		_body_panel.size = _size
		_body_panel.add_theme_stylebox_override("panel", _make_body_style(_thought))
		_plate.size = _size
		_inner_line.size = _size
		_inner_line.queue_redraw()
		_name_panel.visible = has_name
		if has_name:
			var nw := roundf(maxf(38.0, name_w))
			_name_panel.position = Vector2(8, -10)
			_name_panel.size = Vector2(nw, 15)
			_name_label.text = who
			_name_label.size = Vector2(nw, 15)
		_line_label.text = line
		_line_label.position = Vector2(PAD_X, PAD_TOP + (2.0 if has_name else 0.0))
		_line_label.size = Vector2(box_w - PAD_X * 2.0 - 4.0, text_h + 4.0)
		_line_label.add_theme_color_override("default_color", Color(0.22, 0.28, 0.40) if _thought else Color(0.20, 0.14, 0.10))
		# 定位气泡：默认浮在说话人头顶上方紧凑位置；anchor_bottom 用于无镜头锚点的底部居左/居中
		var pos := Vector2.ZERO
		if anchor_bottom:
			pos = Vector2(round((640.0 - box_w) * 0.5), 342.0 - box_h)
		else:
			pos = Vector2(round(screen_head.x - box_w * 0.5), round(screen_head.y - box_h - 14.0))
			pos.x = clampf(pos.x, 10.0, 630.0 - box_w)
			pos.y = clampf(pos.y, 18.0, 344.0 - box_h)
		root.position = pos
		root.size = _size
		root.pivot_offset = Vector2(box_w * 0.5, box_h)
		# 精致小尖尾 / 思考圆泡
		var show_tail := (not anchor_bottom) and (not _thought)
		_tail_rim.visible = show_tail
		_tail_fill.visible = show_tail
		for p in _puffs:
			p.visible = (not anchor_bottom) and _thought
		if not anchor_bottom:
			var tip_x := clampf(screen_head.x - pos.x, 16.0, box_w - 16.0)
			var head_y := screen_head.y - pos.y
			if show_tail:
				if head_y < 8.0:
					var rise := clampf(2.0 - head_y, 7.0, 18.0)
					_tail_rim.position = Vector2(tip_x, 1.0)
					_tail_fill.position = Vector2(tip_x, 2.0)
					_tail_rim.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(0, -rise - 1.5)])
					_tail_fill.polygon = PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(0, -rise)])
				else:
					var drop := clampf(head_y - box_h, 7.0, 18.0)
					_tail_rim.position = Vector2(tip_x, box_h - 1.0)
					_tail_fill.position = Vector2(tip_x, box_h - 2.0)
					_tail_rim.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(0, drop + 1.5)])
					_tail_fill.polygon = PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(0, drop)])
			elif _thought:
				var start_pt := Vector2(tip_x, box_h + 2.0)
				var end_pt := Vector2(tip_x, clampf(head_y, box_h + 10.0, box_h + 28.0))
				var ts := [0.18, 0.52, 0.85]
				for i in _puffs.size():
					var p: Control = _puffs[i]
					p.position = start_pt.lerp(end_pt, ts[i]) - p.size * 0.5
		# 右下呼吸继续小菱形
		var caret_base := Vector2(box_w - 8.0, box_h - 7.0)
		_caret.position = caret_base
		_caret.color = Color(0.42, 0.54, 0.76, 0.92) if _thought else Color(0.76, 0.54, 0.22, 0.94)
		if _caret_tween != null and _caret_tween.is_valid():
			_caret_tween.kill()
		_caret_tween = root.create_tween().set_loops()
		_caret_tween.tween_property(_caret, "position:y", caret_base.y + 2.0, 0.42).set_trans(Tween.TRANS_SINE)
		_caret_tween.tween_property(_caret, "position:y", caret_base.y - 1.0, 0.42).set_trans(Tween.TRANS_SINE)
		# 轻量微弹入场动画
		layer.visible = true
		if _pop_tween != null and _pop_tween.is_valid():
			_pop_tween.kill()
		root.scale = Vector2(0.92, 0.92)
		root.modulate.a = 0.0
		_pop_tween = root.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_pop_tween.tween_property(root, "scale", Vector2.ONE, 0.12)
		_pop_tween.tween_property(root, "modulate:a", 1.0, 0.10)

	func hide_bubble() -> void:
		if _caret_tween != null and _caret_tween.is_valid():
			_caret_tween.kill()
		if _pop_tween != null and _pop_tween.is_valid():
			_pop_tween.kill()
		if layer != null:
			layer.visible = false


func create_talk_bubble(parent: Node, z_layer: int, on_advance: Callable, font: Font = null) -> TalkBubble:
	var bubble := TalkBubble.new()
	bubble.setup(parent, z_layer, on_advance, font)
	return bubble


# ==============================================================================
# 剧情表演指令 + 像素情绪气泡（全场景通用，零坐标漂移）
# 支持气泡：alert(!) / question(?) / ellipsis(...) / sweat(汗) / anger(怒)
# 支持动作：act_jump / act_shake / act_nod / act_recoil / act_lunge / act_camera_shake / run_stage_beats
# ==============================================================================

func _resolve_emote_key(kind: String) -> String:
	var k := kind.strip_edges().to_lower()
	if EMOTE_ALIASES.has(k):
		return str(EMOTE_ALIASES[k])
	if EMOTE_PATHS.has(k):
		return k
	return "alert"


func _get_emote_texture(kind: String) -> Texture2D:
	var key := _resolve_emote_key(kind)
	if _emote_cache.has(key):
		return _emote_cache[key] as Texture2D
	var path := str(EMOTE_PATHS.get(key, ""))
	if path != "" and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_emote_cache[key] = tex
			return tex
	return null


## 在角色头顶弹出像素情绪气泡（! / ? / ... / 汗 / 怒），自带专属微动效并自动销毁
func show_emote(actor: Node2D, kind: String, duration := 1.05, offset := Vector2(16.0, -50.0)) -> Sprite2D:
	if actor == null or not is_instance_valid(actor):
		return null
	clear_emote(actor)
	var key := _resolve_emote_key(kind)
	var tex := _get_emote_texture(key)
	if tex == null:
		return null
	var spr := Sprite2D.new()
	spr.name = "_EmoteBubble"
	spr.texture = tex
	spr.centered = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.z_index = 40
	# 汗滴微靠侧下更贴合像素角色头部
	var base_pos := offset + (Vector2(0.0, 4.0) if key == "sweat" else Vector2.ZERO)
	var rest_scale := Vector2.ONE
	spr.position = base_pos + Vector2(0.0, 6.0)
	spr.scale = rest_scale * 0.45
	spr.modulate.a = 0.0
	actor.add_child(spr)
	actor.set_meta(&"_stage_emote", spr)

	var hold := maxf(duration - 0.36, 0.25)
	# 全程保持 Tween 默认串行，需同时播放时显式用 parallel()，确保停留时长精确
	var tw := spr.create_tween()
	match key:
		"alert":
			# 惊叹号：急弹冲高 + 回落震一下
			tw.tween_property(spr, "modulate:a", 1.0, 0.06)
			tw.parallel().tween_property(spr, "position:y", base_pos.y - 6.0, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", rest_scale * 1.18, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "position:y", base_pos.y, 0.09).set_trans(Tween.TRANS_SINE)
			tw.parallel().tween_property(spr, "scale", rest_scale, 0.09)
			tw.tween_interval(hold)
		"question":
			# 问号：轻弹 + 歪头左右轻晃
			tw.tween_property(spr, "modulate:a", 1.0, 0.09)
			tw.parallel().tween_property(spr, "position:y", base_pos.y - 2.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", rest_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "rotation", -0.14, 0.11).set_trans(Tween.TRANS_SINE)
			tw.tween_property(spr, "rotation", 0.11, 0.13).set_trans(Tween.TRANS_SINE)
			tw.tween_property(spr, "rotation", 0.0, 0.10).set_trans(Tween.TRANS_SINE)
			tw.tween_interval(maxf(hold - 0.22, 0.15))
		"ellipsis":
			# 省略号：柔和浮现 + 缓慢呼吸起伏
			tw.tween_property(spr, "modulate:a", 1.0, 0.14)
			tw.parallel().tween_property(spr, "position:y", base_pos.y, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", rest_scale, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "position:y", base_pos.y - 2.5, 0.26).set_trans(Tween.TRANS_SINE)
			tw.tween_property(spr, "position:y", base_pos.y + 0.5, 0.26).set_trans(Tween.TRANS_SINE)
			tw.tween_interval(maxf(hold - 0.36, 0.15))
		"sweat":
			# 汗滴：闪现后缓缓下滑
			spr.position = base_pos + Vector2(0.0, -4.0)
			tw.tween_property(spr, "modulate:a", 1.0, 0.08)
			tw.parallel().tween_property(spr, "scale", rest_scale, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "position:y", base_pos.y + 2.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "position:y", base_pos.y + 6.0, hold).set_trans(Tween.TRANS_SINE)
		"anger":
			# 怒筋：两连急促脉动
			tw.tween_property(spr, "modulate:a", 1.0, 0.06)
			tw.parallel().tween_property(spr, "position:y", base_pos.y, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(spr, "scale", rest_scale * 1.20, 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(spr, "scale", rest_scale * 0.92, 0.07)
			tw.tween_property(spr, "scale", rest_scale * 1.16, 0.07)
			tw.tween_property(spr, "scale", rest_scale, 0.08)
			tw.tween_interval(maxf(hold - 0.14, 0.18))
		_:
			tw.tween_property(spr, "modulate:a", 1.0, 0.10)
			tw.parallel().tween_property(spr, "position:y", base_pos.y, 0.12)
			tw.parallel().tween_property(spr, "scale", rest_scale, 0.12)
			tw.tween_interval(hold)

	tw.tween_property(spr, "modulate:a", 0.0, 0.18)
	tw.parallel().tween_property(spr, "position:y", base_pos.y - 4.0, 0.18).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		if is_instance_valid(spr):
			spr.queue_free()
	)
	return spr


## 清除角色当前头顶的情绪气泡
func clear_emote(actor: Node2D) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	if not actor.has_meta(&"_stage_emote"):
		return
	var prev: Variant = actor.get_meta(&"_stage_emote")
	if prev is Node and is_instance_valid(prev):
		(prev as Node).queue_free()
	actor.remove_meta(&"_stage_emote")


## 获取角色身上可做位移表演的视觉子节点（避开地面阴影与情绪气泡，避免干扰角色真实世界坐标）
func _stage_visuals(actor: Node2D) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if actor == null or not is_instance_valid(actor):
		return out
	for child in actor.get_children():
		if child.name == "_EmoteBubble":
			continue
		if child is AnimatedSprite2D:
			var a := child as AnimatedSprite2D
			if a.visible:
				out.append(a)
		elif child is Sprite2D:
			var s := child as Sprite2D
			# 排除 player 的地面阴影精灵（z_index <= -5）
			if s.visible and s.z_index > -5:
				out.append(s)
	return out


func _reset_actor_stage_tween(actor: Node2D) -> Array[Node2D]:
	if actor.has_meta(&"_stage_act_tw"):
		var old_tw: Variant = actor.get_meta(&"_stage_act_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	var visuals := _stage_visuals(actor)
	for v in visuals:
		if v.has_meta(&"_stage_base_pos"):
			v.position = v.get_meta(&"_stage_base_pos") as Vector2
		else:
			v.set_meta(&"_stage_base_pos", v.position)
	return visuals


## 表演指令：惊讶/开心原地小跳（脚底阴影留在地面，零位移漂移）
func act_jump(actor: Node2D, height := 9.0, times := 1, duration := 0.22) -> Tween:
	if actor == null or not is_instance_valid(actor):
		return null
	var visuals := _reset_actor_stage_tween(actor)
	if visuals.is_empty():
		return null
	var tw := actor.create_tween()
	var half := maxf(duration * 0.5, 0.05)
	for _i in maxi(times, 1):
		for idx in visuals.size():
			var v := visuals[idx]
			var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
			var t := tw.parallel() if idx > 0 else tw
			t.tween_property(v, "position:y", base.y - height, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.chain()
		for idx in visuals.size():
			var v := visuals[idx]
			var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
			var t := tw.parallel() if idx > 0 else tw
			t.tween_property(v, "position:y", base.y, half).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.chain()
	actor.set_meta(&"_stage_act_tw", tw)
	return tw


## 表演指令：害怕/震怒原地抖动
func act_shake(actor: Node2D, amp := 2.4, duration := 0.30) -> Tween:
	if actor == null or not is_instance_valid(actor):
		return null
	var visuals := _reset_actor_stage_tween(actor)
	if visuals.is_empty():
		return null
	var steps := maxi(int(round(duration / 0.045)), 4)
	var step_dur := duration / float(steps)
	var tw := actor.create_tween()
	for i in steps:
		var sign_x := -1.0 if (i % 2 == 0) else 1.0
		var decay := 1.0 - float(i) / float(steps) * 0.45
		for idx in visuals.size():
			var v := visuals[idx]
			var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
			var t := tw.parallel() if idx > 0 else tw
			t.tween_property(v, "position:x", base.x + sign_x * amp * decay, step_dur)
		tw.chain()
	for idx in visuals.size():
		var v := visuals[idx]
		var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
		var t := tw.parallel() if idx > 0 else tw
		t.tween_property(v, "position", base, 0.04)
	actor.set_meta(&"_stage_act_tw", tw)
	return tw


## 表演指令：轻点头示意 / 叹气垂肩
func act_nod(actor: Node2D, depth := 3.0, times := 1) -> Tween:
	if actor == null or not is_instance_valid(actor):
		return null
	var visuals := _reset_actor_stage_tween(actor)
	if visuals.is_empty():
		return null
	var tw := actor.create_tween()
	for _i in maxi(times, 1):
		for idx in visuals.size():
			var v := visuals[idx]
			var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
			var t := tw.parallel() if idx > 0 else tw
			t.tween_property(v, "position:y", base.y + depth, 0.09).set_trans(Tween.TRANS_SINE)
		tw.chain()
		for idx in visuals.size():
			var v := visuals[idx]
			var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
			var t := tw.parallel() if idx > 0 else tw
			t.tween_property(v, "position:y", base.y, 0.11).set_trans(Tween.TRANS_SINE)
		tw.chain()
	actor.set_meta(&"_stage_act_tw", tw)
	return tw


## 表演指令：前探发难 / 威慑（快去慢回）
func act_lunge(actor: Node2D, dir: Vector2, dist := 7.0, duration := 0.22) -> Tween:
	if actor == null or not is_instance_valid(actor):
		return null
	var visuals := _reset_actor_stage_tween(actor)
	if visuals.is_empty():
		return null
	var n := dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
	var tw := actor.create_tween()
	for idx in visuals.size():
		var v := visuals[idx]
		var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
		var t := tw.parallel() if idx > 0 else tw
		t.tween_property(v, "position", base + n * dist, duration * 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain()
	for idx in visuals.size():
		var v := visuals[idx]
		var base: Vector2 = v.get_meta(&"_stage_base_pos", v.position)
		var t := tw.parallel() if idx > 0 else tw
		t.tween_property(v, "position", base, duration * 0.64).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	actor.set_meta(&"_stage_act_tw", tw)
	return tw


## 表演指令：受惊/戒备后退半步再回稳
func act_recoil(actor: Node2D, dir: Vector2, dist := 7.0, duration := 0.24) -> Tween:
	var back := -dir if dir.length_squared() > 0.001 else Vector2.UP
	return act_lunge(actor, back, dist, duration)


## 表演指令：镜头轻震（作用于 Camera2D.offset，绝不干扰镜头跟随与限位）
func act_camera_shake(camera: Camera2D, amp := 4.0, duration := 0.24) -> Tween:
	if camera == null or not is_instance_valid(camera):
		return null
	if camera.has_meta(&"_stage_cam_tw"):
		var old_tw: Variant = camera.get_meta(&"_stage_cam_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	camera.offset = Vector2.ZERO
	var steps := maxi(int(round(duration / 0.04)), 4)
	var step_dur := duration / float(steps)
	var tw := camera.create_tween()
	for i in steps:
		var decay := 1.0 - float(i) / float(steps)
		var off := Vector2(
			(1.0 if i % 2 == 0 else -1.0) * amp * decay,
			(0.45 if i % 3 == 0 else -0.35) * amp * decay
		)
		tw.tween_property(camera, "offset", off, step_dur)
	tw.tween_property(camera, "offset", Vector2.ZERO, 0.04)
	camera.set_meta(&"_stage_cam_tw", tw)
	return tw


## 数据驱动剧情表演序列编排器：
## 每拍为 Dictionary，支持：
##   {"op": "emote", "actor": node, "kind": "alert", "duration": 1.0}
##   {"op": "jump",  "actor": node, "height": 9.0, "times": 1}
##   {"op": "shake", "actor": node, "amp": 2.4, "duration": 0.30}
##   {"op": "nod",   "actor": node, "depth": 3.0}
##   {"op": "lunge"|"recoil", "actor": node, "dir": Vector2.UP, "dist": 7.0}
##   {"op": "cam_shake", "camera": cam, "amp": 4.0, "duration": 0.24}
##   {"op": "wait",  "sec": 0.25}
##   {"op": "call",  "fn": Callable}
func run_stage_beats(owner: Node, beats: Array, on_done := Callable()) -> void:
	if owner == null or not is_instance_valid(owner):
		return
	_step_stage_beats(owner, beats, 0, on_done)


func _step_stage_beats(owner: Node, beats: Array, idx: int, on_done: Callable) -> void:
	if not is_instance_valid(owner):
		return
	if idx >= beats.size():
		if on_done.is_valid():
			on_done.call()
		return
	var b: Dictionary = beats[idx]
	var op := str(b.get("op", ""))
	var actor := b.get("actor", null) as Node2D
	var wait_sec := float(b.get("wait", 0.0))
	match op:
		"emote":
			show_emote(actor, str(b.get("kind", "alert")), float(b.get("duration", 1.05)), b.get("offset", Vector2(0.0, -54.0)))
		"jump":
			act_jump(actor, float(b.get("height", 9.0)), int(b.get("times", 1)), float(b.get("duration", 0.22)))
		"shake":
			act_shake(actor, float(b.get("amp", 2.4)), float(b.get("duration", 0.30)))
		"nod":
			act_nod(actor, float(b.get("depth", 3.0)), int(b.get("times", 1)))
		"lunge":
			act_lunge(actor, b.get("dir", Vector2.DOWN), float(b.get("dist", 7.0)), float(b.get("duration", 0.22)))
		"recoil":
			act_recoil(actor, b.get("dir", Vector2.UP), float(b.get("dist", 7.0)), float(b.get("duration", 0.24)))
		"cam_shake":
			act_camera_shake(b.get("camera", null) as Camera2D, float(b.get("amp", 4.0)), float(b.get("duration", 0.24)))
		"wait":
			wait_sec = maxf(wait_sec, float(b.get("sec", 0.2)))
		"call":
			var fn: Variant = b.get("fn", Callable())
			if fn is Callable and (fn as Callable).is_valid():
				(fn as Callable).call()
	if wait_sec > 0.0:
		owner.get_tree().create_timer(wait_sec).timeout.connect(
			_step_stage_beats.bind(owner, beats, idx + 1, on_done), CONNECT_ONE_SHOT
		)
	else:
		_step_stage_beats(owner, beats, idx + 1, on_done)
