extends CanvasLayer

## 道具查看：背包杂物 + 战斗消耗道具；提示消耗品可在火盆休息补满。
## 版式对齐队伍／卡组编辑（HD-2D 深靛面板 + 暖金细框）。

signal closed

var open := false
var _font: Font
var _dim: ColorRect
var _root: Control
var _tab_bag: Button
var _tab_use: Button
var _hint: Label
var _slot_label: Label
var _refill_banner: PanelContainer
var _grid: GridContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_desc: Label
var _detail_icon: TextureRect
var _empty_label: Label

## bag | consumable
var _tab := "consumable"
var _selected_id := ""


func _ready() -> void:
	layer = 24
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_build()
	if not PartyData.changed.is_connected(_refresh):
		PartyData.changed.connect(_refresh)


func show_edit() -> void:
	open = true
	visible = true
	PartyData.ensure_items_ready()
	_tab = "consumable"
	_selected_id = ""
	_refresh()


func hide_edit() -> void:
	if not open:
		return
	open = false
	visible = false
	closed.emit()


func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.02, 0.04, 0.62)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim)

	_root = Panel.new()
	_root.position = Vector2(28, 22)
	_root.size = Vector2(584, 316)
	_root.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.07, 0.09, 0.14, 0.93),
		Color(0.86, 0.78, 0.56, 0.88),
		3, 1
	))
	UiFeedback.add_gold_corners(_root, Color(0.96, 0.86, 0.58, 0.90), 6.0, 3.0)
	add_child(_root)

	var title := _label(15, Color(0.96, 0.90, 0.72))
	title.text = "道具"
	title.position = Vector2(16, 10)
	title.size = Vector2(72, 22)
	_root.add_child(title)

	_tab_use = _tab_btn("消耗道具", func() -> void: _set_tab("consumable"))
	_tab_use.position = Vector2(96, 8)
	_root.add_child(_tab_use)

	_tab_bag = _tab_btn("背包", func() -> void: _set_tab("bag"))
	_tab_bag.position = Vector2(196, 8)
	_root.add_child(_tab_bag)

	var close_btn := _button("关闭", hide_edit)
	close_btn.position = Vector2(508, 8)
	close_btn.size = Vector2(60, 24)
	_root.add_child(close_btn)

	# 休息补满提示条（消耗道具页常显）
	_refill_banner = PanelContainer.new()
	_refill_banner.position = Vector2(16, 38)
	_refill_banner.size = Vector2(360, 28)
	_refill_banner.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.12, 0.18, 0.16, 0.88),
		Color(0.55, 0.82, 0.62, 0.55),
		2, 1
	))
	_root.add_child(_refill_banner)
	var ban_m := MarginContainer.new()
	ban_m.add_theme_constant_override("margin_left", 8)
	ban_m.add_theme_constant_override("margin_right", 8)
	ban_m.add_theme_constant_override("margin_top", 4)
	ban_m.add_theme_constant_override("margin_bottom", 4)
	_refill_banner.add_child(ban_m)
	var ban_lbl := _label(11, Color(0.78, 0.94, 0.82))
	ban_lbl.text = "消耗道具在火盆休息时自动补满至上限"
	ban_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	ban_m.add_child(ban_lbl)

	_slot_label = _label(11, Color(0.82, 0.86, 0.78))
	_slot_label.position = Vector2(388, 42)
	_slot_label.size = Vector2(180, 20)
	_root.add_child(_slot_label)

	_hint = _label(11, Color(0.72, 0.76, 0.70))
	_hint.position = Vector2(16, 292)
	_hint.size = Vector2(552, 18)
	_root.add_child(_hint)

	# 左侧列表区
	var list_panel := Panel.new()
	list_panel.position = Vector2(16, 72)
	list_panel.size = Vector2(340, 212)
	list_panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.05, 0.07, 0.11, 0.75),
		Color(0.70, 0.64, 0.48, 0.40),
		2, 1
	))
	_root.add_child(list_panel)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(6, 6)
	scroll.size = Vector2(328, 200)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)

	_empty_label = _label(12, Color(0.62, 0.66, 0.60))
	_empty_label.text = "空空如也"
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.position = Vector2(90, 90)
	_empty_label.size = Vector2(160, 24)
	list_panel.add_child(_empty_label)

	# 右侧详情
	var detail := Panel.new()
	detail.position = Vector2(368, 72)
	detail.size = Vector2(200, 212)
	detail.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.05, 0.07, 0.11, 0.75),
		Color(0.70, 0.64, 0.48, 0.40),
		2, 1
	))
	_root.add_child(detail)

	_detail_icon = TextureRect.new()
	_detail_icon.position = Vector2(72, 16)
	_detail_icon.size = Vector2(56, 56)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_detail_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(_detail_icon)

	_detail_name = _label(14, Color(0.96, 0.90, 0.72))
	_detail_name.position = Vector2(12, 80)
	_detail_name.size = Vector2(176, 22)
	_detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_child(_detail_name)

	_detail_meta = _label(11, Color(0.72, 0.86, 0.92))
	_detail_meta.position = Vector2(12, 104)
	_detail_meta.size = Vector2(176, 18)
	_detail_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_child(_detail_meta)

	_detail_desc = _label(11, Color(0.86, 0.88, 0.82))
	_detail_desc.position = Vector2(12, 128)
	_detail_desc.size = Vector2(176, 72)
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_child(_detail_desc)


func _set_tab(tab: String) -> void:
	_tab = tab
	_selected_id = ""
	_refresh()


func _refresh() -> void:
	if not open:
		return
	_update_tab_styles()
	var is_use := _tab == "consumable"
	_refill_banner.visible = is_use
	_slot_label.visible = is_use
	if is_use:
		_slot_label.text = "战斗携带栏 %d／%d" % [PartyData.consumable_equipped_count(), PartyData.item_slot_cap]
		_hint.text = "选中消耗道具查看效果；战斗中可从携带栏使用。"
	else:
		_hint.text = "背包存放任务道具、强化石等，不能在战斗中直接使用。"

	for child in _grid.get_children():
		child.queue_free()

	var ids: Array = PartyData.list_item_ids(_tab)
	_empty_label.visible = ids.is_empty()
	if _selected_id == "" and not ids.is_empty():
		_selected_id = str(ids[0])
	elif _selected_id != "" and not ids.has(_selected_id):
		_selected_id = str(ids[0]) if not ids.is_empty() else ""

	for id in ids:
		_grid.add_child(_make_cell(str(id)))

	_refresh_detail()


func _make_cell(item_id: String) -> Control:
	var info: Dictionary = PartyData.item_info(item_id)
	var count := PartyData.item_count(item_id)
	var max_n := int(info.get("max", 0))
	var selected := item_id == _selected_id

	var cell := Button.new()
	cell.focus_mode = Control.FOCUS_NONE
	cell.custom_minimum_size = Vector2(72, 72)
	cell.size = Vector2(72, 72)
	var bg := Color(0.16, 0.22, 0.30, 0.92) if selected else Color(0.11, 0.14, 0.20, 0.88)
	var border := Color(0.96, 0.88, 0.62, 0.95) if selected else Color(0.72, 0.66, 0.50, 0.45)
	cell.add_theme_stylebox_override("normal", _box(bg, border))
	cell.add_theme_stylebox_override("hover", _box(Color(0.20, 0.26, 0.34, 0.95), Color(0.96, 0.88, 0.66, 0.90)))
	cell.add_theme_stylebox_override("pressed", _box(Color(0.09, 0.12, 0.16, 0.95), Color(0.86, 0.78, 0.56, 0.75)))
	UiFeedback.attach_shine(cell, Color(1.0, 0.95, 0.78, 1.0), 0.22)

	var icon := TextureRect.new()
	icon.position = Vector2(16, 8)
	icon.size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := str(info.get("icon", ""))
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path) as Texture2D
	cell.add_child(icon)

	var num := Label.new()
	num.add_theme_font_override("font", _font)
	num.add_theme_font_size_override("font_size", 10)
	num.add_theme_color_override("font_color", Color(0.92, 0.94, 0.86))
	num.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	num.add_theme_constant_override("outline_size", 2)
	if max_n > 0:
		num.text = "%d／%d" % [count, max_n]
	else:
		num.text = "×%d" % count
	num.position = Vector2(4, 50)
	num.size = Vector2(64, 16)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(num)

	cell.pressed.connect(func() -> void:
		_selected_id = item_id
		_refresh()
	)
	return cell


func _refresh_detail() -> void:
	if _selected_id == "":
		_detail_name.text = "未选择"
		_detail_meta.text = ""
		_detail_desc.text = "从左侧点选道具。"
		_detail_icon.texture = null
		return
	var info: Dictionary = PartyData.item_info(_selected_id)
	var count := PartyData.item_count(_selected_id)
	var max_n := int(info.get("max", 0))
	_detail_name.text = str(info.get("name", _selected_id))
	if str(info.get("kind", "")) == "consumable":
		_detail_meta.text = "消耗 · %d／%d" % [count, max_n]
	else:
		_detail_meta.text = "背包 · ×%d" % count
	_detail_desc.text = str(info.get("desc", ""))
	var path := str(info.get("icon", ""))
	_detail_icon.texture = load(path) as Texture2D if path != "" and ResourceLoader.exists(path) else null


func _update_tab_styles() -> void:
	_style_tab(_tab_use, _tab == "consumable")
	_style_tab(_tab_bag, _tab == "bag")


func _style_tab(btn: Button, on: bool) -> void:
	var bg := Color(0.22, 0.28, 0.36, 0.95) if on else Color(0.12, 0.15, 0.20, 0.85)
	var border := Color(0.96, 0.88, 0.66, 0.92) if on else Color(0.70, 0.64, 0.48, 0.40)
	btn.add_theme_stylebox_override("normal", _box(bg, border))
	btn.add_theme_stylebox_override("hover", _box(Color(0.24, 0.30, 0.38, 0.95), Color(0.96, 0.88, 0.66, 0.90)))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.10, 0.13, 0.18, 0.94), Color(0.86, 0.78, 0.56, 0.75)))


func _tab_btn(text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size = Vector2(92, 24)
	btn.custom_minimum_size = Vector2(92, 24)
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	btn.pressed.connect(action)
	UiFeedback.attach_shine(btn, Color(1.0, 0.95, 0.78, 1.0), 0.22)
	return btn


func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	return s


func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 2)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _button(text: String, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_override("font", _font)
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	btn.add_theme_stylebox_override("normal", _box(Color(0.14, 0.18, 0.24, 0.84), Color(0.84, 0.78, 0.60, 0.55)))
	btn.add_theme_stylebox_override("hover", _box(Color(0.22, 0.28, 0.36, 0.94), Color(0.96, 0.88, 0.66, 0.92)))
	btn.add_theme_stylebox_override("pressed", _box(Color(0.10, 0.13, 0.18, 0.94), Color(0.88, 0.78, 0.56, 0.80)))
	UiFeedback.attach_shine(btn, Color(1.0, 0.95, 0.78, 1.0), 0.25)
	btn.pressed.connect(action)
	return btn
