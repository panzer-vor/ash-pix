extends CanvasLayer

## 队伍编辑：左角色池，右上当前队伍，右下详情与技能开关。关闭即保存。

signal closed

var open := false
var _font: Font
var _selected := "kaz"
var _hint: Label
var _pool: GridContainer
var _team_row: HBoxContainer
var _team_title: Label
var _detail_name: Label
var _detail_art: TextureRect
var _detail_slots: Label
var _skill_list: VBoxContainer
var _join_btn: Button
var _root: Control
var _tip: Panel
var _tip_title: Label
var _tip_body: Label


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
	if PartyData.roster.is_empty():
		_selected = "kaz"
	elif not PartyData.roster.has(_selected):
		_selected = PartyData.roster[0]
	_refresh()


func hide_edit() -> void:
	if not open:
		return
	open = false
	visible = false
	closed.emit()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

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
	title.text = "队伍"
	title.position = Vector2(16, 10)
	title.size = Vector2(120, 22)
	_root.add_child(title)

	var close_btn := _button("×", hide_edit)
	close_btn.tooltip_text = "关闭"
	close_btn.position = Vector2(546, 8)
	close_btn.custom_minimum_size = Vector2(26, 22)
	_root.add_child(close_btn)

	var pool_panel := Panel.new()
	pool_panel.position = Vector2(12, 40)
	pool_panel.size = Vector2(250, 258)
	pool_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(pool_panel)

	_pool = GridContainer.new()
	_pool.columns = 3
	_pool.position = Vector2(10, 10)
	_pool.size = Vector2(230, 238)
	_pool.add_theme_constant_override("h_separation", 8)
	_pool.add_theme_constant_override("v_separation", 8)
	pool_panel.add_child(_pool)

	_team_title = _label(14, Color(0.86, 0.8, 0.66))
	_team_title.position = Vector2(280, 40)
	_team_title.size = Vector2(200, 18)
	_root.add_child(_team_title)

	var team_panel := Panel.new()
	team_panel.position = Vector2(276, 62)
	team_panel.size = Vector2(292, 88)
	team_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(team_panel)

	_team_row = HBoxContainer.new()
	_team_row.position = Vector2(10, 6)
	_team_row.size = Vector2(272, 76)
	_team_row.add_theme_constant_override("separation", 12)
	team_panel.add_child(_team_row)

	var detail_panel := Panel.new()
	detail_panel.position = Vector2(276, 160)
	detail_panel.size = Vector2(292, 138)
	detail_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(detail_panel)

	# 角色详情左侧展示高清全身立绘（白底相框，边缘融合自然且线性抗锯齿）
	var art_frame := Panel.new()
	art_frame.position = Vector2(6, 5)
	art_frame.size = Vector2(78, 128)
	art_frame.clip_contents = true
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_theme_stylebox_override("panel", _portrait_white_box())
	detail_panel.add_child(art_frame)

	_detail_art = TextureRect.new()
	_detail_art.position = Vector2(2, 2)
	_detail_art.size = Vector2(74, 124)
	_detail_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art_frame.add_child(_detail_art)

	_detail_name = _label(15, Color(0.96, 0.93, 0.84))
	_detail_name.position = Vector2(90, 10)
	_detail_name.size = Vector2(116, 20)
	detail_panel.add_child(_detail_name)

	_detail_slots = _label(12, Color(0.75, 0.72, 0.62))
	_detail_slots.position = Vector2(90, 32)
	_detail_slots.size = Vector2(124, 16)
	detail_panel.add_child(_detail_slots)

	_join_btn = _button("入队", _on_join_leave)
	_join_btn.position = Vector2(216, 12)
	_join_btn.custom_minimum_size = Vector2(66, 24)
	detail_panel.add_child(_join_btn)

	_skill_list = VBoxContainer.new()
	_skill_list.position = Vector2(90, 56)
	_skill_list.size = Vector2(194, 76)
	_skill_list.add_theme_constant_override("separation", 4)
	detail_panel.add_child(_skill_list)

	_hint = _label(12, Color(0.95, 0.72, 0.45))
	_hint.position = Vector2(16, 300)
	_hint.size = Vector2(552, 16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_hint)
	_build_tip()


func _inner_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.11, 0.85)
	box.border_color = Color(0.76, 0.68, 0.50, 0.36)
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func _portrait_white_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.98, 0.98, 0.97, 1.0)
	box.border_color = Color(0.78, 0.68, 0.46, 0.88)
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func _refresh() -> void:
	if not open:
		return
	_hint.text = ""
	_hide_skill_tip()
	_team_title.text = "出战 %d/%d" % [PartyData.party.size(), PartyData.party_cap]
	_rebuild_pool()
	_rebuild_team()
	_rebuild_detail()


func _rebuild_pool() -> void:
	for child in _pool.get_children():
		child.queue_free()
	for id in PartyData.roster:
		_pool.add_child(_make_char_card(id, true))


func _rebuild_team() -> void:
	for child in _team_row.get_children():
		child.queue_free()
	# 只渲染已入队成员，不画未解锁空位。
	for id in PartyData.party:
		_team_row.add_child(_make_char_card(id, false))


func _make_char_card(id: String, show_join_on_select: bool) -> Control:
	var data := PartyData.char_of(id)
	var in_team := PartyData.in_party(id)
	var selected := id == _selected
	# 队伍格要落在右上框里面，不另加黄框，也不写离队。
	var card_h := 72.0 if not show_join_on_select else (92.0 if selected else 88.0)
	var wrap := Panel.new()
	wrap.clip_contents = true
	wrap.custom_minimum_size = Vector2(70, card_h)
	wrap.size = Vector2(70, card_h)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.19, 0.92)
	style.set_corner_radius_all(2)
	if show_join_on_select and in_team:
		style.border_color = Color(0.95, 0.82, 0.44)
		style.set_border_width_all(1)
	elif show_join_on_select and selected:
		style.border_color = Color(0.68, 0.82, 0.96)
		style.set_border_width_all(1)
	else:
		style.border_color = Color(0.76, 0.68, 0.50, 0.32)
		style.set_border_width_all(1)
	style.set_content_margin_all(3)
	wrap.add_theme_stylebox_override("panel", style)

	var art_size := 44.0 if not show_join_on_select else 46.0
	var art_frame := Panel.new()
	art_frame.position = Vector2((70.0 - art_size) * 0.5, 4.0)
	art_frame.size = Vector2(art_size, art_size)
	art_frame.clip_contents = true
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_frame.add_theme_stylebox_override("panel", _portrait_white_box())
	wrap.add_child(art_frame)

	var art := TextureRect.new()
	art.position = Vector2(1.0, 1.0)
	art.size = Vector2(art_size - 2.0, art_size - 2.0)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := str(data.get("art", ""))
	if ResourceLoader.exists(path):
		art.texture = load(path)
	art_frame.add_child(art)

	var name := _label(11, Color(0.94, 0.9, 0.8))
	name.text = str(data.get("name", id))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.position = Vector2(2, art_frame.position.y + art_size + 2.0)
	name.size = Vector2(66, 14)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(name)

	# 入队/离队只写在左侧角色池。右边队伍格不写。
	if selected and show_join_on_select:
		var action := _button("离队" if in_team else "入队", func() -> void:
			_selected = id
			_on_join_leave()
		)
		action.position = Vector2(8, name.position.y + 16.0)
		action.custom_minimum_size = Vector2(54, 18)
		action.add_theme_font_size_override("font_size", 11)
		wrap.add_child(action)

	wrap.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
				_selected = id
				_refresh()
	)
	wrap.set_meta("char_id", id)
	wrap.set_meta("show_join", show_join_on_select)
	return wrap


func _rebuild_detail() -> void:
	var data := PartyData.char_of(_selected)
	if data.is_empty():
		_detail_name.text = ""
		_detail_slots.text = ""
		_join_btn.visible = false
		for child in _skill_list.get_children():
			child.queue_free()
		return
	_detail_name.text = str(data.get("name", ""))
	var full_path := str(data.get("portrait_full", data.get("art", "")))
	_detail_art.texture = load(full_path) if ResourceLoader.exists(full_path) else null
	_detail_slots.text = "槽位 %d/%d" % [PartyData.enabled_skill_count(_selected), PartyData.skill_slots(_selected)]
	if PartyData.in_party(_selected):
		_join_btn.visible = false
	else:
		_join_btn.visible = true
		_join_btn.text = "入队"

	for child in _skill_list.get_children():
		child.queue_free()
	var skills: Array = data.get("skills", [])
	for raw in skills:
		_skill_list.add_child(_make_skill_row(raw))


func _make_skill_row(skill: Dictionary) -> Control:
	var on := bool(skill.get("on", false))
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.flat = false
	row.text = ""
	row.custom_minimum_size = Vector2(188, 26)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bg := Color(0.15, 0.30, 0.28, 0.86) if on else Color(0.11, 0.14, 0.20, 0.82)
	var border := Color(0.88, 0.80, 0.52, 0.85) if on else Color(0.68, 0.62, 0.48, 0.34)
	var hover := Color(0.20, 0.38, 0.35, 0.94) if on else Color(0.16, 0.21, 0.28, 0.92)
	row.add_theme_stylebox_override("normal", _skill_box(bg, border))
	row.add_theme_stylebox_override("hover", _skill_box(hover, Color(0.96, 0.88, 0.62, 0.92)))
	row.add_theme_stylebox_override("pressed", _skill_box(hover, border))
	row.add_theme_stylebox_override("focus", _skill_box(bg, border))
	UiFeedback.attach_shine(row, Color(1.0, 0.95, 0.78, 1.0), 0.22)
	row.pressed.connect(func() -> void:
		var err := PartyData.toggle_skill(_selected, str(skill.get("id", "")))
		if err != "":
			_hint.text = err
		else:
			_refresh()
	)
	var detail := str(skill.get("detail", ""))
	if detail != "":
		row.mouse_entered.connect(func() -> void:
			_show_skill_tip(str(skill.get("name", "")), detail, row)
		)
		row.mouse_exited.connect(_hide_skill_tip)
	var icon_path := "res://assets/ui/battle-icons/13-execute.png" if str(skill.get("id", "")) == "execute" else "res://assets/ui/battle-icons/14-passive.png"
	if ResourceLoader.exists(icon_path):
		var box := CenterContainer.new()
		box.position = Vector2(6, 4)
		box.size = Vector2(18, 18)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := TextureRect.new()
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.custom_minimum_size = Vector2(15, 15)
		icon.texture = load(icon_path) as Texture2D
		box.add_child(icon)
		row.add_child(box)
	var label := _label(12, Color(0.96, 0.95, 0.86) if on else Color(0.72, 0.75, 0.78))
	label.text = str(skill.get("name", ""))
	label.position = Vector2(28, 4)
	label.size = Vector2(132, 18)
	row.add_child(label)
	if on:
		var mark := _label(14, Color(0.96, 0.86, 0.48))
		mark.text = "✓"
		mark.position = Vector2(160, 3)
		mark.size = Vector2(22, 20)
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(mark)
	return row


func _build_tip() -> void:
	_tip = Panel.new()
	_tip.visible = false
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.z_index = 20
	_tip.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.06, 0.08, 0.13, 0.95),
		Color(0.86, 0.78, 0.56, 0.88),
		3, 1
	))
	add_child(_tip)
	_tip_title = _label(12, Color(0.96, 0.90, 0.72))
	_tip_title.position = Vector2(8, 6)
	_tip_title.size = Vector2(220, 18)
	_tip.add_child(_tip_title)
	_tip_body = _label(11, Color(0.88, 0.90, 0.86))
	_tip_body.position = Vector2(8, 25)
	_tip_body.size = Vector2(220, 48)
	_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip.add_child(_tip_body)


func _show_skill_tip(skill_name: String, detail: String, row: Control) -> void:
	_tip_title.text = skill_name
	_tip_body.custom_minimum_size = Vector2(220, 0)
	_tip_body.text = detail
	var body_h := maxf(36.0, _tip_body.get_minimum_size().y)
	_tip_body.size = Vector2(220, body_h)
	_tip.size = Vector2(236, 34.0 + body_h)
	var origin := row.get_global_rect()
	var view := get_viewport().get_visible_rect().size
	# 放到技能行左边的空位，别盖住头像和名字。
	var at := Vector2(origin.position.x - _tip.size.x - 12.0, origin.position.y)
	at.x = clampf(at.x, 8.0, view.x - _tip.size.x - 8.0)
	at.y = clampf(at.y, 8.0, view.y - _tip.size.y - 8.0)
	_tip.global_position = at
	_tip.visible = true


func _hide_skill_tip() -> void:
	if _tip != null:
		_tip.visible = false


func _skill_box(color: Color, border := Color(0.76, 0.68, 0.50, 0.45)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func _on_join_leave() -> void:
	var err := ""
	if PartyData.in_party(_selected):
		err = PartyData.try_leave(_selected)
	else:
		err = PartyData.try_join(_selected)
	if err != "":
		_hint.text = err
	else:
		_refresh()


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
	btn.add_theme_stylebox_override("normal", _skill_box(Color(0.14, 0.18, 0.24, 0.84), Color(0.84, 0.78, 0.60, 0.55)))
	btn.add_theme_stylebox_override("hover", _skill_box(Color(0.22, 0.28, 0.36, 0.94), Color(0.96, 0.88, 0.66, 0.92)))
	btn.add_theme_stylebox_override("pressed", _skill_box(Color(0.10, 0.13, 0.18, 0.94), Color(0.88, 0.78, 0.56, 0.80)))
	UiFeedback.attach_shine(btn, Color(1.0, 0.95, 0.78, 1.0), 0.25)
	btn.pressed.connect(action)
	return btn
