extends CanvasLayer

## 获得物品弹窗：半透明遮罩 + 标题栏 + 图标/名称/说明 + 确定。
## 用法：show_get(name, detail, icon_path, on_closed)

signal closed

var _dim: ColorRect
var _panel: Control
var _title: Label
var _name: Label
var _detail: Label
var _icon: TextureRect
var _ok: Button
var _font: Font
var _on_closed: Callable = Callable()
var open := false


func _ready() -> void:
	layer = 22
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_build()


func show_get(item_name: String, detail: String, icon_path: String = "", on_closed: Callable = Callable()) -> void:
	_on_closed = on_closed
	_name.text = item_name
	_detail.text = detail
	_icon.texture = _load_icon(icon_path)
	open = true
	visible = true
	_ok.grab_focus()


func hide_get() -> void:
	if not open:
		return
	open = false
	visible = false
	var cb := _on_closed
	_on_closed = Callable()
	closed.emit()
	if cb.is_valid():
		cb.call()


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.03, 0.05, 0.56)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)

	_panel = Panel.new()
	_panel.position = Vector2(180, 92)
	_panel.size = Vector2(280, 176)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.07, 0.09, 0.14, 0.94),
		Color(0.90, 0.80, 0.54, 0.92),
		3, 1
	))
	UiFeedback.add_gold_corners(_panel, Color(0.96, 0.86, 0.58, 0.92), 6.0, 3.0)
	add_child(_panel)

	_title = Label.new()
	_title.text = "获得"
	_title.position = Vector2(16, 10)
	_title.size = Vector2(120, 20)
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", _font)
	_title.add_theme_font_size_override("font_size", 13)
	_title.add_theme_color_override("font_color", Color(0.96, 0.88, 0.62))
	_panel.add_child(_title)

	var line := ColorRect.new()
	line.position = Vector2(14, 34)
	line.size = Vector2(252, 1)
	line.color = Color(0.86, 0.78, 0.56, 0.32)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(line)

	var icon_well := Panel.new()
	icon_well.position = Vector2(20, 48)
	icon_well.size = Vector2(64, 64)
	icon_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_well.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.05, 0.07, 0.12, 0.90),
		Color(0.84, 0.74, 0.50, 0.55),
		3, 1
	))
	_panel.add_child(icon_well)

	_icon = TextureRect.new()
	_icon.position = Vector2(28, 56)
	_icon.size = Vector2(48, 48)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_icon)

	_name = Label.new()
	_name.position = Vector2(96, 50)
	_name.size = Vector2(168, 22)
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name.add_theme_font_override("font", _font)
	_name.add_theme_font_size_override("font_size", 15)
	_name.add_theme_color_override("font_color", Color(0.98, 0.95, 0.86))
	_panel.add_child(_name)

	_detail = Label.new()
	_detail.position = Vector2(96, 76)
	_detail.size = Vector2(168, 42)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_theme_font_override("font", _font)
	_detail.add_theme_font_size_override("font_size", 11)
	_detail.add_theme_color_override("font_color", Color(0.80, 0.84, 0.86))
	_panel.add_child(_detail)

	_ok = Button.new()
	_ok.text = "确定"
	_ok.position = Vector2(96, 134)
	_ok.size = Vector2(88, 26)
	_ok.focus_mode = Control.FOCUS_ALL
	_ok.add_theme_font_override("font", _font)
	_ok.add_theme_font_size_override("font_size", 12)
	_ok.add_theme_color_override("font_color", Color(0.98, 0.95, 0.86))
	_ok.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	_ok.add_theme_stylebox_override("normal", _btn_style(Color(0.16, 0.22, 0.30, 0.90)))
	_ok.add_theme_stylebox_override("hover", _btn_style(Color(0.24, 0.32, 0.42, 0.96)))
	_ok.add_theme_stylebox_override("pressed", _btn_style(Color(0.11, 0.15, 0.22, 0.96)))
	_ok.add_theme_stylebox_override("focus", _btn_style(Color(0.24, 0.32, 0.42, 0.96)))
	UiFeedback.attach_shine(_ok, Color(1.0, 0.95, 0.78, 1.0), 0.28)
	_ok.pressed.connect(hide_get)
	_panel.add_child(_ok)


func _on_dim_input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			# 点遮罩不关；只认确定按钮 / 空格回车。
			_dim.accept_event()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_SPACE or key.keycode == KEY_ESCAPE):
			hide_get()
			_dim.accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not open:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and (key.keycode == KEY_ENTER or key.keycode == KEY_SPACE or key.keycode == KEY_ESCAPE):
			hide_get()
			get_viewport().set_input_as_handled()


func _load_icon(path: String) -> Texture2D:
	if path == "coin" or path == "":
		if ResourceLoader.exists("res://assets/ui/battle-icons/coin.png"):
			return load("res://assets/ui/battle-icons/coin.png")
		return null
	if ResourceLoader.exists(path):
		return load(path)
	if ResourceLoader.exists("res://assets/ui/battle-icons/coin.png"):
		return load("res://assets/ui/battle-icons/coin.png")
	return null


func _btn_style(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = Color(0.86, 0.78, 0.56, 0.85)
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	box.content_margin_left = 8
	box.content_margin_right = 8
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	return box
