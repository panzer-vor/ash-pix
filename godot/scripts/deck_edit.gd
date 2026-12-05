extends CanvasLayer

## 卡组编辑：左卡盒，右上主卡组，右下详情。颜色／按钮对齐队伍编辑。
## 规则见 docs/战斗底层必读.md「卡组与卡盒」。

const _Cards := preload("res://scripts/battle_cards.gd")

signal closed

var open := false
var _font: Font
var _root: Control
var _hint: Label
var _gold_label: Label
var _deck_title: Label
var _box_title: Label
var _deck_grid: GridContainer
var _box_grid: GridContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_effect: Label
var _detail_art: TextureRect
var _add_btn: Button
var _remove_btn: Button
var _sort_rarity_btn: Button
var _sort_func_btn: Button
var _filter_row: HBoxContainer

## 选中：来自主卡组则带 index；来自卡盒则 index = -1。
var _selected_id := ""
var _selected_from_deck := false
var _selected_deck_index := -1
## 卡盒：rarity | function
var _sort_mode := "rarity"
## 功能筛选："" = 全部；damage / defense / support / ailment / other
var _filter_bucket := ""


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
	PartyData.ensure_cards_ready()
	_selected_id = ""
	_selected_from_deck = false
	_selected_deck_index = -1
	if not PartyData.battle_deck.is_empty():
		_selected_id = PartyData.deck_card_id(PartyData.battle_deck[0])
		_selected_from_deck = true
		_selected_deck_index = 0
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
	title.text = "卡组"
	title.position = Vector2(16, 10)
	title.size = Vector2(72, 22)
	_root.add_child(title)

	var gold_row := HBoxContainer.new()
	gold_row.position = Vector2(90, 12)
	gold_row.add_theme_constant_override("separation", 4)
	gold_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(gold_row)
	if ResourceLoader.exists("res://assets/ui/battle-icons/coin.png"):
		var coin_ic := TextureRect.new()
		coin_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		coin_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		coin_ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		coin_ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin_ic.custom_minimum_size = Vector2(15, 15)
		coin_ic.texture = load("res://assets/ui/battle-icons/coin.png") as Texture2D
		gold_row.add_child(coin_ic)
	_gold_label = _label(12, Color(0.98, 0.86, 0.44))
	gold_row.add_child(_gold_label)

	var close_btn := _button("×", hide_edit)
	close_btn.tooltip_text = "关闭"
	close_btn.position = Vector2(546, 8)
	close_btn.custom_minimum_size = Vector2(26, 22)
	_root.add_child(close_btn)

	# —— 左：卡盒 ——
	_box_title = _label(13, Color(0.86, 0.8, 0.66))
	_box_title.position = Vector2(16, 36)
	_box_title.size = Vector2(240, 16)
	_root.add_child(_box_title)

	var sort_row := HBoxContainer.new()
	sort_row.position = Vector2(12, 52)
	sort_row.size = Vector2(250, 22)
	sort_row.add_theme_constant_override("separation", 6)
	_root.add_child(sort_row)

	_sort_rarity_btn = _button("稀有度", func() -> void:
		_sort_mode = "rarity"
		_refresh()
	)
	_sort_rarity_btn.custom_minimum_size = Vector2(64, 20)
	_sort_rarity_btn.add_theme_font_size_override("font_size", 11)
	sort_row.add_child(_sort_rarity_btn)

	_sort_func_btn = _button("功能", func() -> void:
		_sort_mode = "function"
		_refresh()
	)
	_sort_func_btn.custom_minimum_size = Vector2(52, 20)
	_sort_func_btn.add_theme_font_size_override("font_size", 11)
	sort_row.add_child(_sort_func_btn)

	_filter_row = HBoxContainer.new()
	_filter_row.position = Vector2(12, 74)
	_filter_row.size = Vector2(250, 20)
	_filter_row.add_theme_constant_override("separation", 4)
	_root.add_child(_filter_row)
	for spec in [
		["", "全", "", "全部"],
		["damage", "", "res://assets/ui/battle-icons/01-attack.png", "伤害"],
		["defense", "", "res://assets/ui/battle-icons/03-guard.png", "防御"],
		["support", "", "res://assets/ui/battle-icons/11-ap.png", "辅助"],
		["ailment", "", "res://assets/ui/battle-icons/16-vulnerable.png", "状态"],
	]:
		var key := str(spec[0])
		var lab := str(spec[1])
		var icon_path := str(spec[2])
		var tip := str(spec[3])
		var fb := _button(lab, func() -> void:
			_filter_bucket = key
			_refresh()
		)
		fb.tooltip_text = tip
		fb.custom_minimum_size = Vector2(30, 18)
		fb.add_theme_font_size_override("font_size", 10)
		if icon_path != "" and ResourceLoader.exists(icon_path):
			var cc := CenterContainer.new()
			cc.set_anchors_preset(Control.PRESET_FULL_RECT)
			cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ic := TextureRect.new()
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.custom_minimum_size = Vector2(13, 13)
			ic.texture = load(icon_path) as Texture2D
			cc.add_child(ic)
			fb.add_child(cc)
		fb.set_meta("filter_key", key)
		_filter_row.add_child(fb)

	var box_panel := Panel.new()
	box_panel.position = Vector2(12, 98)
	box_panel.size = Vector2(250, 186)
	box_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(box_panel)

	var box_scroll := ScrollContainer.new()
	box_scroll.position = Vector2(6, 6)
	box_scroll.size = Vector2(238, 174)
	box_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box_panel.add_child(box_scroll)

	_box_grid = GridContainer.new()
	_box_grid.columns = 3
	_box_grid.add_theme_constant_override("h_separation", 6)
	_box_grid.add_theme_constant_override("v_separation", 6)
	box_scroll.add_child(_box_grid)

	# —— 右上：主卡组 ——
	_deck_title = _label(14, Color(0.86, 0.8, 0.66))
	_deck_title.position = Vector2(280, 36)
	_deck_title.size = Vector2(280, 18)
	_root.add_child(_deck_title)

	var deck_panel := Panel.new()
	deck_panel.position = Vector2(276, 56)
	deck_panel.size = Vector2(292, 118)
	deck_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(deck_panel)

	var deck_scroll := ScrollContainer.new()
	deck_scroll.position = Vector2(6, 6)
	deck_scroll.size = Vector2(280, 106)
	deck_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	deck_panel.add_child(deck_scroll)

	_deck_grid = GridContainer.new()
	_deck_grid.columns = 5
	_deck_grid.add_theme_constant_override("h_separation", 4)
	_deck_grid.add_theme_constant_override("v_separation", 4)
	deck_scroll.add_child(_deck_grid)

	# —— 右下：详情 ——
	var detail_panel := Panel.new()
	detail_panel.position = Vector2(276, 182)
	detail_panel.size = Vector2(292, 102)
	detail_panel.add_theme_stylebox_override("panel", _inner_box())
	_root.add_child(detail_panel)

	_detail_art = TextureRect.new()
	_detail_art.position = Vector2(10, 10)
	_detail_art.size = Vector2(48, 48)
	_detail_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_detail_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	detail_panel.add_child(_detail_art)

	_detail_name = _label(15, Color(0.96, 0.93, 0.84))
	_detail_name.position = Vector2(66, 8)
	_detail_name.size = Vector2(140, 20)
	detail_panel.add_child(_detail_name)

	_detail_meta = _label(12, Color(0.75, 0.72, 0.62))
	_detail_meta.position = Vector2(66, 28)
	_detail_meta.size = Vector2(210, 16)
	detail_panel.add_child(_detail_meta)

	_detail_effect = _label(11, Color(0.88, 0.84, 0.72))
	_detail_effect.position = Vector2(10, 62)
	_detail_effect.size = Vector2(272, 34)
	_detail_effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_panel.add_child(_detail_effect)

	_add_btn = _button("加入", _on_add)
	_add_btn.position = Vector2(210, 8)
	_add_btn.custom_minimum_size = Vector2(68, 24)
	detail_panel.add_child(_add_btn)

	_remove_btn = _button("移出", _on_remove)
	_remove_btn.position = Vector2(210, 34)
	_remove_btn.custom_minimum_size = Vector2(68, 24)
	detail_panel.add_child(_remove_btn)

	_hint = _label(12, Color(0.95, 0.72, 0.45))
	_hint.position = Vector2(16, 292)
	_hint.size = Vector2(552, 16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_hint)


func _inner_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.05, 0.07, 0.11, 0.85)
	box.border_color = Color(0.76, 0.68, 0.50, 0.36)
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func _refresh() -> void:
	if not open:
		return
	_hint.text = ""
	_gold_label.text = str(PartyData.gold)
	_deck_title.text = "出战 %d/%d" % [PartyData.battle_deck.size(), _Cards.DECK_MAX]
	var spare_n := 0
	for id in PartyData.card_collection.keys():
		spare_n += PartyData.spare_count(str(id))
	_box_title.text = "卡盒 %d" % spare_n
	_paint_sort_buttons()
	_rebuild_deck()
	_rebuild_box()
	_rebuild_detail()


func _paint_sort_buttons() -> void:
	_tint_toggle(_sort_rarity_btn, _sort_mode == "rarity")
	_tint_toggle(_sort_func_btn, _sort_mode == "function")
	for child in _filter_row.get_children():
		if child is Button:
			var key := str(child.get_meta("filter_key", ""))
			_tint_toggle(child as Button, key == _filter_bucket)


func _tint_toggle(btn: Button, on: bool) -> void:
	var bg := Color(0.18, 0.34, 0.34, 0.90) if on else Color(0.11, 0.14, 0.20, 0.82)
	var border := Color(0.92, 0.82, 0.54, 0.90) if on else Color(0.72, 0.66, 0.52, 0.35)
	var hover := Color(0.24, 0.42, 0.42, 0.95) if on else Color(0.17, 0.22, 0.30, 0.92)
	btn.add_theme_stylebox_override("normal", _skill_box(bg, border))
	btn.add_theme_stylebox_override("hover", _skill_box(hover, Color(0.96, 0.88, 0.66, 0.92)))
	btn.add_theme_stylebox_override("pressed", _skill_box(hover, border))
	btn.add_theme_stylebox_override("focus", _skill_box(bg, border))


func _skill_box(color: Color, border := Color(0.76, 0.68, 0.50, 0.45)) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(1)
	box.set_corner_radius_all(2)
	return box


func _rebuild_deck() -> void:
	for child in _deck_grid.get_children():
		child.queue_free()
	for i in PartyData.battle_deck.size():
		var entry = PartyData.battle_deck[i]
		var id := PartyData.deck_card_id(entry)
		var bound := PartyData.deck_entry_bound(entry)
		var selected := _selected_from_deck and _selected_deck_index == i
		_deck_grid.add_child(_make_mini(id, selected, true, i, 0, bound))


func _rebuild_box() -> void:
	for child in _box_grid.get_children():
		child.queue_free()
	var rows: Array = []
	for raw in PartyData.card_collection.keys():
		var id := str(raw)
		var spare := PartyData.spare_count(id)
		if spare <= 0:
			continue
		if _filter_bucket != "" and _Cards.function_bucket(id) != _filter_bucket:
			continue
		rows.append({"id": id, "spare": spare})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _box_less(str(a.id), str(b.id))
	)
	for row in rows:
		var id := str(row.id)
		var selected := (not _selected_from_deck) and _selected_id == id
		_box_grid.add_child(_make_mini(id, selected, false, -1, int(row.spare), false))


func _box_less(a: String, b: String) -> bool:
	var ia := _Cards.info(a)
	var ib := _Cards.info(b)
	if _sort_mode == "function":
		var ba := _bucket_rank(_Cards.function_bucket(a))
		var bb := _bucket_rank(_Cards.function_bucket(b))
		if ba != bb:
			return ba < bb
	var ra := _Cards.rarity_rank(str(ia.get("rarity", "N")))
	var rb := _Cards.rarity_rank(str(ib.get("rarity", "N")))
	if ra != rb:
		return ra < rb
	return str(ia.get("name", a)) < str(ib.get("name", b))


func _bucket_rank(bucket: String) -> int:
	match bucket:
		"damage":
			return 0
		"defense":
			return 1
		"support":
			return 2
		"ailment":
			return 3
		_:
			return 4


func _make_mini(card_id: String, selected: bool, from_deck: bool, deck_index: int, stack: int, bound: bool) -> Control:
	var info := _Cards.info(card_id)
	var wrap := Panel.new()
	wrap.custom_minimum_size = Vector2(52, 70)
	wrap.size = Vector2(52, 70)
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.13, 0.19, 0.94)
	style.set_corner_radius_all(2)
	if selected:
		style.border_color = Color(0.68, 0.84, 0.98)
		style.set_border_width_all(1)
	elif bound:
		style.border_color = Color(0.95, 0.80, 0.42)
		style.set_border_width_all(1)
	else:
		style.border_color = Color(0.76, 0.68, 0.50, 0.36)
		style.set_border_width_all(1)
	style.set_content_margin_all(2)
	wrap.add_theme_stylebox_override("panel", style)

	var art := TextureRect.new()
	art.position = Vector2(6, 4)
	art.size = Vector2(40, 36)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = _card_art(card_id)
	wrap.add_child(art)

	var cost := _label(10, Color(0.95, 0.9, 0.5))
	cost.text = str(int(info.get("cost", 1)))
	cost.position = Vector2(2, 2)
	cost.size = Vector2(14, 12)
	wrap.add_child(cost)

	var name := _label(9, Color(0.94, 0.9, 0.8))
	name.text = str(info.get("name", card_id))
	name.position = Vector2(2, 42)
	name.size = Vector2(48, 24)
	name.clip_text = true
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wrap.add_child(name)

	if stack > 1:
		var badge := _label(10, Color(0.95, 0.9, 0.7))
		badge.text = "×%d" % stack
		badge.position = Vector2(30, 2)
		badge.size = Vector2(20, 12)
		wrap.add_child(badge)

	if bound:
		var lock := _label(9, Color(0.95, 0.78, 0.28))
		lock.text = "绑"
		lock.position = Vector2(34, 28)
		lock.size = Vector2(16, 12)
		wrap.add_child(lock)

	wrap.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mouse := event as InputEventMouseButton
			if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
				_selected_id = card_id
				_selected_from_deck = from_deck
				_selected_deck_index = deck_index
				_refresh()
	)
	return wrap


func _rebuild_detail() -> void:
	if _selected_id == "" or _Cards.info(_selected_id).is_empty():
		_detail_name.text = "未选中"
		_detail_meta.text = ""
		_detail_effect.text = "从卡组或卡盒点选一张牌。"
		_detail_art.texture = null
		_add_btn.disabled = true
		_remove_btn.disabled = true
		return
	var info := _Cards.info(_selected_id)
	_detail_art.texture = _card_art(_selected_id)
	_detail_name.text = str(info.get("name", _selected_id))
	var bucket := _Cards.function_bucket(_selected_id)
	_detail_meta.text = "%s · %d费 · %s" % [str(info.get("rarity", "?")), int(info.get("cost", 1)), _bucket_label(bucket)]
	var effect := str(info.get("effect", ""))
	if _selected_from_deck and _selected_deck_index >= 0 and _selected_deck_index < PartyData.battle_deck.size():
		if PartyData.deck_entry_bound(PartyData.battle_deck[_selected_deck_index]):
			effect = "【绑定】" + effect
	_detail_effect.text = effect

	var can_add := PartyData.spare_count(_selected_id) > 0 and PartyData.battle_deck.size() < _Cards.DECK_MAX
	_add_btn.disabled = not can_add

	var can_remove := false
	if _selected_from_deck and _selected_deck_index >= 0 and _selected_deck_index < PartyData.battle_deck.size():
		can_remove = PartyData.battle_deck.size() > _Cards.DECK_MIN \
			and not PartyData.deck_entry_bound(PartyData.battle_deck[_selected_deck_index])
	_remove_btn.disabled = not can_remove


func _bucket_label(bucket: String) -> String:
	match bucket:
		"damage":
			return "伤害"
		"defense":
			return "防御"
		"support":
			return "辅助"
		"ailment":
			return "异常"
		_:
			return "其它"


func _on_add() -> void:
	if _selected_id == "":
		return
	var err := PartyData.try_add_to_deck(_selected_id)
	if err != "":
		_hint.text = err
		return
	_selected_from_deck = true
	_selected_deck_index = PartyData.battle_deck.size() - 1
	_refresh()


func _on_remove() -> void:
	if not _selected_from_deck or _selected_deck_index < 0:
		_hint.text = "请先选中主卡组里的牌"
		return
	var err := PartyData.try_remove_from_deck(_selected_deck_index)
	if err != "":
		_hint.text = err
		return
	_selected_from_deck = false
	_selected_deck_index = -1
	_refresh()


func _card_art(card_id: String) -> Texture2D:
	# 优先使用 PixelLab 专属像素卡牌插画
	var direct := "res://assets/cards/%s.png" % card_id
	if ResourceLoader.exists(direct):
		return load(direct)
	var path := "res://assets/cards/card-face.png"
	match card_id:
		"strike", "strike_zero", "armor_break_strike", "weak_strike", "beat_up":
			path = "res://assets/cards/strike-hand.png"
		"guard", "shield_wall", "shield_bash", "shield_reflect":
			path = "res://assets/cards/guard-shield.png"
	if ResourceLoader.exists(path):
		return load(path)
	if ResourceLoader.exists("res://assets/cards/card-frame.png"):
		return load("res://assets/cards/card-frame.png")
	return null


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
