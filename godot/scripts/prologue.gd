extends Node2D

# 序言走完就进灰松林。镜头只在旁白节点上动，不跟着鼠标晃。
const FOREST := "res://scenes/forest.tscn"
const CITY := "res://scenes/city.tscn"
const MAP_TEX := "res://assets/maps/continent_winlu.png"
const LABEL_DATA := "res://assets/maps/continent_labels.json"
const MAP_BGM := "res://assets/bgm/Beyond_the_Uncharted_Peak.mp3"
const FLAG_DIR := "res://assets/maps/flags/"
# 国名配小徽，不再让旗帜和标题抢占地形。
const FLAG_SCALE := 0.16
const NAME_READ := 1.6
# 1024 的大陆图落在旁白条上面，南边不会被挡住。
const FULL_AT := Vector2(512, 609)
const FULL_Z := 0.27
# 特写只放大到能认出这一句的地方，不再把一座城铺满画面。
const FOCUS_Z := 0.55
# 国名常驻。城名不画在城下，鼠标移上去才出现。
const PLACES: Array[Dictionary] = [
	{"id": "nova", "text": "诺瓦帝国", "at": Vector2(560, 300), "size": 22, "banner": false, "break": true},
	{"id": "valen", "text": "瓦伦公国", "at": Vector2(270, 430), "size": 22, "banner": false, "break": true},
	{"id": "skade", "text": "斯卡德公国", "at": Vector2(780, 340), "size": 22, "banner": false, "break": false},
	{"id": "silver", "text": "银辉联邦", "at": Vector2(260, 640), "size": 22, "banner": false, "break": false},
	{"id": "loran", "text": "圣洛兰王国", "at": Vector2(680, 800), "size": 22, "banner": false, "break": false},
	{"id": "wa", "text": "和之国", "at": Vector2(780, 870), "size": 22, "banner": false, "break": false},
]

const MARKER_DIR := "res://assets/maps/markers_winlu/"
const MAP_POI := preload("res://scripts/map_poi.gd")
# 城标单独贴在地图上，不画进大陆图。at 是贴图底边中心，width 是摆到地图上的宽度。
const CITIES: Array[Dictionary] = [
	{"id": "frost", "kind": "fortress_snow", "title": "霜冕城", "nation": "nova", "at": Vector2(483, 348), "width": 80.0},
	{"id": "low", "kind": "city_ruin", "title": "低堡城", "nation": "valen", "at": Vector2(190, 450), "width": 60.0},
	{"id": "hearth", "kind": "fortress_dark", "title": "炉心城", "nation": "skade", "at": Vector2(872, 360), "width": 62.0},
	{"id": "port", "kind": "port", "title": "白港", "nation": "silver", "at": Vector2(108, 655), "width": 58.0},
	{"id": "milon", "kind": "academy", "title": "弥朗", "at": Vector2(495, 575), "width": 62.0, "center": true},
	{"id": "pine", "kind": "forest", "title": "灰松林", "at": Vector2(434, 746), "width": 52.0},
	{"id": "luo", "kind": "city", "title": "洛城", "nation": "loran", "at": Vector2(511, 836), "width": 64.0},
	{"id": "sui", "kind": "japanese", "title": "穗城", "nation": "wa", "at": Vector2(864, 854), "width": 62.0},
]

const BEATS: Array[Dictionary] = [
	{"text": "一百年前，魔族主宰着这片大陆。"},
	{"text": "人类是魔族的奴隶，受尽欺辱。"},
	{"text": "后来，圣女洛兰站了出来。"},
	{
		"text": "她率人类联军，把魔族赶进了北方大裂谷。",
		"at": Vector2(482, 140),
		"zoom": FOCUS_Z,
		"act": "rift",
	},
	{"text": "五年前，魔军从大裂谷涌出。", "act": "surge"},
	{
		"text": "最先倒下的是北方大国诺瓦帝国。皇帝自负，轻视魔族，独自抗击魔军。",
		"at": Vector2(490, 330),
		"zoom": 0.64,
		"act": "nova",
	},
	{
		"text": "瓦伦公国是它的附庸，紧跟着也被魔军歼灭了。",
		"at": Vector2(210, 450),
		"zoom": 0.86,
		"act": "valen_fall",
	},
	{
		"text": "南方诸国感受到危机，与北方流亡者凑出一支联军。",
		"at": FULL_AT,
		"zoom": FULL_Z,
	},
	{"text": "起初，战事顺利。"},
	{
		"text": "联军一路高歌猛进，收复了不少失地。甚至魔军四天王之一也在战场上被斩首。",
		"at": Vector2(210, 450),
		"zoom": 0.86,
		"act": "valen_back",
	},
	{"text": "但战线拉得越长，后方的争执就越多。"},
	{
		"text": "联军在霜冕城外显出混乱，魔军抓住机会发起反攻，大败联军。",
		"at": Vector2(490, 350),
		"zoom": 0.68,
	},
	{
		"text": "联军自此一路败退，回到了开战初期的战线。",
		"at": Vector2(210, 450),
		"zoom": 0.86,
		"act": "valen_lost",
	},
	{
		"text": "魔军没有继续南下，联军也没能再组织起第二次反击。",
		"at": FULL_AT,
		"zoom": FULL_Z,
	},
	{"text": "于是双方心照不宣，就此休战。"},
	{
		"text": "斯卡德公国看到联军失败，随后向魔族臣服。",
		"act": "skade",
	},
	{"text": "五年过去了。"},
	{"text": "双方都知道，这段和平如薄冰一般脆弱，随时会粉碎。"},
]

var _cam: Camera2D
var _fade: ColorRect
var _line: Label
var _mist: Sprite2D
var _nova_tint: Sprite2D
var _valen_tint: Sprite2D
var _map_sprite: Sprite2D
var _pins: Array[Sprite2D] = []
var _hover: Sprite2D
var _hover_name: Label
var _hover_panel: Panel
var _hover_nation: Label
var _hover_detail: Label
var _hover_flag: TextureRect
var _city_labels: Dictionary = {}
var _poi_markers: Dictionary = {}
var _places: Dictionary = {}
var _nova_own: Sprite2D
var _valen_own: Sprite2D
var _skade_own: Sprite2D
var _silver_flag: Sprite2D
var _wa_flag: Sprite2D
var _loran_flag: Sprite2D
var _nova_flag: Sprite2D
var _valen_demon: Sprite2D
var _valen_human: Sprite2D
var _skade_flag: Sprite2D
var _blob: Texture2D
var _burn_shader: Shader
var _noise: Texture2D
var _motion: Tween
var _index := -1
var _can_advance := false
var _leaving := false
var _returned := false
var _drag := false
var _dragged := false
var _drag_from := Vector2.ZERO
var _cam_from := Vector2.ZERO
var _goal_id := "luo"
var _goal_pin: Sprite2D
var _goal_ring: Sprite2D
var _city_spot := Vector2.ZERO
var _entering_city := false
var _stand_at_luo := false
var _kaz: Node2D
var _narration: CanvasLayer
## 调试：左上角实时显示鼠标世界坐标
var _coord: Label
var _shot_hover := ""
var _shot_zoom := 0.0
var _map_bgm: AudioStreamPlayer


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--map-hover="):
			_shot_hover = arg.trim_prefix("--map-hover=")
		elif arg.begins_with("--map-zoom="):
			_shot_zoom = float(arg.trim_prefix("--map-zoom="))
	if OS.get_cmdline_user_args().has("--screenshot"):
		call_deferred("_open_forest")
		return
	if get_tree().has_meta("land_on_map"):
		get_tree().set_meta("land_on_map", false)
	_stand_at_luo = get_tree().has_meta("stand_at_luo") and bool(get_tree().get_meta("stand_at_luo"))
	if _stand_at_luo:
		get_tree().set_meta("stand_at_luo", false)
	_build_bgm()
	# 猎犬已经打完。人在灰松林边上，下一站是洛城。
	_blob = _paint_blob()
	_burn_shader = _make_burn_shader()
	_noise = _load_tex(FLAG_DIR + "burn_noise.png")
	_build_map()
	_build_marks()
	_build_ui()
	_build_coord()
	# 开局停在打完猎犬后的大陆图，不再重进灰松林。
	_show_settled()
	add_child(preload("res://scripts/game_menu.gd").new())
	call_deferred("_warm_forest")
	if OS.get_cmdline_user_args().has("--map-screenshot"):
		call_deferred("_capture_map")


func _input(event: InputEvent) -> void:
	if not _returned or _cam == null:
		return
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_map(1.15 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
			get_viewport().set_input_as_handled()
			return
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		if button.pressed:
			_drag = true
			_dragged = false
			_drag_from = button.position
			_cam_from = _cam.position
			get_viewport().set_input_as_handled()
			return
		_drag = false
		get_viewport().set_input_as_handled()
		if not _dragged and _hover_is_goal():
			_go_to_goal()
		return
	if _drag and event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var delta := motion.position - _drag_from
		if delta.length_squared() > 36.0:
			_dragged = true
		if _dragged:
			# 屏幕位移除以缩放才是地图上的位移。拖地图时镜头反向走。
			_cam.position = _cam_from - Vector2(delta.x / _cam.zoom.x, delta.y / _cam.zoom.y)
			_clamp_settled_cam()
		get_viewport().set_input_as_handled()


func _zoom_map(factor: float) -> void:
	var before := get_global_mouse_position()
	var map := _map_sprite.texture.get_size()
	var view := get_viewport().get_visible_rect().size
	var minimum := maxf(view.x / map.x, view.y / map.y)
	var zoom_to := clampf(_cam.zoom.x * factor, minimum, 2.8)
	_cam.zoom = Vector2(zoom_to, zoom_to)
	_cam.force_update_scroll()
	# 以鼠标位置为中心缩放，不让指向的地点突然跑掉。
	_cam.position += before - get_global_mouse_position()
	_clamp_settled_cam()


func _unhandled_input(event: InputEvent) -> void:
	if not _can_advance or _leaving:
		return
	var click := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		click = mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	var key := false
	if event is InputEventKey:
		var pressed := event as InputEventKey
		key = pressed.pressed and not pressed.echo and (pressed.keycode == KEY_SPACE or pressed.keycode == KEY_ENTER)
	if click or key:
		_advance()


func _build_bgm() -> void:
	_map_bgm = _make_bgm(MAP_BGM, -12.0)
	_map_bgm.play()


func _make_bgm(path: String, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	var stream := load(path)
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	audio.stream = stream
	audio.volume_db = volume
	add_child(audio)
	return audio


func _build_map() -> void:
	var ground := ColorRect.new()
	ground.position = Vector2(-2400, -2400)
	ground.size = Vector2(6000, 6000)
	ground.color = Color(0.06, 0.07, 0.08)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.z_index = -20
	add_child(ground)

	_map_sprite = Sprite2D.new()
	_map_sprite.centered = false
	_map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# 保留素材原色；紫气、旗帜与剧情染色仍由独立交互层负责。
	_map_sprite.modulate = Color.WHITE
	add_child(_map_sprite)

	_cam = Camera2D.new()
	_cam.position = FULL_AT
	_cam.zoom = Vector2(FULL_Z, FULL_Z)
	_cam.position_smoothing_enabled = false
	add_child(_cam)
	_cam.make_current()


func _build_marks() -> void:
	_mist = _mark(Vector2(492, 250), Vector2(4.2, 3.2), 0.16)
	_nova_tint = _mark(Vector2(490, 340), Vector2(1.6, 1.5), 0.0)
	_valen_tint = _mark(Vector2(210, 450), Vector2(1.15, 1.0), 0.0)
	var demon := _load_tex(FLAG_DIR + "demon.png")
	_nova_own = _flag(_load_tex(FLAG_DIR + "nova.png"), Vector2(400, 330))
	_valen_own = _flag(_load_tex(FLAG_DIR + "valen.png"), Vector2(130, 470))
	_skade_own = _flag(_load_tex(FLAG_DIR + "skade.png"), Vector2(760, 400))
	_silver_flag = _flag(_load_tex(FLAG_DIR + "silver.png"), Vector2(170, 700))
	_wa_flag = _flag(_load_tex(FLAG_DIR + "wa.png"), Vector2(930, 860))
	_loran_flag = _flag(_load_tex(FLAG_DIR + "loran.png"), Vector2(430, 820))
	_nova_flag = _flag(demon, Vector2(400, 330))
	_valen_demon = _flag(demon, Vector2(130, 470))
	_valen_human = _flag(_load_tex(FLAG_DIR + "coalition.png"), Vector2(130, 470))
	_skade_flag = _flag(demon, Vector2(800, 400))
	_map_sprite.texture = _load_tex(MAP_TEX)
	_build_cities()
	_build_places()
	_build_map_labels()
	_seat_emblems()


func _build_ui() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])

	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_narration = layer

	var bar := ColorRect.new()
	bar.position = Vector2(0, 292)
	bar.size = Vector2(640, 68)
	bar.color = Color(0.05, 0.06, 0.08, 1)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)

	var who := _caption(font, 12, Color(0.62, 0.68, 0.74))
	who.text = "旁白"
	who.position = Vector2(18, 298)
	layer.add_child(who)

	var hint := _caption(font, 11, Color(0.55, 0.58, 0.62))
	hint.text = "点击继续"
	hint.position = Vector2(556, 300)
	layer.add_child(hint)

	_line = _caption(font, 16, Color(0.93, 0.94, 0.95))
	_line.position = Vector2(18, 320)
	_line.size = Vector2(604, 36)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.text = ""
	layer.add_child(_line)

	var skip := _caption(font, 12, Color(0.7, 0.74, 0.78))
	skip.text = "跳过"
	skip.position = Vector2(590, 8)
	skip.mouse_filter = Control.MOUSE_FILTER_STOP
	skip.gui_input.connect(_on_skip)
	layer.add_child(skip)

	var top := CanvasLayer.new()
	top.layer = 30
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = Color(0.04, 0.05, 0.07, 1)
	_fade.size = Vector2(640, 360)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)


func _show_settled() -> void:
	# 大陆图铺满屏幕。左右刚好贴边，上下拖动着看。镜头先对准下一站。
	_mark_goal()
	_frame_settled()
	if _shot_zoom > 0.0:
		_cam.zoom = Vector2(_shot_zoom, _shot_zoom)
		_clamp_settled_cam()
	_mist.position = Vector2(482, 110)
	_mist.scale = Vector2(1.25, 0.95)
	_mist.modulate = Color(1, 1, 1, 0.78)
	_nova_tint.modulate = Color(1, 1, 1, 0.46)
	_valen_tint.modulate = Color(1, 1, 1, 0.46)
	# 自由查看时隐藏国名国徽；悬停主城才显示所属国信息。
	for place in _places.values():
		(place as CanvasItem).visible = false
	for flag in [_nova_own, _valen_own, _valen_demon, _valen_human, _skade_own, _skade_flag, _nova_flag, _silver_flag, _wa_flag, _loran_flag]:
		(flag as CanvasItem).visible = false
	if _narration != null:
		_narration.visible = false
	_returned = true
	get_tree().call_group("map_poi", "set_active", true)
	for label in _city_labels.values():
		(label as Label).visible = true
	_place_kaz()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.35)


func _frame_settled() -> void:
	var view := get_viewport().get_visible_rect().size
	var map := _map_sprite.texture.get_size()
	var zoom_to := maxf(view.x / map.x, view.y / map.y)
	_cam.zoom = Vector2(zoom_to, zoom_to)
	_cam.limit_left = 0
	_cam.limit_top = 0
	_cam.limit_right = int(map.x)
	_cam.limit_bottom = int(map.y)
	if _goal_pin != null:
		_cam.position = _goal_pin.position
	else:
		_cam.position = map * 0.5
	_clamp_settled_cam()
	_cam.reset_smoothing()
	_cam.force_update_scroll()


func _clamp_settled_cam() -> void:
	var view := get_viewport().get_visible_rect().size
	var map := _map_sprite.texture.get_size()
	var visible := Vector2(view.x / _cam.zoom.x, view.y / _cam.zoom.y)
	if map.x <= visible.x:
		_cam.position.x = map.x * 0.5
	else:
		_cam.position.x = clampf(_cam.position.x, visible.x * 0.5, map.x - visible.x * 0.5)
	if map.y <= visible.y:
		_cam.position.y = map.y * 0.5
	else:
		_cam.position.y = clampf(_cam.position.y, visible.y * 0.5, map.y - visible.y * 0.5)


func _open() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.9)
	tw.finished.connect(func() -> void:
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			_show_beat(0)
		)
	)


func _advance() -> void:
	if _leaving:
		return
	_can_advance = false
	if _index + 1 >= BEATS.size():
		_go_forest()
		return
	_show_beat(_index + 1)


func _show_beat(index: int) -> void:
	_index = index
	var beat: Dictionary = BEATS[index]
	_line.text = str(beat["text"])
	if beat.has("at"):
		_move_cam(beat["at"], float(beat["zoom"]))
	var hold := false
	if beat.has("act"):
		hold = _act(str(beat["act"]), index)
	if not hold:
		_unlock_later(index, 0.45)


func _move_cam(at: Vector2, zoom_to: float) -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	_motion.set_parallel(true)
	_motion.tween_property(_cam, "position", at, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_motion.tween_property(_cam, "zoom", Vector2(zoom_to, zoom_to), 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _act(act: String, index: int) -> bool:
	match act:
		"rift":
			_contract_mist()
		"surge":
			_surge_mist()
			_raise_nations(index)
			return true
		"nova":
			_fade_alpha(_nova_tint, 0.46)
			_replace_flag(_nova_own, _nova_flag, index, _places["nova"] as Label)
			return true
		"valen_fall":
			_fade_alpha(_valen_tint, 0.46)
			_replace_flag(_valen_own, _valen_demon, index, _places["valen"] as Label)
			return true
		"valen_back":
			_fade_alpha(_valen_tint, 0.0)
			_mend_name(_places["valen"])
			_replace_flag(_valen_demon, _valen_human, index)
			return true
		"valen_lost":
			_fade_alpha(_valen_tint, 0.46)
			_replace_flag(_valen_human, _valen_demon, index, _places["valen"] as Label)
			return true
		"skade":
			_raise_flag(_skade_flag, func() -> void:
				_unlock(index)
			)
			return true
	return false


func _unlock_later(index: int, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func() -> void:
		_unlock(index)
	)


func _unlock(index: int) -> void:
	if _index == index and not _leaving:
		_can_advance = true


func _contract_mist() -> void:
	var tw := _own(_mist, create_tween())
	tw.set_parallel(true)
	tw.tween_property(_mist, "position", Vector2(482, 110), 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_mist, "scale", Vector2(1.25, 0.95), 1.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_mist, "modulate:a", 0.78, 1.0)


func _surge_mist() -> void:
	var home := _mist.scale
	var tw := _own(_mist, create_tween())
	tw.tween_property(_mist, "scale", home * 1.12, 0.22).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(_mist, "scale", home, 0.4).set_trans(Tween.TRANS_QUAD)


func _go_forest() -> void:
	if _leaving:
		return
	_leaving = true
	_can_advance = false
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.4)
	tw.finished.connect(_open_forest)


func _open_city() -> void:
	_cover_and_change(CITY)


func _open_forest() -> void:
	_cover_and_change(FOREST)


func _cover_and_change(path: String) -> void:
	# 黑幕挂在根节点上，换场景时不会被拆掉，林子生成完再揭开。
	var layer := CanvasLayer.new()
	layer.name = "SceneCover"
	layer.layer = 100
	var rect := ColorRect.new()
	rect.color = Color(0.04, 0.05, 0.07, 1)
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	get_tree().root.add_child(layer)
	get_tree().change_scene_to_file(path)


func _capture_map() -> void:
	# 默认关闭的验收入口：只截取真实大陆场景，不影响正常启动与交互。
	for frame in 35:
		await get_tree().process_frame
	var image := get_viewport().get_texture().get_image()
	var output := "res://../tools/continent-runtime.png"
	if not _shot_hover.is_empty():
		output = "res://../tools/continent-hover.png"
	elif _shot_zoom > 0.0:
		output = "res://../tools/continent-zoom.png"
	image.save_png(ProjectSettings.globalize_path(output))
	get_tree().quit()


func _warm_forest() -> void:
	# 序章播放时把林子和战斗贴图先读进缓存，切场景就不用再解压。
	var folders := [
		"res://assets/kaz-green/walk",
		"res://assets/hellhound",
		"res://assets/trees",
		"res://assets/cards",
		"res://assets/fx",
	]
	for folder in folders:
		var dir := DirAccess.open(folder)
		if dir == null:
			continue
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			if not dir.current_is_dir() and file_name.ends_with(".png"):
				var path := "%s/%s" % [folder, file_name]
				var fresh := not ResourceLoader.has_cached(path)
				fresh = fresh and ResourceLoader.load_threaded_get_status(path) == 0
				if fresh:
					ResourceLoader.load_threaded_request(path)
			file_name = dir.get_next()
		dir.list_dir_end()


func _on_skip(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
			_go_forest()


func _mark(at: Vector2, scale: Vector2, alpha: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _blob
	sprite.centered = true
	sprite.position = at
	sprite.scale = scale
	sprite.modulate = Color(1, 1, 1, alpha)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.z_index = 2
	add_child(sprite)
	return sprite


func _flag(texture: Texture2D, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = true
	sprite.position = at
	sprite.scale = Vector2(FLAG_SCALE, FLAG_SCALE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var mat := ShaderMaterial.new()
	mat.shader = _burn_shader
	mat.set_shader_parameter("burn", 0.0)
	mat.set_shader_parameter("noise_tex", _noise)
	sprite.material = mat
	sprite.visible = false
	sprite.z_index = 6
	sprite.set_meta("home", at)
	add_child(sprite)
	return sprite


func _raise_nations(index: int) -> void:
	var left: Array[int] = [0]
	for flag in [_nova_own, _valen_own, _skade_own, _silver_flag, _wa_flag, _loran_flag]:
		if flag.visible:
			continue
		left[0] += 1
		_raise_flag(flag, func() -> void:
			left[0] -= 1
			if left[0] <= 0:
				_unlock(index)
		)
	if left[0] == 0:
		_unlock(index)


func _seat_emblems() -> void:
	# 徽标和国名同一行：多数靠在名字左边，斯卡德的臣服徽靠在右边。
	_seat_beside(_places["nova"] as Label, [_nova_own, _nova_flag], true)
	_seat_beside(_places["valen"] as Label, [_valen_own, _valen_demon, _valen_human], true)
	_seat_beside(_places["skade"] as Label, [_skade_own], true)
	_seat_beside(_places["skade"] as Label, [_skade_flag], false)
	_seat_beside(_places["silver"] as Label, [_silver_flag], true)
	_seat_beside(_places["loran"] as Label, [_loran_flag], true)
	_seat_beside(_places["wa"] as Label, [_wa_flag], true)


func _seat_beside(label: Label, flags: Array[Sprite2D], on_left: bool) -> void:
	var half := 160.0 * FLAG_SCALE * 0.5
	var mid_y := label.position.y + label.size.y * 0.5
	var x := label.position.x - 10.0 - half
	if not on_left:
		x = label.position.x + label.size.x + 10.0 + half
	var at := Vector2(x, mid_y)
	for flag in flags:
		flag.position = at
		flag.set_meta("home", at)


func _replace_flag(old_flag: Sprite2D, new_flag: Sprite2D, index: int, name_label: Label = null) -> void:
	# 先让国名停在画面上。再碎名、烧旗，烧完才升起新徽。
	get_tree().create_timer(NAME_READ).timeout.connect(func() -> void:
		if _leaving or _index != index:
			return
		if name_label != null:
			_shatter_name(name_label)
		_burn_away(old_flag, func() -> void:
			_raise_flag(new_flag, func() -> void:
				_unlock(index)
			)
		)
	)


func _build_cities() -> void:
	for city in CITIES:
		var tex := _load_tex(MARKER_DIR + str(city["kind"]) + ".png")
		if tex == null:
			continue
		var sprite := Sprite2D.new()
		sprite.name = str(city["id"])
		sprite.texture = tex
		sprite.centered = true
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var width := float(city["width"])
		var fitted := width / float(tex.get_width())
		sprite.scale = Vector2(fitted, fitted)
		var at: Vector2 = city["at"]
		var half_h := float(tex.get_height()) * fitted * 0.5
		# center 的城标中心对准 at，其余用底边对准。
		if bool(city.get("center", false)):
			sprite.position = at
		else:
			sprite.position = Vector2(at.x, at.y - half_h)
		sprite.z_index = 0
		sprite.set_meta("city_id", str(city["id"]))
		sprite.set_meta("title", str(city["title"]))
		sprite.set_meta("base_scale", sprite.scale)
		sprite.set_meta("poi_type", "野外区域" if str(city["id"]) == "pine" else "城镇")
		# 整片城标都是热区，不只旗子图标。
		sprite.set_meta("hot", Vector2(width * 0.62 + 12.0, half_h + 10.0))
		if city.has("nation"):
			sprite.set_meta("nation", str(city["nation"]))
		_map_sprite.add_child(sprite)
		_pins.append(sprite)
		_add_poi_marker(sprite, "dungeon" if str(city["id"]) == "pine" else "town", false)
		_city_name(sprite, half_h)
	_build_hover_name()


func _process(_delta: float) -> void:
	if _coord != null:
		var mp := get_global_mouse_position()
		_coord.text = "%d , %d" % [int(mp.x), int(mp.y)]
	# 只做几次矩形判断，镜头在动时名字也跟着贴图。
	_track_hover()
	if not _entering_city or _kaz == null or bool(_kaz.get("moving")):
		return
	if _kaz.position.distance_to(_city_spot) > 24.0:
		return
	_entering_city = false
	_open_city()


func _build_coord() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	# 调试：左上角菜单右侧实时显示鼠标世界坐标
	_coord = Label.new()
	_coord.position = Vector2(176.0, 8.0)
	_coord.size = Vector2(150.0, 20.0)
	_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord.add_theme_font_size_override("font_size", 12)
	_coord.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_coord.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_coord.add_theme_constant_override("outline_size", 3)
	layer.add_child(_coord)


func _build_hover_name() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_hover_panel = Panel.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.065, 0.07, 0.92)
	style.border_color = Color(0.55, 0.48, 0.32, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	_hover_panel.add_theme_stylebox_override("panel", style)
	_hover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_panel.visible = false
	layer.add_child(_hover_panel)
	_hover_name = Label.new()
	_hover_name.add_theme_font_override("font", font)
	_hover_name.add_theme_font_size_override("font_size", 16)
	_hover_name.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_hover_name.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.03, 0.95))
	_hover_name.add_theme_constant_override("outline_size", 3)
	_hover_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hover_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hover_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hover_name)
	_hover_flag = TextureRect.new()
	_hover_flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hover_flag.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hover_flag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hover_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_flag.size = Vector2(20, 20)
	layer.add_child(_hover_flag)
	_hover_nation = Label.new()
	_hover_nation.add_theme_font_override("font", font)
	_hover_nation.add_theme_font_size_override("font_size", 13)
	_hover_nation.add_theme_color_override("font_color", Color(0.82, 0.82, 0.76))
	_hover_nation.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 0.95))
	_hover_nation.add_theme_constant_override("outline_size", 2)
	_hover_nation.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hover_nation.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hover_nation)
	_hover_detail = Label.new()
	_hover_detail.add_theme_font_override("font", font)
	_hover_detail.add_theme_font_size_override("font_size", 12)
	_hover_detail.add_theme_color_override("font_color", Color(0.70, 0.75, 0.75))
	_hover_detail.add_theme_color_override("font_outline_color", Color(0.04, 0.04, 0.04, 0.95))
	_hover_detail.add_theme_constant_override("outline_size", 2)
	_hover_detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hover_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_hover_detail)


func _track_hover() -> void:
	if _hover_name == null:
		return
	if not _shot_hover.is_empty():
		_set_hover(_pin_named(_shot_hover))
		return
	if _narration != null and _narration.visible and get_viewport().get_mouse_position().y >= 292.0:
		_set_hover(null)
		return
	_set_hover(_pin_at(get_global_mouse_position()))


func _pin_at(world: Vector2) -> Sprite2D:
	var found: Sprite2D = null
	var nearest := INF
	# 其余 POI 仍用图标外扩 12 像素的小热区。
	var flag_r := 21.0 / _cam.zoom.x
	for marker in _poi_markers.values():
		if not (marker as Sprite2D).visible:
			continue
		var pin := (marker as Sprite2D).get_meta("target") as Sprite2D
		var d := world.distance_to(pin.global_position)
		var inside := false
		if pin.has_meta("hot"):
			# 城市：整片城标都是热区（椭圆近似）。
			var hot: Vector2 = pin.get_meta("hot")
			var ex := (world.x - pin.global_position.x) / hot.x
			var ey := (world.y - pin.global_position.y) / hot.y
			inside = ex * ex + ey * ey <= 1.0
		else:
			inside = d <= flag_r
		if inside and d < nearest:
			nearest = d
			found = pin
	return found


func _nation_title(id: String) -> String:
	for place in PLACES:
		if str(place["id"]) == id:
			return str(place["text"])
	return ""


func _nation_flag(id: String) -> String:
	if id in ["silver", "loran", "wa"]:
		return id + ".png"
	return "demon.png"


func _set_hover(pin: Sprite2D) -> void:
	if pin == _hover:
		if pin != null:
			_place_hover_name()
		return
	if _hover != null:
		_hover.modulate = Color(1.08, 1.06, 0.95) if _is_goal_pin(_hover) else Color.WHITE
		_hover.scale = _hover.get_meta("base_scale")
		var old_id := str(_hover.get_meta("city_id"))
		if _city_labels.has(old_id):
			(_city_labels[old_id] as Label).visible = true
		if _poi_markers.has(old_id):
			_poi_markers[old_id].hovered = false
	_hover = pin
	if pin != null:
		var id := str(pin.get_meta("city_id"))
		if _city_labels.has(id):
			(_city_labels[id] as Label).visible = false
		if _poi_markers.has(id):
			_poi_markers[id].hovered = true
	if pin == null:
		_hover_panel.visible = false
		_hover_name.visible = false
		_hover_flag.visible = false
		_hover_nation.visible = false
		_hover_detail.visible = false
		Input.set_default_cursor_shape(Input.CURSOR_ARROW)
		return
	pin.modulate = Color(1.35, 1.28, 1.12)
	pin.scale = (pin.get_meta("base_scale") as Vector2) * 1.05
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if _is_goal_pin(pin) else Input.CURSOR_ARROW)
	var text := str(pin.get_meta("title"))
	_hover_name.text = text
	_hover_name.size = Vector2(18 * text.length() + 8, 26)
	_hover_name.visible = true
	var nation := str(pin.get_meta("nation", ""))
	var has_nation := not nation.is_empty()
	_hover_flag.visible = has_nation
	_hover_nation.visible = has_nation
	if has_nation:
		_hover_flag.texture = _load_tex(FLAG_DIR + _nation_flag(nation))
		_hover_nation.text = _nation_title(nation)
		_hover_nation.size = Vector2(14 * _hover_nation.text.length() + 8, 22)
	var status := "当前主线" if _is_goal_pin(pin) else "尚未开放"
	_hover_detail.text = "%s · %s" % [str(pin.get_meta("poi_type", "地点")), status]
	_hover_detail.size = Vector2(12 * _hover_detail.text.length() + 8, 20)
	_hover_detail.visible = true
	_hover_panel.visible = true
	_place_hover_name()


func _hover_is_goal() -> bool:
	return _is_goal_pin(_hover)


func _is_goal_pin(pin: Sprite2D) -> bool:
	# 大陆目的地必须有名称；空白地形和无名称标记不能触发移动。
	return pin != null and not str(pin.get_meta("title", "")).is_empty() and str(pin.get_meta("city_id")) == _goal_id


func _go_to_goal() -> void:
	if _goal_id == "luo":
		_walk_kaz_to_luo()
		return
	_open_forest()


func _mark_goal() -> void:
	var pin := _pin_named(_goal_id)
	if pin == null:
		return
	_goal_pin = pin
	pin.modulate = Color(1.08, 1.06, 0.95)


func _city_name(pin: Sprite2D, half_h: float) -> void:
	# 默认只常驻当前主线名称，其余名称均由悬停信息卡承担。
	if not _is_goal_pin(pin):
		return
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	var label := Label.new()
	label.text = str(pin.get_meta("title"))
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.42))
	label.add_theme_color_override("font_outline_color", Color(0.16, 0.07, 0.02, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 9
	label.size = Vector2(140.0, 30.0)
	label.position = pin.position + Vector2(-70.0, -half_h - 64.0)
	label.visible = false
	_map_sprite.add_child(label)
	_city_labels[str(pin.get_meta("city_id"))] = label


func _pin_named(id: String) -> Sprite2D:
	for pin in _pins:
		if str(pin.get_meta("city_id")) == id:
			return pin
	return null


func _place_kaz() -> void:
	# 出城就站在洛城门外。否则还在灰松林边上。
	var pine := _pin_named("pine")
	var luo := _pin_named("luo")
	_kaz = preload("res://scripts/player.gd").new()
	_kaz.set_bounds(16.0, 1008.0, 16.0, 1008.0)
	_kaz.scale = Vector2(0.8, 0.8)
	_kaz.z_index = 5
	var feet := Vector2(140.0, 360.0)
	if _stand_at_luo and luo != null:
		var city_h := luo.texture.get_height() * luo.scale.y * 0.5
		feet = luo.position + Vector2(-40.0, city_h - 6.0)
	elif pine != null:
		var half_h := pine.texture.get_height() * pine.scale.y * 0.5
		# 灰松林西侧落脚，避开洛城目标名称的常驻区域。
		feet = pine.position + Vector2(-48.0, half_h * 0.4)
	_map_sprite.add_child(_kaz)
	_kaz.position = feet


func _walk_kaz_to_luo() -> void:
	if _kaz == null:
		return
	var luo := _pin_named("luo")
	if luo == null:
		return
	var half_h := luo.texture.get_height() * luo.scale.y * 0.5
	# 停在城西侧脚下，不盖住城标。走到了再进城。
	_city_spot = luo.position + Vector2(-40.0, half_h - 6.0)
	_entering_city = true
	_kaz.walk_to(_city_spot)


func _place_hover_name() -> void:
	if _hover == null:
		return
	var id := str(_hover.get_meta("city_id"))
	var anchor := _hover.global_position
	if _poi_markers.has(id):
		anchor = (_poi_markers[id] as Sprite2D).global_position - Vector2(0.0, 16.0 / _cam.zoom.x)
	elif _hover.texture != null:
		var half_h := float(_hover.texture.get_height()) * _hover.scale.y * 0.5
		anchor -= Vector2(0.0, half_h)
	var screen := get_viewport().get_canvas_transform() * anchor
	var has_nation := _hover.has_meta("nation")
	var nation_width := _hover_nation.size.x + 34.0 if has_nation else 0.0
	var panel_width := maxf(maxf(_hover_name.size.x, nation_width), _hover_detail.size.x + 4.0) + 18.0
	var panel_height := 88.0 if has_nation else 62.0
	var pos := screen - Vector2(panel_width * 0.5, panel_height + 10.0)
	if pos.y < 8.0:
		pos.y = screen.y + 10.0
	var view := get_viewport().get_visible_rect().size
	pos.x = clampf(pos.x, 8.0, maxf(8.0, view.x - panel_width - 8.0))
	pos.y = clampf(pos.y, 8.0, maxf(8.0, view.y - panel_height - 8.0))
	_hover_panel.position = pos
	_hover_panel.size = Vector2(panel_width, panel_height)
	_hover_name.position = pos + Vector2((panel_width - _hover_name.size.x) * 0.5, 4.0)
	if has_nation:
		_hover_flag.position = pos + Vector2(10.0, 34.0)
		_hover_nation.position = pos + Vector2(38.0, 33.0)
	_hover_detail.position = pos + Vector2((panel_width - _hover_detail.size.x) * 0.5, 58.0 if has_nation else 34.0)


func _build_places() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	for place in PLACES:
		var label := _place_label(font, place)
		_places[str(place["id"])] = label
		add_child(label)


func _build_map_labels() -> void:
	# 次级地点只建立 POI，不再默认堆一地文字；放大后村庄和水域图标才出现。
	if not FileAccess.file_exists(LABEL_DATA):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(LABEL_DATA))
	if not parsed is Array:
		return
	for index in range(parsed.size()):
		var entry: Dictionary = parsed[index]
		var text := str(entry.get("text", ""))
		if text.is_empty():
			continue
		var kind := _poi_kind(text)
		var pin := Sprite2D.new()
		pin.name = "poi_%d" % index
		pin.position = Vector2(float(entry["at"][0]), float(entry["at"][1]))
		pin.visible = false
		pin.set_meta("city_id", pin.name)
		pin.set_meta("title", text)
		pin.set_meta("poi_type", _poi_type_name(kind))
		pin.set_meta("base_scale", Vector2.ONE)
		_map_sprite.add_child(pin)
		_pins.append(pin)
		_add_poi_marker(pin, kind, kind in ["village", "water"])


func _add_poi_marker(pin: Sprite2D, kind: String, minor: bool) -> void:
	var id := str(pin.get_meta("city_id"))
	var marker := MAP_POI.new()
	marker.configure(_cam, pin, pin.position, kind, id == _goal_id, minor)
	marker.set_meta("target", pin)
	_map_sprite.add_child(marker)
	_poi_markers[id] = marker


func _poi_kind(text: String) -> String:
	for suffix in ["村", "镇", "集"]:
		if text.ends_with(suffix):
			return "village"
	if text.ends_with("洞"):
		return "cave"
	for part in ["河", "湖", "川", "湿地"]:
		if text.contains(part):
			return "water"
	if text.contains("残营") or text.contains("哨塔"):
		return "camp"
	return "dungeon"


func _poi_type_name(kind: String) -> String:
	match kind:
		"village":
			return "村镇"
		"cave":
			return "洞穴"
		"water":
			return "水域"
		"camp":
			return "营地"
		_:
			return "野外区域"


func _place_label(font: Font, place: Dictionary) -> Label:
	var label := Label.new()
	var size := int(place["size"])
	var text := str(place["text"])
	var banner := bool(place["banner"])
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color(0.96, 0.94, 0.90))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.015, 0.02, 0.92))
	label.add_theme_constant_override("outline_size", 1 if banner else 3)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.clip_text = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# 和地图同一层冷灰，字才不像贴上去的。
	label.modulate = Color(0.72, 0.76, 0.82)
	label.z_index = 1
	var width := size * text.length() + 12
	var height := size + 14
	label.custom_minimum_size = Vector2(width, height)
	label.size = Vector2(width, height)
	label.position = (place["at"] as Vector2) - Vector2(width, height) * 0.5
	return label


func _shatter_name(label: Label) -> void:
	if label.has_meta("gone") and bool(label.get_meta("gone")):
		return
	label.set_meta("gone", true)
	_burst_label(label)


func _burst_label(label: Label) -> void:
	# 把当前这行字画进一张小图，再按这张图碎开。以后改字，碎的也是新字。
	var pad := 14
	var grab := label.size + Vector2(pad * 2, pad * 2)
	var vp := SubViewport.new()
	vp.size = Vector2i(int(ceil(grab.x)), int(ceil(grab.y)))
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var copy := label.duplicate()
	copy.position = Vector2(pad, pad)
	copy.visible = true
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp.add_child(copy)
	add_child(vp)
	label.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(label) or not is_instance_valid(vp):
		return
	var image := vp.get_texture().get_image()
	vp.queue_free()
	if not is_instance_valid(label):
		return
	if label.has_meta("gone") and not bool(label.get_meta("gone")):
		return
	if image == null:
		label.visible = true
		label.set_meta("gone", false)
		return
	_burst_texture(ImageTexture.create_from_image(image), label.position - Vector2(pad, pad), label)


func _mend_name(label: Label) -> void:
	label.set_meta("gone", false)
	label.visible = true
	label.modulate = Color(0.72, 0.76, 0.82, 1)
	for child in get_children():
		if child is Polygon2D and child.has_meta("plate") and child.get_meta("plate") == label:
			child.queue_free()


func _burst_texture(tex: Texture2D, origin: Vector2, label: Label) -> void:
	var size := tex.get_size()
	var mid := size * 0.5
	var salt := 1
	for poly in _cut_plate(size):
		var center := _centroid(poly)
		var shard := Polygon2D.new()
		shard.polygon = _shift(poly, center)
		shard.uv = poly
		shard.texture = tex
		shard.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shard.position = origin + center
		shard.modulate = Color(1, 1, 1, 1)
		shard.z_index = 4
		shard.set_meta("plate", label)
		add_child(shard)
		var dir := center - mid
		if dir.length() < 2.0:
			dir = Vector2.from_angle(float(salt) * 0.7)
		dir = dir.normalized()
		var fly := dir * (36.0 + float(salt % 5) * 10.0) + Vector2(float((salt % 5) - 2) * 4.0, 22.0 + float(salt % 4) * 8.0)
		var rot := float((salt % 7) - 3) * 0.55
		salt += 1
		var tw := create_tween()
		tw.tween_property(shard, "position", origin + center + dir * 7.0, 0.16)
		tw.tween_property(shard, "position", origin + center + fly, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(shard, "rotation", rot, 0.9)
		tw.parallel().tween_property(shard, "modulate:a", 0.0, 0.4).set_delay(0.5)
		tw.chain().tween_callback(shard.queue_free)


func _cut_plate(size: Vector2) -> Array[PackedVector2Array]:
	var whole := PackedVector2Array([
		Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x, size.y), Vector2(0, size.y),
	])
	var out: Array[PackedVector2Array] = []
	_crack(whole, 3, 1, out)
	return out


func _crack(quad: PackedVector2Array, depth: int, salt: int, out: Array[PackedVector2Array]) -> void:
	if depth <= 0:
		out.append(quad)
		return
	var t := 0.38 + float((salt * 17) % 24) * 0.01
	var jag := float((salt * 9) % 7) - 3.0
	if depth % 2 == 1:
		var a := quad[0].lerp(quad[3], t)
		var b := quad[1].lerp(quad[2], t)
		var n := (b - a).orthogonal().normalized() * jag
		a += n
		b += n
		_crack(PackedVector2Array([quad[0], quad[1], b, a]), depth - 1, salt + 3, out)
		_crack(PackedVector2Array([a, b, quad[2], quad[3]]), depth - 1, salt + 5, out)
	else:
		var a2 := quad[0].lerp(quad[1], t)
		var b2 := quad[3].lerp(quad[2], t)
		var n2 := (b2 - a2).orthogonal().normalized() * jag
		a2 += n2
		b2 += n2
		_crack(PackedVector2Array([quad[0], a2, b2, quad[3]]), depth - 1, salt + 2, out)
		_crack(PackedVector2Array([a2, quad[1], quad[2], b2]), depth - 1, salt + 4, out)


func _centroid(poly: PackedVector2Array) -> Vector2:
	var acc := Vector2.ZERO
	for point in poly:
		acc += point
	return acc / float(poly.size())


func _shift(poly: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point in poly:
		out.append(point - by)
	return out


func _raise_flag(flag: Sprite2D, done := Callable()) -> void:
	var home: Vector2 = flag.get_meta("home")
	var mat := flag.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("burn", 0.0)
	flag.visible = true
	flag.modulate = Color(1, 1, 1, 0)
	flag.position = home + Vector2(0, 16)
	flag.scale = Vector2(FLAG_SCALE, FLAG_SCALE) * 0.82
	var tw := _own(flag, create_tween())
	tw.set_parallel(true)
	tw.tween_property(flag, "position", home, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(flag, "modulate:a", 1.0, 0.45)
	tw.tween_property(flag, "scale", Vector2(FLAG_SCALE, FLAG_SCALE), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func() -> void:
		if done.is_valid():
			done.call()
	)


func _burn_away(flag: Sprite2D, done: Callable) -> void:
	if not flag.visible:
		done.call()
		return
	var mat := flag.material as ShaderMaterial
	mat.set_shader_parameter("burn", 0.0)
	var tw := _own(flag, create_tween())
	tw.tween_method(func(value: float) -> void:
		if is_instance_valid(mat):
			mat.set_shader_parameter("burn", value)
	, 0.0, 1.0, 1.7)
	tw.finished.connect(func() -> void:
		flag.visible = false
		if is_instance_valid(mat):
			mat.set_shader_parameter("burn", 0.0)
		done.call()
	)


func _fade_alpha(node: CanvasItem, alpha: float) -> void:
	node.visible = true
	_own(node, create_tween()).tween_property(node, "modulate:a", alpha, 0.5)


func _own(node: Node, tw: Tween) -> Tween:
	if node.has_meta("tw"):
		var old: Variant = node.get_meta("tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	node.set_meta("tw", tw)
	return tw


func _caption(font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _paint_blob() -> Texture2D:
	var w := 180
	var h := 120
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var cx := (w - 1) * 0.5
	var cy := (h - 1) * 0.5
	for y in h:
		for x in w:
			var nx := (float(x) - cx) / cx
			var ny := (float(y) - cy) / cy
			var dist := nx * nx + ny * ny
			if dist >= 1.0:
				continue
			var alpha := pow(1.0 - dist, 1.5) * 0.8
			image.set_pixel(x, y, Color(0.48, 0.18, 0.72, alpha))
	return ImageTexture.create_from_image(image)


func _load_tex(path: String) -> Texture2D:
	var tex: Texture2D = ResourceLoader.load(path)
	if tex == null:
		push_error("旗帜读取失败：" + path)
	return tex


func _make_burn_shader() -> Shader:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;
uniform float burn : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise_tex : filter_linear, repeat_enable;
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.04) {
		discard;
	}
	float n = texture(noise_tex, UV * vec2(1.5, 2.2) + vec2(TIME * 0.04, TIME * 0.18)).r;
	float field = UV.y * 0.55 + (1.0 - UV.x) * 0.35 + n * 0.22;
	float front = burn * 1.45;
	float t = burn > 0.001 ? clamp(front - field, 0.0, 1.0) : 0.0;
	float gone = smoothstep(0.25, 0.85, t);
	vec3 fire = mix(vec3(1.0, 0.72, 0.28), vec3(0.35, 0.05, 0.02), smoothstep(0.0, 0.7, t));
	COLOR = vec4(mix(tex.rgb, fire, smoothstep(0.0, 0.45, t)), tex.a * (1.0 - gone));
}
"
	return shader
