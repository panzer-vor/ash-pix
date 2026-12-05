extends CanvasLayer

signal finished(result: String)
signal shown

const SKILL_UID := -2
const CARD_SIZE := Vector2(56, 84)
const GOLD := Color(0.78, 0.66, 0.43)
const INK := Color(0.2, 0.16, 0.12)
const PAPER := Color(0.92, 0.87, 0.74)
const MUTED := Color(0.6, 0.64, 0.63)
const HAND_RECT := Rect2(152, 242, 336, 96)
const PARTY_RECT := Rect2(12, 56, 132, 292)
const SELF_CAST_RECT := Rect2(154, 58, 332, 168)
const FOE_WIDTH := 112.0
const FOE_SPACING := 118.0
const FOE_ART_SIZE := Vector2(96, 96)
## 立绘脚底停在这条线以上，名字从脚底再往下空一截，避免高个子把名字盖住。
const FOE_FEET_Y := 86.0
const FOE_NAME_Y := 100.0
const FOE_BAR_Y := 116.0
const FOE_HP_Y := 124.0
const FOE_ICON_Y := 136.0
const IDLE_FPS := 6.5
const IDLE_FRAME_COUNT := 8
const HEALTH_DURATION := 0.3
const CARD_FOIL_SHADER := preload("res://shaders/pixel_card_foil.gdshader")
const ICON_PATHS := {
	"attack": "res://assets/ui/battle-icons/01-attack.png",
	"poison": "res://assets/ui/battle-icons/02-poison.png",
	"guard": "res://assets/ui/battle-icons/03-guard.png",
	"multi_hit": "res://assets/ui/battle-icons/04-multi-hit.png",
	"hand": "res://assets/ui/battle-icons/05-hand.png",
	"draw": "res://assets/ui/battle-icons/06-draw.png",
	"discard": "res://assets/ui/battle-icons/07-discard.png",
	"exhaust": "res://assets/ui/battle-icons/08-exhaust.png",
	"end_turn": "res://assets/ui/battle-icons/09-end-turn.png",
	"retreat": "res://assets/ui/battle-icons/10-retreat.png",
	"ap": "res://assets/ui/battle-icons/11-ap.png",
	"hp": "res://assets/ui/battle-icons/12-hp.png",
	"execute": "res://assets/ui/battle-icons/13-execute.png",
	"passive": "res://assets/ui/battle-icons/14-passive.png",
	"settings": "res://assets/ui/battle-icons/15-settings.png",
	"vulnerable": "res://assets/ui/battle-icons/16-vulnerable.png",
}

var _server: BattleServer
var _fx: BattleFx
var _result := ""
var _leader_fight := false
var _alley_mode := false
var _busy := false
var _serial := 0
var _state: Dictionary = {}
var _textures: Dictionary = {}
var _idle_frames: Dictionary = {}
var _shadow_tex: Texture2D
var _idle_clock := 0.0
var _foe_slots: Array[Dictionary] = []
var _stage: Control
var _cards: Array[Control] = []
var _active_buttons: Array[Control] = []
var _selected_uid := -1
var _hover_uid := -1
var _press_uid := -1
var _press_pos := Vector2.ZERO
var _dragging := false
var _player_anim := false
var _play_queue: Array[Dictionary] = []
var _queue_root: Control
var _battle_ap := 0
var _turn: Label
var _title: Label
var _hand_count: Label
var _draw_count: Button
var _discard_count: Button
var _exhaust_count: Button
var _hp_num: Label
var _block_box: HBoxContainer
var _block_num: Label
var _ap_text: Label
var _ap_row: HBoxContainer
var _bar: ProgressBar
var _hero_icons: HBoxContainer
var _party_root: Control
var _hand_root: Control
var _hand_backing: TextureRect
var _details: Label
var _detail_name: Label
var _end: Button
var _flee: Button
var _smite: Button
var _next: Button
var _ghost: Control
var _aim_overlay: Control
var _mouse_pos := Vector2.ZERO
var _settings: Panel
var _pile_panel: Panel
var _pile_title: Label
var _pile_sub: Label
var _pile_grid: GridContainer
var _pile_empty: Label
var _pile_desc: Label
var _hover_tip: PanelContainer
var _hover_tip_title: Label
var _hover_tip_body: Label
var _settings_open := false
var _pile_open := false
var _health_tweens: Array[Tween] = []


func _ready() -> void:
	visible = false
	layer = 20
	_server = BattleServer.new()
	_build()


func _process(delta: float) -> void:
	if not visible:
		return
	_idle_clock += delta
	for i in _foe_slots.size():
		var slot := _foe_slots[i]
		if int(slot["uid"]) < 0:
			continue
		var frames: Array = slot.get("idle_frames", [])
		if frames.is_empty():
			continue
		# 每个槽位错开相位，避免多敌同步机械晃动
		var phase := _idle_clock * IDLE_FPS + float(i) * 2.7
		var idx := int(floor(phase)) % frames.size()
		if idx != int(slot.get("idle_frame", -1)):
			slot["idle_frame"] = idx
			(slot["art"] as TextureRect).texture = frames[idx]
		var shadow: TextureRect = slot["shadow"]
		shadow.modulate.a = 0.86 + sin(phase * TAU / float(frames.size())) * 0.08
	if _aim_overlay != null and _selected_uid != -1:
		_aim_overlay.queue_redraw()


func _exit_tree() -> void:
	_serial += 1
	_clear_health_tweens()
	if _fx != null:
		_fx.stop_all()


func open_fight(leader := false, enemy_count := 1) -> void:
	_open(leader, false, enemy_count)


func open_alley_fight() -> void:
	_open(false, true)


func open_sewer_fight(encounter_id: String) -> void:
	var is_boss := (encounter_id == "boss_rat" or encounter_id == "elite_golem")
	_open(is_boss, false, 1, encounter_id)


func _open(leader: bool, alley: bool, enemy_count := 1, sewer_encounter := "") -> void:
	_serial += 1
	_leader_fight = leader
	_alley_mode = alley
	_result = ""
	_busy = false
	_player_anim = false
	_play_queue.clear()
	if _queue_root != null:
		for child in _queue_root.get_children():
			child.free()
	_battle_ap = 0
	_state = {}
	_clear_health_tweens()
	for slot in _foe_slots:
		slot["uid"] = -1
	_selected_uid = -1
	_hover_uid = -1
	_press_uid = -1
	_dragging = false
	_settings_open = false
	_pile_open = false
	_settings.visible = false
	_pile_panel.visible = false
	if _hover_tip != null:
		_hover_tip.visible = false
	_ghost.visible = false
	visible = true
	_fx.stop_all()
	if sewer_encounter != "":
		_server.start_sewer_fight(sewer_encounter)
	elif alley:
		_server.start_alley_fight()
	else:
		_server.start_fight(leader, enemy_count)
	_refresh(_server.view())
	shown.emit()


func _build() -> void:
	# 进战时克制压暗背景地图并突出中央舞台，消除怪物“飘在墙砖/杂物上”的割裂感
	var background := ColorRect.new()
	background.color = Color(0.025, 0.035, 0.055, 0.16)
	background.size = Vector2(640, 360)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.34, 0.66, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.02, 0.03, 0.05, 0.44),
		Color(0.02, 0.03, 0.05, 0.14),
		Color(0.02, 0.03, 0.05, 0.24),
		Color(0.02, 0.03, 0.05, 0.60),
	])
	var wash := GradientTexture2D.new()
	wash.gradient = gradient
	wash.fill_from = Vector2(0, 0)
	wash.fill_to = Vector2(0, 1)
	var veil := TextureRect.new()
	veil.texture = wash
	veil.size = Vector2(640, 360)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	# 中央战场柔和接地衬底，给怪物一个稳固的视觉舞台焦点
	_soft_backing(self, Vector2(124, 96), Vector2(392, 112), Color(0.02, 0.03, 0.05, 0.42))
	_turn = _text(self, "", Vector2(20, 34), Vector2(60, 18), 10, GOLD)
	_title = _text(self, "", Vector2(174, 34), Vector2(292, 18), 11)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 隐藏冗余顶部场景标题，保持画面干净通透
	_title.visible = false
	var settings_button := _icon_button("settings", _toggle_settings, Vector2(592, 32), Vector2(26, 22), "设置", 16)
	add_child(settings_button)
	_stage = Control.new()
	_stage.size = Vector2(640, 200)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	for i in 3:
		_foe_slots.append(_make_foe_slot())
	_hand_backing = _soft_backing(self, Vector2(108, 192), Vector2(414, 204), Color(0.14, 0.16, 0.17, 0.72))
	_party_root = Control.new()
	_party_root.position = Vector2(16, 60)
	_party_root.size = Vector2(128, 224)
	_party_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_party_root)
	_bar = ProgressBar.new()
	_bar.position = Vector2(20, 309)
	_bar.show_percentage = false
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_theme_stylebox_override("background", _bar_box(Color(0.04, 0.08, 0.06), Color(0.2, 0.25, 0.23)))
	_bar.add_theme_stylebox_override("fill", _clear_fill())
	_lock_bar(_bar, Vector2(114, 7), Color(0.32, 0.57, 0.36))
	add_child(_bar)
	_attach_shield_fill(_bar)
	var hp_icon := _icon_rect("hp", 12)
	hp_icon.position = Vector2(20, 295)
	add_child(hp_icon)
	_hp_num = _text(self, "", Vector2(34, 295), Vector2(52, 12), 9)
	_block_box = HBoxContainer.new()
	_block_box.position = Vector2(88, 295)
	_block_box.size = Vector2(46, 12)
	_block_box.alignment = BoxContainer.ALIGNMENT_END
	_block_box.add_theme_constant_override("separation", 2)
	_block_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block_box.add_child(_icon_rect("guard", 11))
	_block_num = Label.new()
	_block_num.add_theme_font_size_override("font_size", 8)
	_block_num.add_theme_color_override("font_color", Color(0.68, 0.86, 0.96))
	_block_num.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
	_block_num.add_theme_constant_override("shadow_offset_x", 1)
	_block_num.add_theme_constant_override("shadow_offset_y", 1)
	_block_num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_block_box.add_child(_block_num)
	_block_box.visible = false
	add_child(_block_box)
	var ap_icon := _icon_rect("ap", 13)
	ap_icon.position = Vector2(20, 325)
	add_child(ap_icon)
	_ap_text = _text(self, "", Vector2(35, 324), Vector2(32, 14), 9, PAPER)
	_ap_row = HBoxContainer.new()
	_ap_row.position = Vector2(69, 327)
	_ap_row.add_theme_constant_override("separation", 3)
	add_child(_ap_row)
	_hero_icons = HBoxContainer.new()
	_hero_icons.position = Vector2(20, 316)
	_hero_icons.add_theme_constant_override("separation", 4)
	add_child(_hero_icons)
	var hand_icon := _icon_rect("hand", 13)
	hand_icon.position = Vector2(158, 213)
	add_child(hand_icon)
	_hand_count = _text(self, "", Vector2(174, 212), Vector2(48, 14), 9, PAPER)
	_hand_root = Control.new()
	_hand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_root)
	_queue_root = Control.new()
	_queue_root.position = Vector2(506, 78)
	_queue_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_queue_root)
	_draw_count = _pile_button("draw", Vector2(158, 330), "draw", "抽牌堆")
	_exhaust_count = _pile_button("exhaust", Vector2(298, 330), "exhaust", "消耗堆")
	_discard_count = _pile_button("discard", Vector2(438, 330), "discard", "弃牌堆")
	_end = _icon_button("end_turn", _end_turn, Vector2(512, 238), Vector2(58, 26), "结束回合", 18)
	_end.add_theme_stylebox_override("normal", _box(Color(0.16, 0.25, 0.30, 0.84), Color(0.92, 0.84, 0.64, 0.72)))
	UiFeedback.attach_shine(_end, Color(1.0, 0.95, 0.76, 1.0), 0.34)
	add_child(_end)
	_flee = _icon_button("retreat", _flee_fight, Vector2(576, 238), Vector2(42, 26), "撤退", 17)
	UiFeedback.attach_shine(_flee, Color(0.95, 0.92, 0.85, 1.0), 0.22)
	add_child(_flee)
	_smite = _button("秒杀", _smite_fight)
	_smite.position = Vector2(512, 206)
	_smite.set_deferred("size", Vector2(106, 24))
	_smite.tooltip_text = "立即击败所有敌人（含头目），正常结算胜利奖励"
	_smite.add_theme_stylebox_override("normal", _box(Color(0.34, 0.12, 0.12, 0.88), Color(0.94, 0.62, 0.42, 0.82)))
	add_child(_smite)
	_next = _button("继续", _close)
	_next.position = Vector2(512, 238)
	_next.set_deferred("size", Vector2(106, 26))
	_next.visible = false
	UiFeedback.attach_shine(_next, Color(1.0, 0.94, 0.74, 1.0), 0.36)
	add_child(_next)
	# 右下角详情平时保持空净，仅在悬停卡牌／技能／意图时浮现说明
	_detail_name = _text(self, "", Vector2(507, 276), Vector2(112, 13), 9, GOLD)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.position = Vector2(507, 290)
	detail_scroll.size = Vector2(112, 56)
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(detail_scroll)
	_details = _text(detail_scroll, "", Vector2.ZERO, Vector2(102, 56), 8, MUTED)
	_details.custom_minimum_size.x = 102
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.clip_text = false
	_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_settings()
	_build_pile_panel()
	_build_hover_tip()
	_ghost = Control.new()
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.z_index = 40
	_ghost.visible = false
	add_child(_ghost)
	# 出牌指向引导层：选中自身牌时脉动高亮可用区域，选中攻击牌时绘制 HD-2D 虚点弧线
	_aim_overlay = Control.new()
	_aim_overlay.size = Vector2(640, 360)
	_aim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_overlay.z_index = 38
	_aim_overlay.draw.connect(_draw_aim_overlay)
	add_child(_aim_overlay)
	_fx = BattleFx.new()
	_fx.setup(self, _stage, _foe_slots[0]["panel"], _bar, _texture)
	_fx.build()


func _box(color: Color, border := GOLD) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	return style


func _panel(at: Vector2, size: Vector2, color := Color(0.11, 0.14, 0.19, 0.88)) -> Panel:
	var panel := Panel.new()
	panel.position = at
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", _box(color, Color(0.86, 0.80, 0.64, 0.75)))
	add_child(panel)
	return panel


func _text(parent: Node, content: String, at: Vector2, size: Vector2, font_size := 10, color := PAPER) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if color != INK:
		label.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 1)
	label.text = content
	label.position = at
	label.size = size
	# 等主题最小尺寸缓存更新后再设尺寸，避免沿用默认大字号的高度。
	label.set_deferred("size", size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


func _button(content: String, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 9)
	button.add_theme_color_override("font_color", Color(0.95, 0.93, 0.87))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.90))
	# HD-2D 轻盈半透明深蓝灰底 + 纤细暖金边，替代原本暗黑生硬块面
	button.add_theme_stylebox_override("normal", _box(Color(0.13, 0.17, 0.23, 0.78), Color(0.84, 0.78, 0.62, 0.48)))
	button.add_theme_stylebox_override("hover", _box(Color(0.21, 0.27, 0.35, 0.90), Color(0.96, 0.88, 0.66, 0.88)))
	button.add_theme_stylebox_override("pressed", _box(Color(0.10, 0.13, 0.18, 0.92), Color(0.88, 0.78, 0.56, 0.72)))
	button.add_theme_stylebox_override("disabled", _box(Color(0.11, 0.13, 0.16, 0.42), Color(0.42, 0.45, 0.48, 0.25)))
	button.text = content
	button.pressed.connect(action)
	return button


func _texture(path: String) -> Texture2D:
	if _textures.has(path):
		return _textures[path]
	if ResourceLoader.exists(path):
		var texture := load(path) as Texture2D
		if texture != null:
			_textures[path] = texture
			return texture
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var itex := ImageTexture.create_from_image(img)
			_textures[path] = itex
			return itex
	push_error("战斗界面缺少素材：%s" % path)
	return null


func _image(parent: Node, path: String, at: Vector2, size: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = _texture(path)
	image.position = at
	image.size = size
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


func _soft_backing(parent: Node, at: Vector2, size: Vector2, color: Color) -> TextureRect:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	gradient.colors = PackedColorArray([
		color, Color(color, color.a * 0.94), Color(color, color.a * 0.35), Color(color, 0.0),
	])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	var backing := TextureRect.new()
	backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backing.texture = texture
	backing.position = at
	backing.size = size
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(backing)
	return backing


func _icon_tex(key: String) -> Texture2D:
	var path: String = str(ICON_PATHS.get(key, ""))
	if path == "":
		return null
	return _texture(path)


func _icon_rect(key: String, px: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = _icon_tex(key)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.custom_minimum_size = Vector2(px, px)
	rect.size = Vector2(px, px)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _icon_button(icon_key: String, action: Callable, at: Vector2, sz: Vector2, tip: String, icon_px := 16) -> Button:
	var button := _button("", action)
	button.position = at
	button.set_deferred("size", sz)
	button.icon = _icon_tex(icon_key)
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", icon_px)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.tooltip_text = tip
	button.mouse_entered.connect(_show_detail.bind(tip, ""))
	button.mouse_exited.connect(_clear_hover_detail)
	return button


func _attach_compact_icon_label(button: Button, icon_key: String, initial_text: String, icon_px := 14) -> Label:
	# 用居中 HBoxContainer 替代 Button 默认左图标+中文字，消除图标与数字之间的尴尬大空隙
	button.text = ""
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(center)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(row)
	row.add_child(_icon_rect(icon_key, icon_px))
	var lbl := Label.new()
	lbl.text = initial_text
	lbl.add_theme_font_size_override("font_size", 9)
	lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(lbl)
	button.set_meta("count_label", lbl)
	return lbl


func _set_badge_text(button: Button, value: String) -> void:
	if button.has_meta("count_label"):
		(button.get_meta("count_label") as Label).text = value
	else:
		button.text = value


func _pile_button(icon_key: String, at: Vector2, pile: String, tip: String) -> Button:
	var button := _button("", _show_pile.bind(pile))
	button.position = at
	button.set_deferred("size", Vector2(44, 18))
	_attach_compact_icon_label(button, icon_key, "0", 13)
	button.tooltip_text = tip
	button.mouse_entered.connect(_show_detail.bind(tip, "点击查看牌堆明细"))
	button.mouse_exited.connect(_clear_hover_detail)
	add_child(button)
	return button


func _foe_idle_frames(key: String) -> Array[Texture2D]:
	if _idle_frames.has(key):
		return _idle_frames[key]
	var frames: Array[Texture2D] = []
	for i in IDLE_FRAME_COUNT:
		var path := "res://assets/battle/%s-idle/%d.png" % [key, i]
		if ResourceLoader.exists(path):
			frames.append(_texture(path))
	_idle_frames[key] = frames
	return frames


func _foe_shadow_tex() -> Texture2D:
	if _shadow_tex != null:
		return _shadow_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.45, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.01, 0.015, 0.025, 0.68),
		Color(0.01, 0.015, 0.025, 0.46),
		Color(0.01, 0.015, 0.025, 0.14),
		Color(0.01, 0.015, 0.025, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	_shadow_tex = tex
	return _shadow_tex


func _make_foe_slot() -> Dictionary:
	var panel := Control.new()
	panel.size = Vector2(FOE_WIDTH, 156)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(panel)
	# 怪物意图：居中图标 + 精简数值，悬停再显示文字说明
	var intent_wrap := CenterContainer.new()
	intent_wrap.position = Vector2(0, -4)
	intent_wrap.size = Vector2(FOE_WIDTH, 20)
	intent_wrap.z_index = 6
	intent_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(intent_wrap)
	var intent_bg := PanelContainer.new()
	intent_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var pill := _box(Color(0.09, 0.13, 0.18, 0.78), Color(0.86, 0.78, 0.58, 0.52))
	pill.content_margin_left = 5
	pill.content_margin_right = 6
	pill.content_margin_top = 1
	pill.content_margin_bottom = 1
	pill.set_corner_radius_all(3)
	intent_bg.add_theme_stylebox_override("panel", pill)
	intent_wrap.add_child(intent_bg)
	var intent_box := HBoxContainer.new()
	intent_box.alignment = BoxContainer.ALIGNMENT_CENTER
	intent_box.add_theme_constant_override("separation", 5)
	intent_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intent_bg.add_child(intent_box)
	# 柔和径向双层接地投影，固定在双脚下方
	var shadow := TextureRect.new()
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.texture = _foe_shadow_tex()
	shadow.position = Vector2((FOE_WIDTH - 78.0) * 0.5, FOE_FEET_Y - 16.0)
	shadow.size = Vector2(78, 18)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(shadow)
	# 1:1 原生 96x96 战斗专属精绘，杜绝非整数倍缩放产生的像素畸变
	var art := _image(panel, "res://assets/battle/hellhound-idle/0.png", Vector2((FOE_WIDTH - FOE_ART_SIZE.x) * 0.5, FOE_FEET_Y - FOE_ART_SIZE.y), FOE_ART_SIZE)
	var name_bg := ColorRect.new()
	name_bg.color = Color(0.03, 0.04, 0.06, 0.78)
	name_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_bg.position = Vector2(6, FOE_NAME_Y - 1)
	name_bg.size = Vector2(FOE_WIDTH - 12, 16)
	name_bg.z_index = 4
	panel.add_child(name_bg)
	var name := _text(panel, "", Vector2(0, FOE_NAME_Y), Vector2(FOE_WIDTH, 14), 10)
	name.z_index = 5
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bar := ProgressBar.new()
	bar.position = Vector2(16, FOE_BAR_Y)
	bar.z_index = 5
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _bar_box(Color(0.09, 0.07, 0.07), Color(0.24, 0.18, 0.16)))
	bar.add_theme_stylebox_override("fill", _clear_fill())
	_lock_bar(bar, Vector2(80, 6), Color(0.62, 0.24, 0.24))
	panel.add_child(bar)
	_attach_shield_fill(bar)
	var hp_row := HBoxContainer.new()
	hp_row.position = Vector2(0, FOE_HP_Y)
	hp_row.z_index = 5
	hp_row.size = Vector2(FOE_WIDTH, 12)
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_row.add_theme_constant_override("separation", 4)
	hp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hp_row)
	var hp := Label.new()
	hp.add_theme_font_size_override("font_size", 8)
	hp.add_theme_color_override("font_color", MUTED)
	hp.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
	hp.add_theme_constant_override("shadow_offset_x", 1)
	hp.add_theme_constant_override("shadow_offset_y", 1)
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_row.add_child(hp)
	var block_box := HBoxContainer.new()
	block_box.add_theme_constant_override("separation", 1)
	block_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block_box.add_child(_icon_rect("guard", 10))
	var block_label := Label.new()
	block_label.add_theme_font_size_override("font_size", 8)
	block_label.add_theme_color_override("font_color", Color(0.68, 0.86, 0.96))
	block_label.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
	block_label.add_theme_constant_override("shadow_offset_x", 1)
	block_label.add_theme_constant_override("shadow_offset_y", 1)
	block_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	block_box.add_child(block_label)
	block_box.visible = false
	hp_row.add_child(block_box)
	var icons := HBoxContainer.new()
	icons.position = Vector2(16, FOE_ICON_Y)
	icons.z_index = 5
	icons.size = Vector2(80, 14)
	icons.alignment = BoxContainer.ALIGNMENT_CENTER
	icons.add_theme_constant_override("separation", 4)
	panel.add_child(icons)
	var corners := Control.new()
	corners.size = panel.size
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	corners.visible = false
	corners.draw.connect(func():
		var rect := Rect2(Vector2(6, 12), Vector2(100, 108))
		for point in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
			var dx := 1.0 if point.x == rect.position.x else -1.0
			var dy := 1.0 if point.y == rect.position.y else -1.0
			corners.draw_line(point, point + Vector2(dx * 8, 0), GOLD, 2)
			corners.draw_line(point, point + Vector2(0, dy * 8), GOLD, 2)
	)
	panel.add_child(corners)
	var slot := {
		"panel": panel, "art": art, "shadow": shadow, "intent_bg": intent_bg, "intent_box": intent_box,
		"name": name, "bar": bar, "hp": hp, "block_box": block_box, "block_label": block_label,
		"icons": icons, "corners": corners, "uid": -1, "intent_title": "", "intent_tip": "",
		"idle_frames": [], "idle_frame": -1,
	}
	intent_bg.mouse_entered.connect(func() -> void:
		if str(slot["intent_tip"]) != "":
			_show_detail(str(slot["intent_title"]), str(slot["intent_tip"]))
	)
	intent_bg.mouse_exited.connect(_clear_hover_detail)
	return slot


func _refresh(data: Dictionary) -> void:
	if data.has("error"):
		_detail_name.text = "战斗错误"
		_details.text = str(data["error"])
		push_error(str(data["error"]))
		return
	var previous_ap := _battle_ap
	var had_state := not _state.is_empty()
	_state = data
	_battle_ap = int(data["ap"])
	_turn.text = "R%d" % int(data["turn"])
	_title.text = "洛城小巷 · 遭遇战" if _alley_mode else ("灰松林 · 头目遭遇" if _leader_fight else "灰松林 · 普通遭遇")
	var unit: Dictionary = data["unit"]
	_set_health(_bar, _hp_num, int(unit["hp"]), int(unit["maxHp"]), "", had_state, int(unit["block"]))
	var hero_block := int(unit["block"])
	_block_box.visible = hero_block > 0
	_block_num.text = str(hero_block)
	_fill_statuses(_hero_icons, unit.get("statuses", []))
	_ap_text.text = "%d/%d" % [_battle_ap, BattleServer.AP_MAX]
	var old_pips := _ap_row.get_children()
	for i in old_pips.size():
		var child := old_pips[i]
		if i >= _battle_ap and i < previous_ap:
			child.reparent(self, true)
			_fx.shatter_pip(self, child)
		else:
			child.free()
	for i in BattleServer.AP_MAX:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(8, 8)
		var style := _box(Color(0.35, 0.63, 0.73) if i < _battle_ap else Color(0.13, 0.19, 0.21), Color(0.38, 0.53, 0.55))
		pip.add_theme_stylebox_override("panel", style)
		_ap_row.add_child(pip)
	var enemies: Array = data["enemies"]
	var alive: Array[Dictionary] = []
	for enemy in enemies:
		if bool(enemy["alive"]):
			alive.append(enemy)
	for i in _foe_slots.size():
		var slot := _foe_slots[i]
		var panel: Control = slot["panel"]
		panel.visible = i < alive.size()
		if not panel.visible:
			slot["uid"] = -1
			continue
		var enemy := alive[i]
		var same_enemy := int(slot["uid"]) == int(enemy["uid"])
		slot["uid"] = int(enemy["uid"])
		# 多敌采用浅 V 字前后错落阵型（中间靠前、两侧微退半步），让双脚自然落回地面石板
		var formation_y := 56.0
		if alive.size() == 3:
			formation_y = 64.0 if i == 1 else 54.0
		panel.position = Vector2(320.0 + (float(i) - float(alive.size() - 1) * 0.5) * FOE_SPACING - FOE_WIDTH * 0.5, formation_y)
		var art: TextureRect = slot["art"]
		var custom_art := str(enemy.get("art", ""))
		var custom_sz: Vector2 = enemy.get("artSize", Vector2.ZERO)
		if custom_art != "":
			slot["idle_frames"] = []
			art.texture = _texture(custom_art)
			var use_sz := custom_sz if custom_sz != Vector2.ZERO else FOE_ART_SIZE
			art.custom_minimum_size = use_sz
			art.size = use_sz
			art.position = Vector2((FOE_WIDTH - use_sz.x) * 0.5, FOE_FEET_Y - use_sz.y)
		else:
			var foe_key := "blackcoat" if _alley_mode else "hellhound"
			var frames := _foe_idle_frames(foe_key)
			slot["idle_frames"] = frames
			if not frames.is_empty():
				var start_idx := int(floor(_idle_clock * IDLE_FPS + float(i) * 2.7)) % frames.size()
				slot["idle_frame"] = start_idx
				art.texture = frames[start_idx]
			else:
				art.texture = _texture("res://assets/blackcoat-south.png" if _alley_mode else "res://assets/hellhound/south.png")
			art.custom_minimum_size = FOE_ART_SIZE
			art.size = FOE_ART_SIZE
			art.position = Vector2((FOE_WIDTH - FOE_ART_SIZE.x) * 0.5, FOE_FEET_Y - FOE_ART_SIZE.y)
		art.scale = Vector2.ONE
		# 小巷三敌按职责加极克制的冷色/幽绿调性微差，既保持暗黑刺客统一感又一眼辨识
		var foe_tint := Color.WHITE
		if _alley_mode and enemies.size() >= 3:
			var eid := int(enemy["uid"])
			if eid == 1:
				foe_tint = Color(0.86, 1.0, 0.88)
			elif eid == 2:
				foe_tint = Color(0.86, 0.93, 1.06)
		art.modulate = foe_tint
		# 多敌时左翼角色朝向中路形成包夹阵型，打破复制粘贴感
		art.flip_h = alive.size() > 1 and i == 0
		var shadow: TextureRect = slot["shadow"]
		shadow.size = Vector2(84, 24) if _leader_fight else Vector2(78, 22)
		shadow.position = Vector2((FOE_WIDTH - shadow.size.x) * 0.5, FOE_FEET_Y - 16.0)
		var foe_name := str(enemy["name"]) + (" %s" % char(65 + int(enemy["uid"])) if enemies.size() > 1 else "")
		_refresh_foe_intent(slot, enemy, foe_name)
		var name_label: Label = slot["name"]
		name_label.text = foe_name
		_show_enemy_health(slot, enemy, same_enemy)
		_fill_statuses(slot["icons"], enemy.get("statuses", []))
		(slot["corners"] as Control).visible = false
	var pile: Dictionary = data["pile"]
	_set_badge_text(_draw_count, str(int(pile["draw"])))
	_set_badge_text(_discard_count, str(int(pile["discard"])))
	_set_badge_text(_exhaust_count, str(int(pile["exhaust"])))
	_hand_count.text = "%d/%d" % [data["skills"].size(), BattleServer.HAND_MAX]
	_build_party()
	_build_hand(data["skills"])
	var result := str(data["result"])
	if result == "win" or result == "flee":
		_result = result
		if result == "win":
			var reward_gold := int(data.get("rewardGold", 0))
			if reward_gold > 0:
				PartyData.add_gold(reward_gold)
			UiFeedback.show_victory_banner(reward_gold)
		_close()
	elif result == "lose":
		_result = result
		_end.visible = false
		_flee.visible = false
		_smite.visible = false
		_next.visible = true
		_detail_name.text = "战斗失败"
		_details.text = "点击继续返回"
	else:
		_end.visible = true
		_flee.visible = true
		_smite.visible = true
		_next.visible = false
		_clear_hover_detail()
	_sync_disabled()


func _refresh_foe_intent(slot: Dictionary, enemy: Dictionary, foe_name: String) -> void:
	# 以像素图标 + 精简数字呈现敌人意图，悬停查看完整中文说明
	var box: HBoxContainer = slot["intent_box"]
	var bg: PanelContainer = slot["intent_bg"]
	for child in box.get_children():
		child.free()
	var items: Array = enemy.get("intentItems", [])
	bg.visible = not items.is_empty()
	slot["intent_title"] = foe_name
	slot["intent_tip"] = str(enemy.get("intent", ""))
	bg.tooltip_text = ""
	for item in items:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 2)
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon_key := str(item.get("icon", "attack"))
		pair.add_child(_icon_rect(icon_key, 14))
		var num := Label.new()
		num.text = str(item.get("text", ""))
		num.add_theme_font_size_override("font_size", 10)
		var color := Color(0.98, 0.89, 0.68)
		if icon_key == "poison":
			color = Color(0.68, 0.92, 0.56)
		elif icon_key == "guard":
			color = Color(0.68, 0.88, 0.98)
		elif icon_key == "attack" or icon_key == "multi_hit":
			color = Color(0.98, 0.78, 0.64)
		num.add_theme_color_override("font_color", color)
		num.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
		num.add_theme_constant_override("shadow_offset_x", 1)
		num.add_theme_constant_override("shadow_offset_y", 1)
		num.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_child(num)
		box.add_child(pair)


func _fill_statuses(container: HBoxContainer, statuses: Array) -> void:
	for child in container.get_children():
		child.free()
	var icon_map := {
		"poison": "poison",
		"vulnerable": "vulnerable",
		"strength": "execute",
		"sword_intent": "passive",
	}
	var names := {
		"strength": "力量",
		"weak": "虚弱",
		"vulnerable": "易伤",
		"poison": "中毒",
		"stun": "眩晕",
		"sword_intent": "剑意",
	}
	for status in statuses:
		var id := str(status["id"])
		var count := int(status["n"])
		var icon_key := str(icon_map.get(id, ""))
		var detail_text := (
			"当前 %d 层；受击时每层减伤 1，下次攻击首段额外 +%d 伤害并消耗。" % [count, count]
			if id == "sword_intent"
			else "当前层数：%d" % count
		)
		if icon_key != "":
			var pair := HBoxContainer.new()
			pair.add_theme_constant_override("separation", 1)
			pair.tooltip_text = "%s %d" % [str(names.get(id, id)), count]
			pair.mouse_filter = Control.MOUSE_FILTER_STOP
			pair.mouse_entered.connect(_show_detail.bind(str(names.get(id, id)), detail_text))
			pair.mouse_exited.connect(_clear_hover_detail)
			pair.add_child(_icon_rect(icon_key, 11))
			var num := Label.new()
			num.text = str(count)
			num.add_theme_font_size_override("font_size", 8)
			num.add_theme_color_override("font_color", Color(0.76, 0.94, 1.0) if id == "sword_intent" else Color(0.86, 0.90, 0.74))
			num.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.025, 0.95))
			num.add_theme_constant_override("shadow_offset_x", 1)
			num.add_theme_constant_override("shadow_offset_y", 1)
			num.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pair.add_child(num)
			container.add_child(pair)
		else:
			var chip := Label.new()
			chip.text = "%s%d" % [str(names.get(id, id)), count]
			chip.add_theme_font_size_override("font_size", 7)
			chip.add_theme_color_override("font_color", Color(0.75, 0.79, 0.64))
			container.add_child(chip)


func _show_enemy_health(slot: Dictionary, enemy: Dictionary, animate := true) -> void:
	var bar: ProgressBar = slot["bar"]
	var hp: Label = slot["hp"]
	var block := int(enemy["block"])
	(slot["block_box"] as Control).visible = block > 0
	(slot["block_label"] as Label).text = str(block)
	_set_health(bar, hp, int(enemy["hp"]), int(enemy["maxHp"]), "", animate, block)


func _bar_box(color: Color, border: Color) -> StyleBoxFlat:
	var style := _box(color, border)
	style.set_content_margin_all(0)
	return style


func _clear_fill() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.set_border_width_all(0)
	style.set_content_margin_all(0)
	return style


func _lock_bar(bar: ProgressBar, sz: Vector2, hp_color: Color) -> void:
	bar.custom_minimum_size = sz
	bar.size = sz
	bar.set_meta("bar_size", sz)
	bar.set_meta("hp_color", hp_color)
	bar.set_deferred("size", sz)


func _attach_shield_fill(bar: ProgressBar) -> void:
	bar.clip_contents = true
	var hp_fill := ColorRect.new()
	hp_fill.color = bar.get_meta("hp_color", Color(0.32, 0.57, 0.36))
	hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(hp_fill)
	bar.set_meta("hp_fill", hp_fill)
	var fill := ColorRect.new()
	fill.color = Color(0.36, 0.64, 0.96, 0.96)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.visible = false
	bar.add_child(fill)
	bar.set_meta("shield_fill", fill)


func _place_shield(bar: ProgressBar, hp_value: float, maximum: int) -> void:
	var hp_fill: ColorRect = bar.get_meta("hp_fill", null)
	var fill: ColorRect = bar.get_meta("shield_fill", null)
	if hp_fill == null or fill == null:
		return
	var locked: Vector2 = bar.get_meta("bar_size", bar.size)
	if bar.size.y > locked.y + 0.5 or bar.size.x > locked.x + 0.5:
		bar.size = locked
	var block := maxi(int(bar.get_meta("shield_n", 0)), 0)
	var inner_w := maxf(locked.x - 2.0, 1.0)
	var inner_h := maxf(locked.y - 2.0, 1.0)
	var denom := float(maxi(maximum, 1))
	var total := hp_value + float(block)
	if total > denom:
		denom = total
	var hp_px := int(round(inner_w * hp_value / denom))
	var blk_px := int(round(inner_w * float(block) / denom))
	hp_px = clampi(hp_px, 0, int(inner_w))
	blk_px = clampi(blk_px, 0, int(inner_w) - hp_px)
	hp_fill.color = bar.get_meta("hp_color", hp_fill.color)
	hp_fill.position = Vector2(1, 1)
	hp_fill.size = Vector2(hp_px, inner_h)
	hp_fill.visible = hp_px > 0
	if blk_px <= 0:
		fill.visible = false
		return
	# 盾从血的最后一个像素接上，中间不留底色缝
	var shield_x := 1 + hp_px
	if hp_px > 0:
		shield_x -= 1
		blk_px += 1
	fill.position = Vector2(shield_x, 1)
	fill.size = Vector2(blk_px, inner_h)
	fill.visible = true


func _set_health(bar: ProgressBar, label: Label, hp: int, maximum: int, suffix: String, animate: bool, block := -1) -> void:
	if block >= 0:
		bar.set_meta("shield_n", block)
	var previous_target := int(bar.get_meta("health_target", -1))
	bar.set_meta("health_target", hp)
	var current: Tween = bar.get_meta("health_tween") if bar.has_meta("health_tween") else null
	if previous_target == hp and current != null and current.is_valid():
		_place_shield(bar, bar.value, maximum)
		return
	if current != null and current.is_valid():
		current.kill()
	bar.max_value = maximum
	if not animate or bar.value <= hp:
		bar.value = hp
		label.text = "%d / %d%s" % [hp, maximum, suffix]
		_place_shield(bar, float(hp), maximum)
		return
	var update := func(value: float):
		bar.max_value = maximum
		bar.value = value
		label.text = "%d / %d%s" % [ceili(value), maximum, suffix]
		_place_shield(bar, value, maximum)
	var tween := create_tween()
	tween.tween_method(update, bar.value, float(hp), HEALTH_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	bar.set_meta("health_tween", tween)
	_health_tweens = _health_tweens.filter(func(item: Tween): return item.is_valid())
	_health_tweens.append(tween)


func _present_health(data: Dictionary) -> void:
	var unit: Dictionary = data["unit"]
	_set_health(_bar, _hp_num, int(unit["hp"]), int(unit["maxHp"]), "", true, int(unit["block"]))
	for slot in _foe_slots:
		if int(slot["uid"]) < 0:
			continue
		for enemy in data["enemies"]:
			if int(enemy["uid"]) == int(slot["uid"]):
				_show_enemy_health(slot, enemy)
				break


func _clear_health_tweens() -> void:
	for tween in _health_tweens:
		if tween.is_valid():
			tween.kill()
	_health_tweens.clear()


func _build_party() -> void:
	_active_buttons.clear()
	for child in _party_root.get_children():
		child.free()
	var team: Array = _state.get("party", [])
	for i in mini(4, team.size()):
		var row := Control.new()
		row.position = Vector2(0, i * 56)
		row.size = Vector2(128, 52)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_party_root.add_child(row)
		var member: Dictionary = team[i]
		_soft_backing(row, Vector2(-14, -10), Vector2(158, 70), Color(0.08, 0.11, 0.15, 0.58))
		var frame := _make_hd2d_portrait_frame()
		row.add_child(frame)
		row.set_meta("frame", frame)
		var portrait := _image(row, str(member["art"]), Vector2(3, 3), Vector2(38, 38))
		portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_text(row, str(member["name"]), Vector2(52, 0), Vector2(76, 14), 10)
		var equipped: Array = member["skills"]
		var active: Dictionary = {}
		for skill in equipped:
			if bool(skill.get("active", false)):
				active = skill
				break
		var passive_index := 0
		var passive_y := 38.0 if not active.is_empty() else 20.0
		for skill in equipped:
			if bool(skill.get("active", false)):
				continue
			var passive := _icon_rect("passive", 14)
			passive.position = Vector2(52 + passive_index * 16, passive_y)
			passive.mouse_filter = Control.MOUSE_FILTER_STOP
			passive.set_meta("skill_name", str(skill["name"]))
			passive.mouse_entered.connect(_show_skill_tip.bind(passive, str(skill["name"]), str(skill["detail"])))
			passive.mouse_exited.connect(_hide_skill_tip)
			row.add_child(passive)
			passive_index += 1
		row.set_meta("has_active", not active.is_empty())
		if active.is_empty():
			continue
		var button := _button("", _select_active)
		button.position = Vector2(52, 16)
		button.set_deferred("size", Vector2(44, 20))
		_attach_compact_icon_label(button, "execute", str(int(active["ap"])), 13)
		var active_title := "%s · %d AP" % [str(active["name"]), int(active["ap"])]
		button.set_meta("uid", SKILL_UID)
		button.set_meta("can", bool(active["can"]))
		button.set_meta("needs", true)
		button.set_meta("title", active_title)
		button.set_meta("detail", str(active["detail"]))
		button.set_meta("ap", int(active["ap"]))
		button.mouse_entered.connect(_show_skill_tip.bind(button, active_title, str(active["detail"])))
		button.mouse_entered.connect(func(): frame.modulate = Color(1.15, 1.1, 0.9))
		button.mouse_exited.connect(func():
			_hide_skill_tip()
			_layout_hand()
		)
		UiFeedback.attach_shine(button, Color(1.0, 0.93, 0.72, 1.0), 0.30)
		row.add_child(button)
		_active_buttons.append(button)


func _make_hd2d_portrait_frame() -> Panel:
	# 半透明灰底，让林地图从框里透出来；暗金细边 + 四角金折角。
	var frame := Panel.new()
	frame.size = Vector2(44, 44)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _box(Color(0.28, 0.30, 0.32, 0.42), Color(0.76, 0.66, 0.42, 0.95)))
	var trim := Control.new()
	trim.size = Vector2(44, 44)
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trim.draw.connect(func() -> void:
		var c := Color(0.72, 0.58, 0.30, 0.92)
		var inset := 2.0
		var span := 5.0
		var w := 44.0 - inset
		var h := 44.0 - inset
		trim.draw_line(Vector2(inset, inset), Vector2(inset + span, inset), c, 1.0)
		trim.draw_line(Vector2(inset, inset), Vector2(inset, inset + span), c, 1.0)
		trim.draw_line(Vector2(w, inset), Vector2(w - span, inset), c, 1.0)
		trim.draw_line(Vector2(w, inset), Vector2(w, inset + span), c, 1.0)
		trim.draw_line(Vector2(inset, h), Vector2(inset + span, h), c, 1.0)
		trim.draw_line(Vector2(inset, h), Vector2(inset, h - span), c, 1.0)
		trim.draw_line(Vector2(w, h), Vector2(w - span, h), c, 1.0)
		trim.draw_line(Vector2(w, h), Vector2(w, h - span), c, 1.0)
	)
	frame.add_child(trim)
	return frame


func _build_hand(skills: Array) -> void:
	_cards.clear()
	for child in _hand_root.get_children():
		child.free()
	var queued := {}
	for item in _play_queue:
		queued[int(item["uid"])] = true
	var shown: Array = []
	for skill in skills:
		if not queued.has(int(skill["uid"])):
			shown.append(skill)
	var width := CARD_SIZE.x
	var step := minf(48.0, (HAND_RECT.size.x - width - 12.0) / float(maxi(1, shown.size() - 1)))
	var total := width + step * float(maxi(0, shown.size() - 1))
	var left := HAND_RECT.position.x + (HAND_RECT.size.x - total) * 0.5
	for i in shown.size():
		var skill: Dictionary = shown[i]
		var card := _make_card(skill)
		var base := Vector2(left + i * step, 242 + absf(float(i) - float(shown.size() - 1) * 0.5) * 0.5)
		card.position = base
		card.set_meta("base", base)
		card.set_meta("order", i)
		_hand_root.add_child(card)
		_cards.append(card)
	_layout_hand()


func _make_card(skill: Dictionary) -> Control:
	# HD-2D 典雅通透卡面：深靛蓝灰底 + 暖象牙金细框 + 四角金折角 + 类型柔光顶条 + 清晰暖白字
	var card := Control.new()
	card.size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var art_id := str(skill.get("art", "strike"))
	var bucket := str(skill.get("bucket", "damage"))
	var accent_col := Color(0.88, 0.44, 0.34)
	if bucket == "defense":
		accent_col = Color(0.42, 0.72, 0.90)
	elif bucket == "support":
		accent_col = Color(0.92, 0.78, 0.40)
	elif bucket == "ailment":
		accent_col = Color(0.70, 0.50, 0.88)
	var bg := Panel.new()
	bg.size = CARD_SIZE
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_style := _box(Color(0.11, 0.14, 0.20, 0.94), Color(0.86, 0.79, 0.62, 0.85))
	bg_style.set_corner_radius_all(3)
	bg.add_theme_stylebox_override("panel", bg_style)
	card.add_child(bg)
	# 内侧纤细金线与四角折角
	var trim := Control.new()
	trim.size = CARD_SIZE
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trim.draw.connect(func() -> void:
		var inner := Rect2(Vector2(2.5, 2.5), CARD_SIZE - Vector2(5.0, 5.0))
		trim.draw_rect(inner, Color(0.86, 0.79, 0.62, 0.28), false, 1.0)
		var c := Color(0.98, 0.90, 0.68, 0.88)
		var l := 4.5
		trim.draw_line(Vector2(3, 3), Vector2(3 + l, 3), c, 1.0)
		trim.draw_line(Vector2(3, 3), Vector2(3, 3 + l), c, 1.0)
		trim.draw_line(Vector2(CARD_SIZE.x - 3, 3), Vector2(CARD_SIZE.x - 3 - l, 3), c, 1.0)
		trim.draw_line(Vector2(CARD_SIZE.x - 3, 3), Vector2(CARD_SIZE.x - 3, 3 + l), c, 1.0)
		trim.draw_line(Vector2(3, CARD_SIZE.y - 3), Vector2(3 + l, CARD_SIZE.y - 3), c, 1.0)
		trim.draw_line(Vector2(3, CARD_SIZE.y - 3), Vector2(3, CARD_SIZE.y - 3 - l), c, 1.0)
		trim.draw_line(Vector2(CARD_SIZE.x - 3, CARD_SIZE.y - 3), Vector2(CARD_SIZE.x - 3 - l, CARD_SIZE.y - 3), c, 1.0)
		trim.draw_line(Vector2(CARD_SIZE.x - 3, CARD_SIZE.y - 3), Vector2(CARD_SIZE.x - 3, CARD_SIZE.y - 3 - l), c, 1.0)
	)
	card.add_child(trim)
	# 顶部类型柔光色条
	var accent := ColorRect.new()
	accent.position = Vector2(4, 4)
	accent.size = Vector2(CARD_SIZE.x - 8, 2)
	accent.color = accent_col
	accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(accent)
	# 插图底衬框（微透深蓝托起 PixelLab 专属像素插图）
	var art_well := Panel.new()
	art_well.position = Vector2(6, 10)
	art_well.size = Vector2(CARD_SIZE.x - 12, 34)
	art_well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_well.add_theme_stylebox_override("panel", _box(Color(0.07, 0.10, 0.15, 0.80), Color(accent_col.r, accent_col.g, accent_col.b, 0.35)))
	card.add_child(art_well)
	var art_path := "res://assets/cards/%s.png" % art_id
	if not ResourceLoader.exists(art_path):
		art_path = "res://assets/cards/guard.png" if bucket == "defense" else "res://assets/cards/strike.png"
	_image(card, art_path, Vector2(12, 11), Vector2(32, 32))
	# 左上 AP 费用徽章
	var badge := Panel.new()
	badge.position = Vector2(2, 2)
	badge.size = Vector2(14, 14)
	var badge_style := _box(Color(0.18, 0.36, 0.48, 0.96), Color(0.86, 0.90, 0.78, 0.92))
	badge_style.set_corner_radius_all(7)
	badge.add_theme_stylebox_override("panel", badge_style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(badge)
	var cost := _text(card, str(skill["ap"]), Vector2(2, 1), Vector2(14, 15), 9, Color(1.0, 0.98, 0.90))
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 底部标题与精简数值
	var title := _text(card, str(skill["name"]), Vector2(3, 46), Vector2(CARD_SIZE.x - 6, 13), 9, Color(0.98, 0.94, 0.82))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var divider := ColorRect.new()
	divider.position = Vector2(10, 59)
	divider.size = Vector2(CARD_SIZE.x - 20, 1)
	divider.color = Color(0.86, 0.79, 0.62, 0.32)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(divider)
	var effect := _text(card, str(skill["effect"]), Vector2(4, 61), Vector2(CARD_SIZE.x - 8, 21), 7, Color(0.82, 0.88, 0.92))
	effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect.add_theme_constant_override("line_spacing", 0)
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var is_exhaust := bool(skill.get("exhaust", false))
	var is_special := is_exhaust or (str(skill.get("id", "")) not in ["strike", "guard"])
	# 像素阶梯流光层（消耗牌/特殊高阶牌自带流光；基础牌仅悬停/选中时亮起）
	var foil := ColorRect.new()
	foil.position = Vector2(3, 3)
	foil.size = CARD_SIZE - Vector2(6, 6)
	foil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fmat := ShaderMaterial.new()
	fmat.shader = CARD_FOIL_SHADER
	fmat.set_shader_parameter("foil_color", Color(1.0, 0.72, 0.38, 1.0) if is_exhaust else Color(1.0, 0.94, 0.72, 1.0))
	fmat.set_shader_parameter("intensity", 0.30 if is_special else 0.24)
	fmat.set_shader_parameter("phase_offset", float(int(skill.get("uid", 0)) % 7) * 0.45)
	foil.material = fmat
	foil.visible = is_special and bool(skill.get("can", true))
	card.add_child(foil)
	card.set_meta("foil", foil)
	card.set_meta("exhaust", is_exhaust)
	card.set_meta("special", is_special)
	card.set_meta("uid", int(skill["uid"]))
	card.set_meta("needs", bool(skill["needsTarget"]))
	card.set_meta("can", bool(skill["can"]))
	card.set_meta("title", str(skill["name"]))
	card.set_meta("detail", "%d AP · %s\n%s" % [int(skill["ap"]), str(skill["typeLine"]), str(skill["desc"])])
	card.set_meta("ap", int(skill["ap"]))
	card.set_meta("kind", str(skill["art"]))
	if not bool(skill["can"]):
		card.modulate = Color(0.55, 0.58, 0.60)
	return card


func _layout_hand() -> void:
	for card in _cards:
		var uid := int(card.get_meta("uid"))
		var lifted := uid == _hover_uid or uid == _selected_uid
		var foil: CanvasItem = card.get_meta("foil", null)
		if foil != null:
			foil.visible = bool(card.get_meta("can", true)) and (bool(card.get_meta("special", false)) or lifted)
		var target: Vector2 = card.get_meta("base")
		if lifted:
			target.y -= 14
		card.z_index = 12 if lifted else int(card.get_meta("order"))
		card.pivot_offset = CARD_SIZE * 0.5
		var target_scale := Vector2(1.04, 1.04) if lifted else Vector2.ONE
		# 首次布局直接就位；仅在悬停/选中状态变化时触发缓动，避免每帧重建 Tween
		if not card.has_meta("_layout_lifted"):
			card.set_meta("_layout_lifted", lifted)
			card.position = target
			card.scale = target_scale
		elif card.get_meta("_layout_lifted") != lifted:
			card.set_meta("_layout_lifted", lifted)
			if card.has_meta("_layout_tw"):
				var old_tw: Variant = card.get_meta("_layout_tw")
				if old_tw is Tween and (old_tw as Tween).is_valid():
					(old_tw as Tween).kill()
			var tw := create_tween().set_parallel(true).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(card, "position", target, 0.10)
			tw.tween_property(card, "scale", target_scale, 0.10)
			card.set_meta("_layout_tw", tw)
	for row in _party_root.get_children():
		var frame: Control = row.get_meta("frame")
		frame.modulate = Color(1.22, 1.16, 0.96) if _selected_uid == SKILL_UID and bool(row.get_meta("has_active")) else Color.WHITE


func _show_detail(title: String, body: String) -> void:
	_detail_name.text = title
	_details.text = body
	_details.add_theme_color_override("font_color", PAPER)


func _clear_hover_detail() -> void:
	if _selected_uid != -1 or _result == "lose":
		return
	_detail_name.text = ""
	_details.text = ""


func _select_active() -> void:
	if _busy or _settings_open or _pile_open:
		return
	for button in _active_buttons:
		if bool(button.get_meta("can")):
			_selected_uid = SKILL_UID
			_hide_skill_tip()
			_show_detail(str(button.get_meta("title")), str(button.get_meta("detail")))
			_layout_hand()
			if _aim_overlay != null:
				_aim_overlay.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or _result != "":
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and key.keycode == KEY_ESCAPE:
			if _pile_open:
				_hide_pile()
			elif _settings_open:
				_toggle_settings()
			else:
				_cancel_selection()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var rmouse := event as InputEventMouseButton
		if rmouse.pressed and rmouse.button_index == MOUSE_BUTTON_RIGHT:
			if _pile_open:
				_hide_pile()
				get_viewport().set_input_as_handled()
				return
			if _settings_open:
				_toggle_settings()
				get_viewport().set_input_as_handled()
				return
			if _selected_uid != -1 or _press_uid != -1 or _dragging:
				_cancel_selection()
				get_viewport().set_input_as_handled()
				return
		# 点在牌堆弹窗外部空白处，顺手关闭牌堆查看
		if rmouse.pressed and rmouse.button_index == MOUSE_BUTTON_LEFT and _pile_open:
			if not _pile_panel.get_global_rect().has_point(rmouse.position):
				_hide_pile()
				get_viewport().set_input_as_handled()
				return
	if _settings_open or _pile_open:
		return
	if _busy and not _player_anim:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		_mouse_pos = motion.position
		if _press_uid != -1 and motion.position.distance_to(_press_pos) > 6:
			if not _dragging:
				_start_drag()
			_ghost.position = motion.position - CARD_SIZE * 0.5
		if not _dragging:
			var prev_hover := _hover_uid
			var card := _card_at(motion.position)
			_hover_uid = int(card.get_meta("uid")) if card != null else -1
			if card != null:
				_show_detail(str(card.get_meta("title")), str(card.get_meta("detail")))
			elif prev_hover != -1:
				_clear_hover_detail()
			_layout_hand()
		_highlight_target(motion.position)
		if _aim_overlay != null and _selected_uid != -1:
			_aim_overlay.queue_redraw()
		return
	if not event is InputEventMouseButton:
		return
	var mouse := event as InputEventMouseButton
	if mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	if mouse.pressed:
		var card := _card_at(mouse.position)
		if card != null:
			_show_detail(str(card.get_meta("title")), str(card.get_meta("detail")))
			if not bool(card.get_meta("can")):
				return
			_selected_uid = int(card.get_meta("uid"))
			_press_uid = _selected_uid
			_press_pos = mouse.position
			_layout_hand()
			get_viewport().set_input_as_handled()
			return
		var active := _active_at(mouse.position)
		if active != null and bool(active.get_meta("can")):
			_selected_uid = SKILL_UID
			_press_uid = SKILL_UID
			_press_pos = mouse.position
			_show_detail(str(active.get_meta("title")), str(active.get_meta("detail")))
			_layout_hand()
			get_viewport().set_input_as_handled()
			return
		if _selected_uid != -1:
			var played := _try_enqueue(mouse.position) if _player_anim else _try_play_at(mouse.position)
			if played:
				get_viewport().set_input_as_handled()
			elif HAND_RECT.has_point(mouse.position) or _target_at(mouse.position) >= 0:
				_cancel_selection()
		return
	if _press_uid == -1:
		return
	var dragged := _dragging
	_press_uid = -1
	_dragging = false
	_ghost.visible = false
	_highlight_target(Vector2(-100, -100))
	if dragged:
		var played_drag := _try_enqueue(mouse.position) if _player_anim else _try_play_at(mouse.position)
		if not played_drag:
			_cancel_selection()
		get_viewport().set_input_as_handled()


func _card_at(point: Vector2) -> Control:
	var best: Control = null
	for card in _cards:
		if not card.visible:
			continue
		if card.get_global_rect().has_point(point) and (best == null or card.z_index > best.z_index):
			best = card
	return best


func _active_at(point: Vector2) -> Control:
	for button in _active_buttons:
		if button.get_global_rect().has_point(point):
			return button
	return null


func _selected_card() -> Control:
	for card in _cards:
		if int(card.get_meta("uid")) == _selected_uid:
			return card
	for button in _active_buttons:
		if _selected_uid == SKILL_UID:
			return button
	return null


func _target_at(point: Vector2) -> int:
	for slot in _foe_slots:
		var panel: Control = slot["panel"]
		if panel.visible and panel.get_global_rect().has_point(point):
			return int(slot["uid"])
	return -1


func _highlight_target(point: Vector2) -> void:
	var uid := _target_at(point)
	var selected := _selected_card()
	var needs := selected == null or bool(selected.get_meta("needs"))
	var enemies: Array = _state.get("enemies", [])
	for slot in _foe_slots:
		var sid := int(slot["uid"])
		var locked := needs and sid == uid and uid >= 0
		(slot["corners"] as Control).visible = locked
		var art: TextureRect = slot["art"]
		if _busy and not _player_anim:
			continue
		if locked:
			art.material = _fx.get_target_outline_mat()
		else:
			var poisoned := false
			for item in enemies:
				if int(item.get("uid", -1)) == sid:
					for st in item.get("statuses", []):
						if st is Dictionary and str((st as Dictionary).get("id", "")) == "poison" and int((st as Dictionary).get("n", 0)) > 0:
							poisoned = true
							break
					break
			art.material = _fx.get_poison_outline_mat() if poisoned else null


func _start_drag() -> void:
	var source := _selected_card()
	if source == null:
		return
	_dragging = true
	for child in _ghost.get_children():
		child.free()
	if _selected_uid == SKILL_UID:
		var panel := Panel.new()
		panel.size = CARD_SIZE
		panel.add_theme_stylebox_override("panel", _box(Color(0.17, 0.24, 0.2)))
		_ghost.add_child(panel)
		_text(panel, "斩杀", Vector2(5, 28), Vector2(46, 20), 12)
	else:
		var copy := source.duplicate() as Control
		copy.position = Vector2.ZERO
		_ghost.add_child(copy)
	_ghost.visible = true


func _draw_aim_overlay() -> void:
	if _selected_uid == -1 or (_busy and not _player_anim):
		return
	var source := _selected_card()
	if source == null:
		return
	var needs := bool(source.get_meta("needs"))
	var pulse := 0.58 + sin(_idle_clock * 7.5) * 0.24
	if not needs:
		# 自身牌（防御 / 增益）：高亮我方左侧区与中央释放区，防止点空
		var c_line := Color(0.56, 0.86, 1.0, pulse)
		var c_fill := Color(0.32, 0.62, 0.82, pulse * 0.10)
		_aim_overlay.draw_rect(PARTY_RECT, c_fill, true)
		_aim_overlay.draw_rect(PARTY_RECT, c_line, false, 1.5)
		_aim_overlay.draw_rect(SELF_CAST_RECT, Color(0.32, 0.62, 0.82, pulse * 0.06), true)
		_aim_overlay.draw_rect(SELF_CAST_RECT, Color(0.56, 0.86, 1.0, pulse * 0.55), false, 1.0)
		return
	# 指向性攻击牌 / 主动斩杀：绘制 HD-2D 暖金虚点流光贝塞尔弧线与准星
	var start := source.get_global_rect().get_center()
	var end := _mouse_pos
	if end == Vector2.ZERO:
		return
	var mid := (start + end) * 0.5 + Vector2(0, -minf(56.0, start.distance_to(end) * 0.28))
	var hovering_foe := _target_at(end) >= 0
	var dot_col := Color(1.0, 0.90, 0.54, 0.95) if hovering_foe else Color(0.95, 0.72, 0.44, 0.82)
	var steps := 11
	for i in range(1, steps):
		var t := float(i) / float(steps)
		var inv := 1.0 - t
		var pt := inv * inv * start + 2.0 * inv * t * mid + t * t * end
		var r := lerpf(1.6, 3.0, t)
		_aim_overlay.draw_circle(pt, r, dot_col)
	# 末端菱形准星
	var d := 5.5 if hovering_foe else 4.0
	var pts := PackedVector2Array([
		end + Vector2(0, -d), end + Vector2(d, 0), end + Vector2(0, d), end + Vector2(-d, 0),
	])
	_aim_overlay.draw_colored_polygon(pts, dot_col)


func _try_play_at(point: Vector2) -> bool:
	var card := _selected_card()
	if card == null or not bool(card.get_meta("can")):
		return false
	var needs := bool(card.get_meta("needs"))
	var target := _target_at(point)
	if needs and target < 0:
		return false
	if not needs and not (PARTY_RECT.has_point(point) or SELF_CAST_RECT.has_point(point)):
		return false
	var uid := _selected_uid
	var kind := str(card.get_meta("kind", "strike"))
	var is_exhaust_card := uid != SKILL_UID and bool(card.get_meta("exhaust", false))
	var burn_clone: Control = null
	var burn_pos := Vector2.ZERO
	if is_exhaust_card:
		burn_clone = card.duplicate() as Control
		# 清理拷贝卡上的流光层避免与灼烧溶解材质叠混
		for ch in burn_clone.get_children():
			if ch is ColorRect and (ch as ColorRect).material != null:
				ch.free()
		burn_pos = card.get_global_rect().position
	card.visible = false
	_cancel_selection()
	_player_anim = true
	_busy = true
	_sync_disabled()
	if burn_clone != null:
		_fx.play_card_burn(burn_clone, burn_pos)
	var target_slot: Dictionary = {}
	if needs:
		for slot in _foe_slots:
			if int(slot["uid"]) == target:
				target_slot = slot
				_fx.set_target(slot["panel"])
				break
	if uid == SKILL_UID:
		_fx.play_execute(target_slot["art"], _apply_execute.bind(target_slot), _complete_action.bind(_serial))
		return true
	var before_view := _server.view()
	var foe_before_hp := 0
	var foe_before_blk := 0
	if needs:
		for item in before_view["enemies"]:
			if int(item["uid"]) == target:
				foe_before_hp = int(item["hp"])
				foe_before_blk = int(item["block"])
				break
	var hero_before_blk := int(before_view["unit"]["block"])
	var hero_before_ap := int(before_view["ap"])
	_fx.play_card_sfx("card")
	_server.play_card(uid, "e%d" % target if needs else "")
	var hits := _server.take_player_hits()
	var after_view := _server.view()
	_present_health(after_view)
	# 多段攻击（如宫廷剑术 4 段）：逐段斩出交错刀光 + 4 次独立飘字
	if needs and not target_slot.is_empty() and hits.size() > 1:
		_fx.play_multi_slash(target_slot["panel"], target_slot["art"], hits, _complete_action.bind(_serial))
		return true
	if needs:
		_fx.play("strike")
	elif kind == "guard":
		_fx.play("guard")
	else:
		_fx.play_card_sfx("buff")
		_fx.play("buff")
	if needs and not target_slot.is_empty():
		var foe_after: Dictionary = {}
		for item in after_view["enemies"]:
			if int(item["uid"]) == target:
				foe_after = item
				break
		if not foe_after.is_empty():
			var hp_dmg := foe_before_hp - int(foe_after["hp"])
			var blk_dmg := foe_before_blk - int(foe_after["block"])
			var panel: Control = target_slot["panel"]
			var pop_at := panel.position + Vector2(panel.size.x * 0.5, 42)
			var slash_dir := Vector2(0.85, -0.55)
			if hp_dmg > 0:
				var dmg_col := Color(1.0, 0.84, 0.42) if hp_dmg >= 10 else Color(1.0, 0.94, 0.78)
				_fx.spawn_float_text(pop_at, "-%d" % hp_dmg, dmg_col, 18, slash_dir, hp_dmg, hp_dmg >= 10)
			elif blk_dmg > 0:
				_fx.spawn_float_text(pop_at, "格挡 %d" % blk_dmg, Color(0.62, 0.88, 1.0), 14, slash_dir)
			if not bool(foe_after["alive"]):
				_fx.play_foe_death(panel, target_slot["art"])
	elif not needs:
		var blk_after := int(after_view["unit"]["block"])
		var blk_gain := blk_after - hero_before_blk
		if blk_gain > 0:
			_block_box.visible = true
			_block_num.text = str(blk_after)
			_block_box.pivot_offset = _block_box.size * 0.5
			var btw := create_tween()
			btw.tween_property(_block_box, "scale", Vector2(1.32, 1.32), 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			btw.tween_property(_block_box, "scale", Vector2.ONE, 0.14)
			_fx.spawn_float_text(BattleFx.HERO_HIT_POS + Vector2(0, -18), "护甲 +%d" % blk_gain, Color(0.62, 0.90, 1.0), 16)
		elif int(after_view["ap"]) > hero_before_ap:
			_fx.spawn_float_text(BattleFx.HERO_HIT_POS + Vector2(0, -16), "AP +%d" % (int(after_view["ap"]) - hero_before_ap), Color(0.98, 0.88, 0.52), 15)
	_finish_action()
	return true


func _apply_execute(slot: Dictionary) -> Dictionary:
	var uid := int(slot["uid"])
	var before: Dictionary = _server.view()["enemies"][uid]
	_server.cast_execute("e%d" % uid)
	var after: Dictionary = _server.view()["enemies"][uid]
	_show_enemy_health(slot, after)
	if not bool(after["alive"]):
		_fx.play_foe_death(slot["panel"], slot["art"])
	return {
		"damage": int(before["hp"]) - int(after["hp"]),
		"blocked": int(before["block"]) - int(after["block"]),
		"killed": not bool(after["alive"]),
	}


func _try_enqueue(point: Vector2) -> bool:
	var card := _selected_card()
	if card == null or not card.visible or not bool(card.get_meta("can")):
		return false
	if int(card.get_meta("uid")) == SKILL_UID:
		return false
	var needs := bool(card.get_meta("needs"))
	var target := _target_at(point)
	if needs and target < 0:
		return false
	if not needs and not (PARTY_RECT.has_point(point) or SELF_CAST_RECT.has_point(point)):
		return false
	var uid := int(card.get_meta("uid"))
	for item in _play_queue:
		if int(item["uid"]) == uid:
			return false
	var ap_cost := int(card.get_meta("ap"))
	var ap_left := int(_server.view().get("ap", 0))
	for item in _play_queue:
		ap_left -= int(item["ap"])
	if ap_left < ap_cost:
		return false
	var thumb := card.duplicate() as Control
	thumb.scale = Vector2(0.42, 0.42)
	thumb.position = Vector2(0, _queue_root.get_child_count() * 28.0)
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.set_meta("uid", uid)
	_queue_root.add_child(thumb)
	_play_queue.append({"uid": uid, "target": target, "needs": needs, "ap": ap_cost})
	card.visible = false
	_cancel_selection()
	return true


func _drop_queue_thumb(uid: int) -> void:
	if _queue_root == null:
		return
	for child in _queue_root.get_children():
		if int(child.get_meta("uid", -1)) == uid:
			child.queue_free()
			break
	var y := 0.0
	for child in _queue_root.get_children():
		if child.is_queued_for_deletion():
			continue
		child.position.y = y
		y += 28.0


func _play_queued(item: Dictionary) -> void:
	_selected_uid = int(item["uid"])
	var point := PARTY_RECT.get_center()
	if bool(item["needs"]):
		point = Vector2(-100, -100)
		for slot in _foe_slots:
			if int(slot["uid"]) == int(item["target"]):
				var panel: Control = slot["panel"]
				if panel.visible:
					point = panel.get_global_rect().get_center()
				break
	if _try_play_at(point):
		return
	_selected_uid = -1
	if _result != "" or _play_queue.is_empty():
		_refresh(_server.view())
		return
	var nxt: Dictionary = _play_queue.pop_front()
	_drop_queue_thumb(int(nxt["uid"]))
	_refresh(_server.view())
	_play_queued(nxt)


func _finish_action() -> void:
	get_tree().create_timer(0.35).timeout.connect(_complete_action.bind(_serial))


func _complete_action(serial: int) -> void:
	if serial != _serial or not visible:
		return
	_player_anim = false
	_busy = false
	var next: Dictionary = {}
	if _result == "" and not _play_queue.is_empty():
		next = _play_queue.pop_front()
		_drop_queue_thumb(int(next["uid"]))
	_refresh(_server.view())
	if not next.is_empty():
		_play_queued(next)


func _cancel_selection() -> void:
	_selected_uid = -1
	_hover_uid = -1
	_press_uid = -1
	_dragging = false
	_ghost.visible = false
	if _hover_tip != null:
		_hover_tip.visible = false
	_highlight_target(Vector2(-100, -100))
	if _aim_overlay != null:
		_aim_overlay.queue_redraw()
	_clear_hover_detail()
	_layout_hand()


func _sync_disabled() -> void:
	_end.disabled = _busy or _settings_open or _pile_open
	_flee.disabled = _end.disabled
	_smite.disabled = _end.disabled
	for button in _active_buttons:
		(button as Button).disabled = _end.disabled or not bool(button.get_meta("can"))


func _end_turn() -> void:
	if _busy or _settings_open or _pile_open or _result != "":
		return
	_cancel_selection()
	_busy = true
	_sync_disabled()
	_detail_name.text = "敌方行动"
	_details.text = ""
	_server.end_turn()
	var events := _server.take_enemy_events()
	if events.is_empty():
		_present_health(_server.view())
		_finish_action()
		return
	_play_enemy_events(events, 0, _serial)


func _play_enemy_events(events: Array[Dictionary], idx: int, serial: int) -> void:
	if serial != _serial or not visible:
		return
	if idx >= events.size():
		_present_health(_server.view())
		get_tree().create_timer(0.24).timeout.connect(_complete_action.bind(serial))
		return
	var ev: Dictionary = events[idx]
	var uid := int(ev.get("uid", -1))
	var actor_slot: Dictionary = {}
	for slot in _foe_slots:
		if int(slot["uid"]) == uid:
			actor_slot = slot
			break
	var kind := str(ev.get("kind", ""))
	var on_impact := func() -> void:
		if serial != _serial or not visible:
			return
		if kind == "attack":
			var hp_dmg := int(ev.get("hpDamage", 0))
			var blocked := int(ev.get("blocked", 0))
			var parry_cut := int(ev.get("parryReduced", 0))
			var intent_n := int(ev.get("swordIntent", 0))
			_fx.play_hero_hit(_alley_mode, hp_dmg, blocked, parry_cut, intent_n)
			var max_hp := int(_state.get("unit", {}).get("maxHp", 35))
			_set_health(_bar, _hp_num, int(ev.get("heroHp", 0)), max_hp, "", true, int(ev.get("heroBlock", 0)))
			var blk_after := int(ev.get("heroBlock", 0))
			_block_box.visible = blk_after > 0
			_block_num.text = str(blk_after)
			if intent_n > 0:
				_fill_statuses(_hero_icons, _server.view().get("unit", {}).get("statuses", []))
		elif kind == "poison":
			_fx.play_hero_poison(int(ev.get("amount", 0)))
		elif kind == "block" or kind == "buff":
			if not actor_slot.is_empty():
				_fx.play_foe_buff(actor_slot["panel"], kind == "block", int(ev.get("amount", 0)))
			if kind == "block":
				_present_health(_server.view())
	if not actor_slot.is_empty() and (kind == "attack" or kind == "poison"):
		_fx.play_foe_lunge(actor_slot["art"], on_impact)
	else:
		on_impact.call()
	get_tree().create_timer(0.36).timeout.connect(_play_enemy_events.bind(events, idx + 1, serial))


func _smite_fight() -> void:
	if _busy or _settings_open or _pile_open or _result != "":
		return
	_cancel_selection()
	_server.smite(true)
	_refresh(_server.view())


func _flee_fight() -> void:
	if _busy or _settings_open or _pile_open:
		return
	_server.flee()
	_refresh(_server.view())


func _build_settings() -> void:
	_settings = _panel(Vector2(198, 108), Vector2(244, 142))
	_settings.z_index = 50
	_settings.visible = false
	_text(_settings, "战斗设置", Vector2(14, 10), Vector2(180, 20), 13, GOLD)
	var mute := CheckButton.new()
	mute.text = "静音"
	mute.position = Vector2(14, 40)
	mute.add_theme_font_size_override("font_size", 11)
	mute.button_pressed = AudioServer.is_bus_mute(0)
	mute.toggled.connect(func(on: bool): AudioServer.set_bus_mute(0, on))
	_settings.add_child(mute)
	_text(_settings, "选择卡牌后点击目标或拖拽释放\n鼠标右键 / Esc 取消选择", Vector2(14, 70), Vector2(215, 34), 9, MUTED)
	var close := _button("返回战斗", _toggle_settings)
	close.position = Vector2(144, 112)
	close.set_deferred("size", Vector2(85, 20))
	_settings.add_child(close)


func _toggle_settings() -> void:
	if _busy:
		return
	_settings_open = not _settings_open
	_settings.visible = _settings_open
	if _settings_open:
		_settings.modulate.a = 0.0
		create_tween().tween_property(_settings, "modulate:a", 1.0, 0.12)
	_cancel_selection()
	_sync_disabled()


func _build_hover_tip() -> void:
	# HD-2D 自动折行防超屏浮卡（替代 Godot 原生不换行超长 tooltip_text）
	_hover_tip = PanelContainer.new()
	_hover_tip.z_index = 55
	_hover_tip.visible = false
	_hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _box(Color(0.08, 0.11, 0.16, 0.94), Color(0.90, 0.82, 0.60, 0.88))
	style.set_corner_radius_all(3)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	_hover_tip.add_theme_stylebox_override("panel", style)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip.add_child(vb)
	_hover_tip_title = Label.new()
	_hover_tip_title.add_theme_font_size_override("font_size", 9)
	_hover_tip_title.add_theme_color_override("font_color", GOLD)
	_hover_tip_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hover_tip_title)
	_hover_tip_body = Label.new()
	_hover_tip_body.custom_minimum_size = Vector2(174, 0)
	_hover_tip_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hover_tip_body.add_theme_font_size_override("font_size", 8)
	_hover_tip_body.add_theme_color_override("font_color", PAPER)
	_hover_tip_body.add_theme_constant_override("line_spacing", 1)
	_hover_tip_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_hover_tip_body)
	add_child(_hover_tip)


func _show_skill_tip(anchor: Control, title: String, body: String) -> void:
	_show_detail(title, body)
	if _hover_tip == null or anchor == null:
		return
	_hover_tip_title.text = title
	_hover_tip_body.text = body
	_hover_tip.visible = true
	_hover_tip.reset_size()
	var tip_sz := _hover_tip.get_combined_minimum_size()
	var rect := anchor.get_global_rect()
	# 优先贴在技能按钮右侧，严格夹紧在 640×360 屏幕安全区内绝不超屏
	var px := rect.end.x + 8.0
	if px + tip_sz.x > 632.0:
		px = rect.position.x - tip_sz.x - 8.0
	var py := clampf(rect.position.y - 4.0, 8.0, 352.0 - tip_sz.y)
	_hover_tip.position = Vector2(clampf(px, 8.0, 632.0 - tip_sz.x), py)


func _hide_skill_tip() -> void:
	if _hover_tip != null:
		_hover_tip.visible = false
	_clear_hover_detail()


func _build_pile_panel() -> void:
	# 宽敞的 HD-2D 牌堆卡牌陈列窗：直接展示真实竖卡（插画/费用/名称/效果），告别纯文字列表
	_pile_panel = _panel(Vector2(88, 36), Vector2(464, 286), Color(0.08, 0.11, 0.16, 0.94))
	_pile_panel.z_index = 50
	_pile_panel.visible = false
	_pile_title = _text(_pile_panel, "", Vector2(14, 8), Vector2(180, 18), 12, GOLD)
	_pile_sub = _text(_pile_panel, "", Vector2(160, 10), Vector2(236, 16), 8, MUTED)
	var close := _button("关闭", _hide_pile)
	close.position = Vector2(402, 8)
	close.set_deferred("size", Vector2(48, 18))
	_pile_panel.add_child(close)
	var divider := ColorRect.new()
	divider.position = Vector2(12, 30)
	divider.size = Vector2(440, 1)
	divider.color = Color(0.86, 0.79, 0.62, 0.32)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pile_panel.add_child(divider)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(14, 38)
	scroll.size = Vector2(436, 206)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pile_panel.add_child(scroll)
	var center_wrap := VBoxContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.add_theme_constant_override("separation", 6)
	scroll.add_child(center_wrap)
	_pile_grid = GridContainer.new()
	_pile_grid.columns = 6
	_pile_grid.add_theme_constant_override("h_separation", 12)
	_pile_grid.add_theme_constant_override("v_separation", 10)
	center_wrap.add_child(_pile_grid)
	_pile_empty = Label.new()
	_pile_empty.text = "当前牌堆暂无卡牌"
	_pile_empty.add_theme_font_size_override("font_size", 10)
	_pile_empty.add_theme_color_override("font_color", MUTED)
	_pile_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pile_empty.visible = false
	center_wrap.add_child(_pile_empty)
	var footer_bg := Panel.new()
	footer_bg.position = Vector2(12, 248)
	footer_bg.size = Vector2(440, 28)
	footer_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer_bg.add_theme_stylebox_override("panel", _box(Color(0.05, 0.08, 0.12, 0.85), Color(0.84, 0.76, 0.56, 0.35)))
	_pile_panel.add_child(footer_bg)
	_pile_desc = _text(_pile_panel, "悬停卡牌查看完整说明 · 右键 / Esc 关闭", Vector2(20, 250), Vector2(424, 24), 8, MUTED)
	_pile_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _show_pile(pile: String) -> void:
	if _busy or _settings_open:
		return
	_cancel_selection()
	_hide_skill_tip()
	_pile_open = true
	_pile_panel.visible = true
	_pile_panel.modulate.a = 0.0
	create_tween().tween_property(_pile_panel, "modulate:a", 1.0, 0.12)
	var names := {"draw": "抽牌堆", "discard": "弃牌堆", "exhaust": "消耗堆"}
	var entries: Array = _state["piles"][pile]
	_pile_title.text = "%s（%d）" % [str(names[pile]), entries.size()]
	_pile_sub.text = "已按费用整理，不暴露实际抽牌顺序" if pile == "draw" else "共 %d 张卡牌" % entries.size()
	_pile_desc.text = "悬停卡牌查看完整说明 · 右键 / Esc 关闭"
	_pile_desc.add_theme_color_override("font_color", MUTED)
	for child in _pile_grid.get_children():
		child.free()
	_pile_empty.visible = entries.is_empty()
	for entry in entries:
		var slot := Control.new()
		slot.custom_minimum_size = CARD_SIZE
		slot.size = CARD_SIZE
		slot.mouse_filter = Control.MOUSE_FILTER_STOP
		var card := _make_card(entry)
		card.position = Vector2.ZERO
		slot.add_child(card)
		var card_title := str(entry.get("name", ""))
		var card_detail := "%s · %d AP · %s — %s" % [card_title, int(entry.get("ap", 0)), str(entry.get("typeLine", "")), str(entry.get("desc", ""))]
		slot.mouse_entered.connect(func() -> void:
			card.position.y = -3.0
			card.modulate = Color(1.10, 1.08, 1.02)
			_pile_desc.text = card_detail
			_pile_desc.add_theme_color_override("font_color", PAPER)
		)
		slot.mouse_exited.connect(func() -> void:
			card.position.y = 0.0
			card.modulate = Color.WHITE
		)
		_pile_grid.add_child(slot)
	_sync_disabled()


func _hide_pile() -> void:
	_pile_open = false
	_pile_panel.visible = false
	_sync_disabled()


func _close() -> void:
	_serial += 1
	_clear_health_tweens()
	_fx.stop_all()
	visible = false
	_cancel_selection()
	finished.emit(_result)
