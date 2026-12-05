extends CanvasLayer

## 非战斗地图左上角齿轮：展开「队伍 / 卡组 / 道具 / 地图」。战斗层打开时隐藏。

var _font: Font
var _gear: Button
var _gold_badge: PanelContainer
var _gold_num: Label
var _panel: Panel
var _panel_tw: Tween
var _toast: Label
var _toast_tw: Tween
var _party_edit: CanvasLayer
var _deck_edit: CanvasLayer
var _item_bag: CanvasLayer
var _expanded := false
var _battle_layer: CanvasLayer
var _scene_btn: Button
var _scene_panel: Panel
var _scene_open := false

const _PANEL_POS := Vector2(8, 38)
const _SCENE_HOPS: Array = [
	["灰松林", "res://scenes/forest.tscn"],
	["洛城", "res://scenes/city.tscn"],
	["卡兹的家", "res://scenes/home.tscn"],
	["下水道", "res://scenes/sewer.tscn"],
]


func _ready() -> void:
	layer = 21
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_build()
	_party_edit = preload("res://scripts/party_edit.gd").new()
	add_child(_party_edit)
	_party_edit.closed.connect(_on_submenu_closed)
	_deck_edit = preload("res://scripts/deck_edit.gd").new()
	add_child(_deck_edit)
	_deck_edit.closed.connect(_on_submenu_closed)
	_item_bag = preload("res://scripts/item_bag.gd").new()
	add_child(_item_bag)
	_item_bag.closed.connect(_on_submenu_closed)
	if not PartyData.changed.is_connected(_refresh_gold):
		PartyData.changed.connect(_refresh_gold)
	_refresh_gold()


func bind_battle(layer: CanvasLayer) -> void:
	_battle_layer = layer


func _process(_delta: float) -> void:
	var in_battle := _battle_layer != null and is_instance_valid(_battle_layer) and _battle_layer.visible
	var editing := (_party_edit != null and bool(_party_edit.get("open"))) \
		or (_deck_edit != null and bool(_deck_edit.get("open"))) \
		or (_item_bag != null and bool(_item_bag.get("open")))
	if in_battle and _expanded:
		_set_expanded(false)
	_gear.visible = not in_battle and not editing
	_gold_badge.visible = not in_battle and not editing
	if editing:
		_panel.visible = false
	if _scene_btn != null:
		_scene_btn.visible = not editing


func _refresh_gold() -> void:
	if _gold_num != null:
		_gold_num.text = str(PartyData.gold)


func _build() -> void:
	# 左上角纯齿轮像素图标按钮，去掉冗余“设”字
	_gear = Button.new()
	_gear.text = ""
	_gear.tooltip_text = "菜单"
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.position = Vector2(8, 8)
	_gear.size = Vector2(26, 26)
	_gear.custom_minimum_size = Vector2(26, 26)
	_apply_hd2d_btn(_gear)
	var gear_icon := _icon_rect("res://assets/ui/battle-icons/15-settings.png", 16)
	gear_icon.position = Vector2(5, 5)
	_gear.add_child(gear_icon)
	_gear.pressed.connect(_toggle)
	add_child(_gear)

	# 紧邻菜单按钮的轻盈金币小徽章（图标 + 纯数字）
	_gold_badge = PanelContainer.new()
	_gold_badge.position = Vector2(40, 10)
	_gold_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gold_badge.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.08, 0.11, 0.16, 0.80),
		Color(0.86, 0.78, 0.56, 0.65),
		3, 1
	))
	var g_margin := MarginContainer.new()
	g_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g_margin.add_theme_constant_override("margin_left", 6)
	g_margin.add_theme_constant_override("margin_right", 8)
	g_margin.add_theme_constant_override("margin_top", 2)
	g_margin.add_theme_constant_override("margin_bottom", 2)
	_gold_badge.add_child(g_margin)
	var g_row := HBoxContainer.new()
	g_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g_row.add_theme_constant_override("separation", 4)
	g_margin.add_child(g_row)
	g_row.add_child(_icon_rect("res://assets/ui/battle-icons/coin.png", 15))
	_gold_num = Label.new()
	_gold_num.text = "0"
	_gold_num.add_theme_font_override("font", _font)
	_gold_num.add_theme_font_size_override("font_size", 11)
	_gold_num.add_theme_color_override("font_color", Color(0.98, 0.88, 0.48))
	_gold_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g_row.add_child(_gold_num)
	add_child(_gold_badge)

	_panel = Panel.new()
	_panel.visible = false
	_panel.position = _PANEL_POS
	_panel.size = Vector2(96, 122)
	_panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.08, 0.11, 0.16, 0.90),
		Color(0.86, 0.78, 0.58, 0.82),
		3, 1
	))
	UiFeedback.add_gold_corners(_panel, Color(0.95, 0.85, 0.58, 0.85), 4.0, 2.0)
	add_child(_panel)

	var party_btn := _menu_btn("队伍", "res://assets/ui/battle-icons/12-hp.png", _open_party)
	party_btn.position = Vector2(8, 7)
	_panel.add_child(party_btn)

	var deck_btn := _menu_btn("卡组", "res://assets/ui/battle-icons/06-draw.png", _open_deck)
	deck_btn.position = Vector2(8, 35)
	_panel.add_child(deck_btn)

	var item_btn := _menu_btn("道具", "res://assets/ui/item-icons/antidote.png", _open_items)
	item_btn.position = Vector2(8, 63)
	_panel.add_child(item_btn)

	var map_btn := _menu_btn("地图", "res://assets/ui/battle-icons/10-retreat.png", _open_map)
	map_btn.position = Vector2(8, 91)
	_panel.add_child(map_btn)

	_scene_btn = Button.new()
	_scene_btn.text = "场景"
	_scene_btn.focus_mode = Control.FOCUS_NONE
	_scene_btn.tooltip_text = "切换测试场景"
	_scene_btn.position = Vector2(568, 8)
	_scene_btn.size = Vector2(64, 22)
	_scene_btn.custom_minimum_size = Vector2(64, 22)
	_scene_btn.add_theme_font_override("font", _font)
	_scene_btn.add_theme_font_size_override("font_size", 12)
	_apply_hd2d_btn(_scene_btn)
	_scene_btn.pressed.connect(_toggle_scenes)
	add_child(_scene_btn)

	_scene_panel = Panel.new()
	_scene_panel.visible = false
	_scene_panel.position = Vector2(520, 34)
	_scene_panel.size = Vector2(112, 8 + _SCENE_HOPS.size() * 28)
	_scene_panel.z_index = 40
	_scene_panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.08, 0.11, 0.16, 0.94),
		Color(0.86, 0.78, 0.58, 0.82),
		3, 1
	))
	add_child(_scene_panel)
	for i in _SCENE_HOPS.size():
		var hop: Array = _SCENE_HOPS[i]
		var hop_btn := _menu_btn(str(hop[0]), "res://assets/ui/battle-icons/10-retreat.png", _go_scene.bind(str(hop[1]), str(hop[0])))
		hop_btn.position = Vector2(8, 6 + i * 28)
		hop_btn.size = Vector2(96, 24)
		_scene_panel.add_child(hop_btn)

	_toast = Label.new()
	_toast.visible = false
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_font_override("font", _font)
	_toast.add_theme_font_size_override("font_size", 12)
	_toast.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	_toast.add_theme_constant_override("outline_size", 3)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position = Vector2(120, 12)
	_toast.size = Vector2(400, 24)
	add_child(_toast)


func _icon_rect(path: String, sz: int) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path):
		tr.texture = load(path) as Texture2D
	return tr


func _menu_btn(text: String, icon_path: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_NONE
	btn.size = Vector2(80, 24)
	btn.custom_minimum_size = Vector2(80, 24)
	_apply_hd2d_btn(btn)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_rect(icon_path, 14))
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	btn.add_child(row)
	btn.pressed.connect(action)
	return btn


func _apply_hd2d_btn(btn: Button) -> void:
	btn.add_theme_color_override("font_color", Color(0.95, 0.93, 0.87))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	btn.add_theme_stylebox_override("normal", _hd2d_style(Color(0.14, 0.18, 0.24, 0.76), Color(0.84, 0.78, 0.62, 0.50)))
	btn.add_theme_stylebox_override("hover", _hd2d_style(Color(0.22, 0.28, 0.36, 0.90), Color(0.96, 0.88, 0.66, 0.90)))
	btn.add_theme_stylebox_override("pressed", _hd2d_style(Color(0.10, 0.13, 0.18, 0.92), Color(0.88, 0.78, 0.56, 0.75)))
	UiFeedback.attach_shine(btn, Color(1.0, 0.95, 0.78, 1.0), 0.28)


func _hd2d_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	return s


func _toggle() -> void:
	_set_scene_open(false)
	_set_expanded(not _expanded)


func _toggle_scenes() -> void:
	_set_expanded(false)
	_set_scene_open(not _scene_open)


func _set_scene_open(on: bool) -> void:
	_scene_open = on
	if _scene_panel != null:
		_scene_panel.visible = on


func _go_scene(path: String, title: String) -> void:
	_set_scene_open(false)
	var current := ""
	if get_tree().current_scene != null:
		current = get_tree().current_scene.scene_file_path
	if current == path:
		_show_toast("已经在%s" % title)
		return
	get_tree().change_scene_to_file(path)


func _set_expanded(on: bool) -> void:
	_expanded = on
	if _panel_tw != null and _panel_tw.is_valid():
		_panel_tw.kill()
	if on:
		_panel.visible = true
		_panel.modulate.a = 0.0
		_panel.position = _PANEL_POS + Vector2(0, -5)
		_panel_tw = create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		_panel_tw.tween_property(_panel, "modulate:a", 1.0, 0.14)
		_panel_tw.tween_property(_panel, "position", _PANEL_POS, 0.14)
	else:
		if not _panel.visible:
			return
		_panel_tw = create_tween().set_parallel(true).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		_panel_tw.tween_property(_panel, "modulate:a", 0.0, 0.10)
		_panel_tw.tween_property(_panel, "position", _PANEL_POS + Vector2(0, -4), 0.10)
		_panel_tw.chain().tween_callback(func() -> void: _panel.visible = false)


func _open_party() -> void:
	_set_expanded(false)
	_party_edit.call("show_edit")


func _open_deck() -> void:
	_set_expanded(false)
	_deck_edit.call("show_edit")


func _open_items() -> void:
	_set_expanded(false)
	_item_bag.call("show_edit")


func _open_map() -> void:
	_set_expanded(false)
	_show_toast("地图暂未开放")


func _on_submenu_closed() -> void:
	_gear.visible = true


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate = Color(1, 1, 1, 1)
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(1.6)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.3)
