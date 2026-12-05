extends Node2D

# 通用室内：静态图由 tools/build_interiors.py 从 Winlu 新版图集烘焙。
# 碰撞只描述家具脚底占地，美术与行走数据共同放在 rooms.json。
# 卡兹的家（base）：伊兰入队后首次进门播「带伊兰回家」四拍短剧。
const ORIGIN := Vector2(8.0, 12.0)
const PLAYER_SCRIPT := preload("res://scripts/player.gd")
const TITLES := {
	"house": "洛城民居",
	"weapon": "武器店",
	"guild": "佣兵工会",
	"base": "卡兹的家",
	"black": "黑市",
	"sewer": "下水道井道",
}

# 纵厅北柜台后（房间本地坐标；实际脚点 = ORIGIN + 此值）。
const GUILDMASTER_AT := Vector2(240.0, 168.0)
## 工会对峙占位（局部坐标）：西夜鸦朝东、东金狮朝西，门口观望朝北。
const GUILD_NR_A := Vector2(168.0, 320.0)
const GUILD_NR_B := Vector2(148.0, 352.0)
const GUILD_GL_A := Vector2(300.0, 328.0)
const GUILD_GL_B := Vector2(328.0, 300.0)
const GUILD_GL_C := Vector2(340.0, 360.0)
const GUILD_WATCH_KAZ := Vector2(216.0, 600.0)
const GUILD_WATCH_ELAN := Vector2(264.0, 600.0)
const GUILD_CAM := Vector2(240.0, 360.0)
## 柜台前交差站位（局部）：卡兹递凭证，伊兰身侧欠身。
const GUILD_COUNTER_KAZ := Vector2(220.0, 248.0)
const GUILD_COUNTER_ELAN := Vector2(272.0, 252.0)
## 家里：门内侧迎客点、逼近点、伊兰站位、灶台（局部坐标）。
const ALINA_GREET := Vector2(504.0, 400.0)
const ALINA_CLOSE := Vector2(504.0, 460.0)
const ALINA_BY_KAZ := Vector2(492.0, 500.0)
const ELAN_DOOR := Vector2(468.0, 460.0)
const ELAN_NIGHT := Vector2(200.0, 280.0)
const STEW_AT := Vector2(72.0, 236.0)
const ALINA_IDLE := Vector2(560.0, 300.0)
## 早晨门前：艾莉娜在北朝南，卡兹／伊兰在南朝北。
const ALINA_MORNING := Vector2(504.0, 400.0)
const KAZ_MORNING := Vector2(488.0, 460.0)
const ELAN_MORNING := Vector2(536.0, 460.0)
## 北侧大床脚边可点（rooms 床块 114,96,88,44 南沿）。
const BED_AT := Vector2(158.0, 152.0)

var kind := "house"
var player: Node2D
var _spawn := Vector2.ZERO
var _exit := Vector2.ZERO
var _room_size := Vector2(624.0, 336.0)
var _camera: Camera2D
var _follow_cam := false
var _marker: Polygon2D
var _shot := false
var _verify_exit := false
var _leaving := false
var _guildmaster_at := Vector2.ZERO
var _guildmaster: Node2D
var _guild_nr: Array[Node2D] = []
var _guild_gl: Array[Node2D] = []
var _guild_speaker_nr: Node2D
var _guild_speaker_gl: Node2D
## 调试：右上角实时显示鼠标坐标（rooms.json 局部坐标系）
var _coord: Label
var _tip: Label
var _tip_tw: Tween
var _hint_label: Label
var _quest: Label

var _scripted := false
var _talk_open := false
var _talk: CanvasLayer
var _talk_bubble: UiFeedback.TalkBubble
var _talk_next: Callable = Callable()
var _font: Font
var _alina: Node2D
var _elan: Node2D
var _walk_wait := false
var _walk_then: Callable = Callable()
var _walk_retries := 0
var _alina_at := Vector2.ZERO
var _elan_at := Vector2.ZERO
var _home_poses: Dictionary = {}
var _home_alina_move: Tween
var _home_sword: Sprite2D
var _home_kaz_frames: SpriteFrames
var _stew_at := Vector2.ZERO
var _bed_at := Vector2.ZERO
var _exit_blocked_toast := false
var _cam_locked := false
var _item_get: CanvasLayer
var _reward_busy := false


func _ready() -> void:
	y_sort_enabled = true
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--room="):
			kind = arg.trim_prefix("--room=")
	if get_tree().has_meta("interior_kind"):
		kind = str(get_tree().get_meta("interior_kind"))
		get_tree().remove_meta("interior_kind")
	if not TITLES.has(kind):
		kind = "house"
	_shot = OS.get_cmdline_user_args().has("--screenshot")
	_verify_exit = OS.get_cmdline_user_args().has("--verify-exit")
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/interiors/rooms.json"))
	var room: Dictionary = data["rooms"][kind]
	var size_arr: Array = room.get("size", data["room_size"])
	_room_size = Vector2(float(size_arr[0]), float(size_arr[1]))
	var spawn_arr: Array = room.get("spawn", data["spawn"])
	var exit_arr: Array = room.get("exit", data["exit"])
	var image := Sprite2D.new()
	var tex: Texture2D = load(room["image"])
	image.texture = tex
	image.centered = false
	image.position = ORIGIN
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.z_index = -8
	add_child(image)
	# 以实际贴图尺寸为准，避免 import 缓存与 rooms.json 不一致时人生在图外。
	if tex != null:
		_room_size = Vector2(float(tex.get_width()), float(tex.get_height()))
	var bounds_arr: Array = room.get("bounds", [22.0, 150.0, _room_size.x - 22.0, _room_size.y - 28.0])
	var backdrop := ColorRect.new()
	backdrop.color = Color8(24, 20, 22)
	backdrop.position = Vector2(-64.0, -64.0)
	backdrop.size = Vector2(_room_size.x + 160.0, _room_size.y + 160.0)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.z_index = -10
	add_child(backdrop)
	move_child(backdrop, 0)

	var spawn_x := clampf(float(spawn_arr[0]), 40.0, _room_size.x - 40.0)
	var spawn_y := clampf(float(spawn_arr[1]), 160.0, _room_size.y - 40.0)
	var exit_x := clampf(float(exit_arr[0]), 40.0, _room_size.x - 40.0)
	var exit_y := clampf(float(exit_arr[1]), 160.0, _room_size.y - 16.0)
	_spawn = ORIGIN + Vector2(spawn_x, spawn_y)
	_exit = ORIGIN + Vector2(exit_x, exit_y)
	_stew_at = ORIGIN + STEW_AT
	_bed_at = ORIGIN + BED_AT
	player = PLAYER_SCRIPT.new()
	player.set_bounds(
		ORIGIN.x + float(bounds_arr[0]),
		ORIGIN.x + minf(float(bounds_arr[2]), _room_size.x - 22.0),
		ORIGIN.y + float(bounds_arr[1]),
		ORIGIN.y + minf(float(bounds_arr[3]), _room_size.y - 16.0)
	)
	var blocks := _blocks(room["blocks"])
	_plant_room_npcs(blocks)
	player.set_blocks(blocks)
	player.position = _spawn
	player.set_grid(_build_room_grid(
		ORIGIN.x + float(bounds_arr[0]),
		ORIGIN.x + minf(float(bounds_arr[2]), _room_size.x - 22.0),
		ORIGIN.y + float(bounds_arr[1]),
		ORIGIN.y + minf(float(bounds_arr[3]), _room_size.y - 16.0),
		room["blocks"]
	))
	add_child(player)
	if kind == "base" and PartyData.is_home_night():
		_set_home_kaz_swordless(true)
		_home_place_sword()
	_camera = Camera2D.new()
	_follow_cam = _room_size.x > 640.0 or _room_size.y > 360.0
	if _follow_cam:
		_camera.position = player.position
		_camera.position_smoothing_enabled = true
		_camera.position_smoothing_speed = 8.0
		_camera.limit_left = int(ORIGIN.x)
		_camera.limit_top = int(ORIGIN.y - 12.0)
		_camera.limit_right = int(ORIGIN.x + _room_size.x)
		_camera.limit_bottom = int(ORIGIN.y + _room_size.y)
	else:
		# 小房间使用固定镜头，完整容纳墙立面、地板和南门。
		_camera.position = Vector2(320.0, 168.0)
		_camera.position_smoothing_enabled = false
	add_child(_camera)
	_camera.make_current()
	_camera.reset_smoothing()
	_camera.force_update_scroll()
	_marker = _make_marker()
	add_child(_marker)
	_labels(TITLES[kind])
	_build_tip()
	_build_coord()
	_build_talk()
	_item_get = preload("res://scripts/item_get.gd").new()
	add_child(_item_get)
	add_child(preload("res://scripts/game_menu.gd").new())
	_drop_cover()
	if _verify_exit:
		player.walk_to(_exit)
	if OS.get_cmdline_user_args().has("--verify-collisions"):
		_verify_blocks(room["blocks"])
	elif kind == "base" and _should_play_home_intro():
		call_deferred("_start_home_intro")
	elif kind == "base":
		_refresh_base_hint()
	elif kind == "guild" and _should_play_guild_standoff():
		call_deferred("_start_guild_standoff")
	elif kind == "sewer":
		# 正式探查改走 sewer.tscn；若仍进到本房间则提示北口回城再下井。
		_show_tip("井道口。回城后从井口进入下水道。")
		if _hint_label != null:
			_hint_label.text = "左键移动 · 南门返回小巷"


func _should_play_home_intro() -> bool:
	return PartyData.has_member("elan") and not PartyData.home_intro_done


func _should_play_guild_standoff() -> bool:
	return PartyData.home_morning_done and not PartyData.guild_standoff_done


func _plant_room_npcs(blocks: Array[Vector3]) -> void:
	if kind == "guild":
		_plant_guild_hall(blocks)
		return
	if kind == "base":
		_plant_base_cast(blocks)


func _plant_guild_hall(blocks: Array[Vector3]) -> void:
	_guildmaster_at = ORIGIN + GUILDMASTER_AT
	_guildmaster = _plant_npc("res://assets/guildmaster/south.png", _guildmaster_at)
	if _guildmaster != null:
		blocks.append(Vector3(_guildmaster_at.x, _guildmaster_at.y, 14.0))
		_label_npc(_guildmaster_at, "工会长")
	if not _should_play_guild_standoff():
		return
	# 西：夜鸦朝东；东：金狮朝西。同模复制，无单独头目。
	_guild_speaker_nr = _plant_npc("res://assets/nightraven/angry-east.png", ORIGIN + GUILD_NR_A)
	var nr_b := _plant_npc("res://assets/nightraven/east.png", ORIGIN + GUILD_NR_B)
	_guild_nr = []
	if _guild_speaker_nr != null:
		_guild_nr.append(_guild_speaker_nr)
		blocks.append(Vector3((ORIGIN + GUILD_NR_A).x, (ORIGIN + GUILD_NR_A).y, 14.0))
	if nr_b != null:
		_guild_nr.append(nr_b)
		blocks.append(Vector3((ORIGIN + GUILD_NR_B).x, (ORIGIN + GUILD_NR_B).y, 14.0))
	_guild_speaker_gl = _plant_npc("res://assets/goldenlion/arms-crossed-west.png", ORIGIN + GUILD_GL_A)
	var gl_b := _plant_npc("res://assets/goldenlion/west.png", ORIGIN + GUILD_GL_B)
	var gl_c := _plant_npc("res://assets/goldenlion/west.png", ORIGIN + GUILD_GL_C)
	_guild_gl = []
	for pair in [[_guild_speaker_gl, GUILD_GL_A], [gl_b, GUILD_GL_B], [gl_c, GUILD_GL_C]]:
		var node: Node2D = pair[0]
		var local: Vector2 = pair[1]
		if node == null:
			continue
		_guild_gl.append(node)
		blocks.append(Vector3((ORIGIN + local).x, (ORIGIN + local).y, 14.0))
	# 伊兰并肩门口观望（街上不显示，仅这场短剧）。
	if PartyData.has_member("elan"):
		_elan = _plant_npc("res://assets/elan-north.png", ORIGIN + GUILD_WATCH_ELAN)
		_elan_at = ORIGIN + GUILD_WATCH_ELAN
		if _elan != null:
			blocks.append(Vector3(_elan_at.x, _elan_at.y, 14.0))


func _label_npc(at: Vector2, text: String) -> void:
	var name := Label.new()
	name.text = text
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.position = at + Vector2(-36.0, 4.0)
	name.size = Vector2(72.0, 16.0)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.add_theme_font_size_override("font_size", 12)
	name.add_theme_color_override("font_color", Color8(244, 235, 211))
	name.add_theme_color_override("font_outline_color", Color8(25, 20, 19))
	name.add_theme_constant_override("outline_size", 4)
	name.z_index = 8
	add_child(name)


func _plant_base_cast(blocks: Array[Vector3]) -> void:
	var alina_local := ALINA_GREET if _should_play_home_intro() else ALINA_IDLE
	_alina = _plant_alina(ORIGIN + alina_local)
	_alina_at = ORIGIN + alina_local
	if _alina != null:
		blocks.append(Vector3(_alina_at.x, _alina_at.y, 14.0))
	# 伊兰：进门短剧 / 当晚过夜可互动；街上与早晨出门后不显示。
	if PartyData.has_member("elan") and (_should_play_home_intro() or PartyData.is_home_night()):
		var elan_local := ELAN_DOOR if _should_play_home_intro() else ELAN_NIGHT
		var elan_tex := "res://assets/elan-maid/north.png" if _should_play_home_intro() else "res://assets/elan-maid/south.png"
		_elan = _plant_npc(elan_tex, ORIGIN + elan_local)
		_elan_at = ORIGIN + elan_local
		if _elan != null:
			blocks.append(Vector3(_elan_at.x, _elan_at.y, 14.0))


func _alina_tex(dir: String) -> String:
	# 正式用旧稿家居南向；alina/ 仅作各向站桩副本。
	if dir == "south" and ResourceLoader.exists("res://assets/elina/south-draft-home.png"):
		return "res://assets/elina/south-draft-home.png"
	var path := "res://assets/alina/%s.png" % dir
	if ResourceLoader.exists(path):
		return path
	if ResourceLoader.exists("res://assets/elina/south-draft-home.png"):
		return "res://assets/elina/south-draft-home.png"
	return "res://assets/elan-south.png"


func _plant_alina(at: Vector2) -> Node2D:
	var idle_path := _alina_tex("south")
	if not ResourceLoader.exists(idle_path):
		return null
	var idle: Texture2D = load(idle_path)
	if idle == null:
		return null
	var node := Node2D.new()
	node.position = at
	node.y_sort_enabled = true
	var spr := AnimatedSprite2D.new()
	spr.sprite_frames = _alina_frames(idle)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.offset = Vector2(0.0, -float(idle.get_height()) * 0.5 + 6.0)
	spr.z_index = 5
	spr.animation = "idle"
	spr.play("idle")
	node.add_child(spr)
	add_child(node)
	return node


func _alina_frames(idle: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 1.0)
	frames.set_animation_loop("idle", true)
	frames.add_frame("idle", idle)
	_add_alina_clip(frames, "cajole", "res://assets/alina/anim-cajole", 8.0, true)
	_add_alina_clip(frames, "puff", "res://assets/alina/anim-puff", 8.0, true)
	return frames


func _add_alina_clip(frames: SpriteFrames, anim: String, folder: String, fps: float, loop: bool) -> void:
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, loop)
	var added := 0
	for i in 9:
		var path := "%s/%d.png" % [folder, i]
		if ResourceLoader.exists(path):
			frames.add_frame(anim, load(path))
			added += 1
	if added == 0 and frames.get_frame_count("idle") > 0:
		frames.add_frame(anim, frames.get_frame_texture("idle", 0))


func _play_alina(anim: String) -> void:
	if _alina == null or not is_instance_valid(_alina):
		return
	for child in _alina.get_children():
		if child is AnimatedSprite2D:
			var spr := child as AnimatedSprite2D
			if spr.sprite_frames != null and spr.sprite_frames.has_animation(anim):
				spr.play(anim)
			return


func _move_alina_to(local: Vector2, secs := 0.4) -> void:
	if _alina == null or not is_instance_valid(_alina):
		return
	var tw := create_tween()
	tw.tween_property(_alina, "position", ORIGIN + local, secs)
	_alina_at = ORIGIN + local


func _play_elan_clip(folder: String, fps := 8.0) -> float:
	if _elan == null or not is_instance_valid(_elan):
		return 0.0
	var spr: AnimatedSprite2D = null
	for child in _elan.get_children():
		if child is Sprite2D:
			child.visible = false
		if child is AnimatedSprite2D:
			spr = child
	if spr == null:
		spr = AnimatedSprite2D.new()
		spr.centered = true
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.offset = Vector2(0.0, -26.0)
		spr.z_index = 5
		_elan.add_child(spr)
	var frames := SpriteFrames.new()
	frames.add_animation("clip")
	frames.set_animation_loop("clip", false)
	frames.set_animation_speed("clip", fps)
	var added := 0
	for i in 16:
		var path := "%s/%d.png" % [folder, i]
		if not ResourceLoader.exists(path):
			break
		frames.add_frame("clip", load(path))
		added += 1
	if added <= 0:
		return 0.0
	spr.visible = true
	spr.sprite_frames = frames
	spr.play("clip")
	var dur := float(added) / maxf(fps, 0.1)
	get_tree().create_timer(dur).timeout.connect(func():
		if not is_instance_valid(_elan):
			return
		_set_npc_tex(_elan, "res://assets/elan-north.png")
		for child in _elan.get_children():
			if child is AnimatedSprite2D:
				child.visible = false
			if child is Sprite2D:
				child.visible = true
	, CONNECT_ONE_SHOT)
	return dur


func _plant_npc(path: String, at: Vector2) -> Node2D:
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	if tex == null:
		return null
	var node := Node2D.new()
	node.position = at
	node.y_sort_enabled = true
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.centered = true
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5 + 6.0)
	spr.z_index = 5
	node.add_child(spr)
	add_child(node)
	return node


func _set_npc_tex(node: Node2D, path: String) -> void:
	if node == null or not is_instance_valid(node):
		return
	if not ResourceLoader.exists(path):
		return
	var tex: Texture2D = load(path)
	for child in node.get_children():
		if child is Sprite2D:
			var spr := child as Sprite2D
			spr.texture = tex
			spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5 + 6.0)


func _lock_cam(at: Vector2) -> void:
	_cam_locked = true
	if _camera == null:
		return
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 6.0
	_camera.position = at


func _unlock_cam() -> void:
	_cam_locked = false
	if _camera == null or player == null:
		return
	_camera.position = player.position


func _start_guild_standoff() -> void:
	_scripted = true
	player.frozen = true
	player.hold_facing = true
	player.position = ORIGIN + GUILD_WATCH_KAZ
	player.snap_to_grid()
	player.face("north")
	_lock_cam(ORIGIN + GUILD_CAM)
	if _hint_label != null:
		_hint_label.text = "……"
	if _quest != null:
		_quest.text = "佣兵工会"
		_quest.visible = true
	_show_tip("刚进门，就听见大厅里在争吵。")
	get_tree().create_timer(0.55).timeout.connect(_guild_beat1, CONNECT_ONE_SHOT)


func _guild_beat1() -> void:
	# 夜鸦上前半步
	if _guild_speaker_nr != null and is_instance_valid(_guild_speaker_nr):
		var tw := create_tween()
		tw.tween_property(_guild_speaker_nr, "position", ORIGIN + GUILD_NR_A + Vector2(16.0, 0.0), 0.28)
	_set_npc_tex(_guild_speaker_nr, "res://assets/nightraven/angry-east.png")
	UiFeedback.show_emote(_guild_speaker_nr, "anger", 1.1)
	UiFeedback.act_lunge(_guild_speaker_nr, Vector2.RIGHT, 6.0)
	_say("夜鸦团成员", "这批补给物资明明是工会按委托清单拨给我们的！你们金狮团凭什么直接扣下？！", func():
		_set_npc_tex(_guild_speaker_gl, "res://assets/goldenlion/arms-crossed-west.png")
		UiFeedback.show_emote(_guild_speaker_gl, "question", 1.0)
		_say("金狮团成员", "凭什么？就凭这批货现在归我们金狮管了。怎么，不服气？", func():
			UiFeedback.show_emote(_guild_speaker_nr, "anger", 1.1)
			UiFeedback.act_shake(_guild_speaker_nr, 2.4, 0.30)
			_say("夜鸦团成员", "你们这就是在明抢！工会规矩难道成了摆设吗？！", func():
				_set_npc_tex(_guild_speaker_gl, "res://assets/goldenlion/shrug-west.png")
				UiFeedback.act_nod(_guild_speaker_gl, 2.5)
				_say("金狮团成员", "规矩？那也得看对谁讲。有本事，你们去贵族议会告状啊？", _guild_beat2)
			)
		)
	)


func _guild_beat2() -> void:
	# 拍桌：预备抬手 → 砸下（姿势+音效+镜头）→ 再出对白。
	if _guildmaster != null and is_instance_valid(_guildmaster):
		var prep := create_tween()
		prep.tween_property(_guildmaster, "position:y", _guildmaster.position.y - 3.0, 0.12)
	get_tree().create_timer(0.14).timeout.connect(_guild_slam_impact, CONNECT_ONE_SHOT)


func _guild_slam_impact() -> void:
	_set_npc_tex(_guildmaster, "res://assets/guildmaster/slam-south.png")
	if _guildmaster != null and is_instance_valid(_guildmaster):
		var punch := create_tween()
		var y0 := _guildmaster_at.y
		punch.tween_property(_guildmaster, "position:y", y0 + 4.0, 0.06)
		punch.tween_property(_guildmaster, "position:y", y0, 0.1)
	_play_sfx("res://assets/sfx/ui/desk_slam.ogg", -4.0)
	UiFeedback.show_emote(_guildmaster, "anger", 1.1)
	UiFeedback.act_camera_shake(_camera, 5.0, 0.24)
	get_tree().create_timer(0.28).timeout.connect(_guild_slam_line, CONNECT_ONE_SHOT)


func _guild_slam_line() -> void:
	_say("工会会长", "够了！这里是佣兵工会，不是你们吵架的地方！物资的事……老夫会再重新核查。", func():
		_set_npc_tex(_guildmaster, "res://assets/guildmaster/south.png")
		_set_npc_tex(_guild_speaker_gl, "res://assets/goldenlion/west.png")
		_say("金狮团成员", "核查？行啊，会长慢慢查。兄弟们，把东西搬走，别挡着别人办事！", _guild_lions_leave)
	)


func _play_sfx(path: String, volume_db := 0.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var stream: AudioStream = load(path)
	if stream == null:
		return
	var audio := AudioStreamPlayer.new()
	audio.stream = stream
	audio.volume_db = volume_db
	add_child(audio)
	audio.finished.connect(audio.queue_free)
	audio.play()


func _guild_lions_leave() -> void:
	_talk_open = false
	if _talk != null:
		_talk.visible = false
	_npc_group_exit(_guild_gl, "res://assets/goldenlion/walk-south-%d.png", _guild_ravens_leave)


func _guild_ravens_leave() -> void:
	_set_npc_tex(_guild_speaker_nr, "res://assets/nightraven/angry-east.png")
	_say("夜鸦团成员", "……走着瞧，这笔账不会就这么算了。", func():
		_talk_open = false
		if _talk != null:
			_talk.visible = false
		_npc_group_exit(_guild_nr, "res://assets/nightraven/walk-south-%d.png", _guild_party_react)
	)


func _guild_party_react() -> void:
	_lock_cam(player.position)
	UiFeedback.show_emote(_elan, "question", 1.15)
	_say("伊兰", "……他们明明是带有贵族背景的佣兵团，怎么会做出这种公然截留、毫无体面的事？", func():
		_home_pose(player, "res://assets/kaz-green/anim-cross-arms-north")
		UiFeedback.show_emote(player, "sweat", 1.15)
		_say("卡兹", "行了，这种事见怪不怪。下层区里，有背景的抢没背景的，早就不是一天两天了。", _finish_guild_standoff)
	)


func _finish_guild_standoff() -> void:
	_home_clear_pose(player)
	PartyData.mark_guild_standoff_done()
	_scripted = false
	_talk_open = false
	if _talk != null:
		_talk.visible = false
	player.hold_facing = false
	player.frozen = false
	_unlock_cam()
	if _elan != null and is_instance_valid(_elan):
		_elan.queue_free()
		_elan = null
		_elan_at = Vector2.ZERO
	_guild_nr.clear()
	_guild_gl.clear()
	_guild_speaker_nr = null
	_guild_speaker_gl = null
	if _hint_label != null:
		_hint_label.text = "左键移动 · 南门返回"
	if _quest != null:
		var obj := PartyData.city_objective()
		_quest.text = obj
		_quest.visible = not obj.is_empty()
	_show_tip("可以和工会长谈谈了。")


## 一队人沿中轴向南门走出；走路帧循环，结束后 queue_free。
func _npc_group_exit(nodes: Array[Node2D], walk_fmt: String, then: Callable) -> void:
	var alive: Array[Node2D] = []
	for node in nodes:
		if node != null and is_instance_valid(node):
			alive.append(node)
	if alive.is_empty():
		if then.is_valid():
			then.call()
		return
	var pending: Array[int] = [alive.size()]
	for i in alive.size():
		var node := alive[i]
		var delay := 0.08 * float(i)
		var dest := _exit + Vector2(float(i - 1) * 18.0, 24.0 + float(i) * 8.0)
		get_tree().create_timer(delay).timeout.connect(func() -> void:
			_npc_walk_south(node, dest, walk_fmt, func() -> void:
				if is_instance_valid(node):
					node.queue_free()
				pending[0] -= 1
				if pending[0] <= 0 and then.is_valid():
					then.call()
			)
		, CONNECT_ONE_SHOT)


func _npc_walk_south(node: Node2D, dest: Vector2, walk_fmt: String, then: Callable) -> void:
	if node == null or not is_instance_valid(node):
		if then.is_valid():
			then.call()
		return
	var frame := [0]
	var anim_alive := [true]
	var advance := func() -> void:
		pass
	advance = func() -> void:
		if not anim_alive[0] or not is_instance_valid(node):
			return
		var path := walk_fmt % (frame[0] % 6)
		_set_npc_tex(node, path)
		frame[0] += 1
		get_tree().create_timer(0.08).timeout.connect(advance, CONNECT_ONE_SHOT)
	advance.call()
	var dist := node.position.distance_to(dest)
	var dur := clampf(dist / 160.0, 0.55, 1.6)
	var tw := create_tween()
	tw.tween_property(node, "position", dest, dur)
	tw.finished.connect(func() -> void:
		anim_alive[0] = false
		if then.is_valid():
			then.call()
	)


func _start_home_intro() -> void:
	_scripted = true
	player.frozen = true
	player.face("north")
	player.hold_facing = true
	if _hint_label != null:
		_hint_label.text = "……"
	if _quest != null:
		_quest.text = "带伊兰回家"
		_quest.visible = true
	_home_pose(_alina, "res://assets/alina/anim-walk-south")
	_home_move_alina(ALINA_CLOSE, 0.6)
	if _home_alina_move != null:
		_home_alina_move.finished.connect(func():
			_home_clear_pose(_alina)
			_play_alina("cajole")
		, CONNECT_ONE_SHOT)
	_say("艾莉娜", "哥哥，欢迎回……", func():
		_home_beat1_who()
	)


func _home_beat1_who() -> void:
	_home_place_alina(ALINA_CLOSE)
	_home_pose(_alina, "res://assets/alina/anim-surprised-south")
	_home_move_alina(ALINA_CLOSE + Vector2(0, -8), 0.3)
	UiFeedback.show_emote(_alina, "alert", 1.1)
	UiFeedback.act_jump(_alina, 10.0)
	_say("艾莉娜", "……她是谁？？", func():
		_home_beat2()
	)


func _home_beat2() -> void:
	_home_place_alina(ALINA_CLOSE + Vector2(0, -8))
	_home_clear_pose(_alina)
	_home_pose(player, "res://assets/kaz-green/anim-set-sword-north")
	_home_place_sword()
	_say("卡兹", "别用那种眼神看人。这是伊兰，刚入队的新人。", func():
		_home_clear_pose(player)
		_set_home_kaz_swordless(true)
		_home_pose(_alina, "res://assets/alina/anim-cross-arms-south")
		UiFeedback.show_emote(_alina, "question", 1.15)
		UiFeedback.act_lunge(_alina, Vector2.DOWN, 5.0)
		_say("艾莉娜", "新人？看着不像啊，哥哥，你这趟出门怎么捡了个女仆回来！", func():
			_home_beat3()
		)
	)


func _home_beat3() -> void:
	_home_pose(_elan, "res://assets/elan-maid/anim-bow-north")
	_say("伊兰", "打扰了。我叫伊兰，目前无处可去，希望能借住在你们这里。剑术我还算有点自信，食宿与开销我都会想办法还上。", func():
		_home_clear_pose(_elan)
		_home_place_alina(ALINA_CLOSE)
		_home_pose(_alina, "res://assets/alina/anim-point-west")
		UiFeedback.show_emote(_alina, "anger", 1.15)
		UiFeedback.act_shake(_alina, 2.2, 0.28)
		_say("艾莉娜", "谁管你拿什么还！要是把麻烦惹到家里来，我可不会客气！", func():
			_home_move_alina(ALINA_BY_KAZ, 0.35)
			if _home_alina_move != null:
				_home_alina_move.parallel().tween_property(player, "position", player.position + Vector2(5, 2), 0.35)
			_home_clear_pose(_alina)
			player.face("west")
			_home_pose(player, "res://assets/kaz-green/anim-home-pat-head-west")
			UiFeedback.show_emote(player, "sweat", 1.15)
			_say("卡兹", "行了，哥哥自有分寸。先歇一晚，先去给她找件能遮掩的衣服换上，明天一早去工会交差。", func():
				_home_clear_pose(player)
				_home_beat4()
			)
		)
	)


func _home_beat4() -> void:
	_home_place_alina(ALINA_BY_KAZ)
	_home_pose(_alina, "res://assets/alina/anim-nuzzle-east")
	UiFeedback.show_emote(_alina, "ellipsis", 1.0)
	_say("艾莉娜", "哼……就知道偏心！", func():
		_home_place_alina(ALINA_CLOSE)
		_home_pose(_alina, "res://assets/alina/anim-turn-angry-west")
		UiFeedback.show_emote(_alina, "anger", 1.15)
		UiFeedback.act_shake(_alina, 2.0, 0.26)
		_say("艾莉娜", "听好了，伊兰，明天起账本上的每一笔开销我都记着，敢让我哥吃亏，别怪我不客气！", func():
			_home_pose(_elan, "res://assets/elan-maid/anim-bow-north")
			UiFeedback.act_nod(_elan, 2.5)
			_say("伊兰", "……好。我会注意分寸。", _finish_home_intro)
		)
	)


func _finish_home_intro() -> void:
	_home_clear_all_poses()
	PartyData.mark_home_intro_done()
	_scripted = false
	_talk_open = false
	if _talk != null:
		_talk.visible = false
	player.hold_facing = false
	player.frozen = false
	_play_alina("idle")
	if _alina != null and is_instance_valid(_alina):
		var tw := create_tween()
		tw.tween_property(_alina, "position", ORIGIN + ALINA_IDLE, 0.55)
		_alina_at = ORIGIN + ALINA_IDLE
	# 当晚伊兰留在屋里可对话，不跟街。
	if _elan != null and is_instance_valid(_elan):
		_set_npc_tex(_elan, "res://assets/elan-maid/south.png")
		var tw2 := create_tween()
		tw2.tween_property(_elan, "position", ORIGIN + ELAN_NIGHT, 0.55)
		_elan_at = ORIGIN + ELAN_NIGHT
	_refresh_base_hint()
	_show_tip("已经很晚了。和家里人聊聊，或上床休息。")


func _home_pose(actor: Node2D, folder: String) -> void:
	if actor == null or not is_instance_valid(actor):
		push_error("回家剧情动作缺少角色：%s" % folder)
		return
	var frames := SpriteFrames.new()
	frames.add_animation("pose")
	frames.set_animation_loop("pose", folder.contains("anim-walk-"))
	frames.set_animation_speed("pose", 8.0)
	for i in 8:
		var path := "%s/%d.png" % [folder, i]
		if not ResourceLoader.exists(path):
			push_error("回家剧情动作素材缺失：%s" % path)
			return
		var texture := load(path) as Texture2D
		if texture == null:
			push_error("回家剧情动作素材加载失败：%s" % path)
			return
		frames.add_frame("pose", texture)
	_home_clear_pose(actor)
	var originals: Array[CanvasItem] = []
	for child in actor.get_children():
		if child is Sprite2D or child is AnimatedSprite2D:
			var original := child as CanvasItem
			if original.visible:
				originals.append(original)
				original.visible = false
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.offset = Vector2(0, -26)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_index = 6 if actor == player and folder.contains("anim-home-pat-head-") else (0 if actor == player else 5)
	actor.add_child(sprite)
	_home_poses[actor] = {"sprite": sprite, "originals": originals}
	sprite.play("pose")


func _home_clear_pose(actor: Node2D) -> void:
	if not _home_poses.has(actor):
		return
	var pose: Dictionary = _home_poses[actor]
	var sprite: AnimatedSprite2D = pose["sprite"]
	if is_instance_valid(sprite):
		sprite.free()
	for original in pose["originals"]:
		if is_instance_valid(original):
			original.visible = true
	_home_poses.erase(actor)


func _home_clear_all_poses() -> void:
	for actor in _home_poses.keys():
		_home_clear_pose(actor)


func _home_place_alina(local: Vector2) -> void:
	if _home_alina_move != null and _home_alina_move.is_valid():
		_home_alina_move.kill()
	if _alina != null and is_instance_valid(_alina):
		_alina.position = ORIGIN + local
		_alina_at = _alina.position


func _home_move_alina(local: Vector2, secs: float) -> void:
	if _alina == null or not is_instance_valid(_alina):
		return
	if _home_alina_move != null and _home_alina_move.is_valid():
		_home_alina_move.kill()
	_home_alina_move = create_tween()
	_home_alina_move.tween_property(_alina, "position", ORIGIN + local, secs)
	_alina_at = ORIGIN + local


func _home_place_sword() -> void:
	var texture := load("res://assets/kaz-green/home-sword.png") as Texture2D
	if texture == null:
		push_error("回家剧情缺少门边的剑")
		return
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(0.7, 0.7)
	sprite.position = ORIGIN + Vector2(540, 486)
	sprite.z_index = 1
	add_child(sprite)
	_home_sword = sprite


func _set_home_kaz_swordless(enabled: bool) -> void:
	var sprite: AnimatedSprite2D = player.get("_sprite")
	if sprite == null:
		push_error("回家剧情缺少卡兹的行走精灵")
		return
	if not enabled:
		if _home_kaz_frames != null:
			sprite.sprite_frames = _home_kaz_frames
			_home_kaz_frames = null
			player.face(player.facing)
		return
	if _home_kaz_frames != null:
		return
	var frames := sprite.sprite_frames.duplicate() as SpriteFrames
	for direction in PLAYER_SCRIPT.DIRS:
		frames.clear(direction)
		for i in 8:
			var path := "res://assets/kaz-green/home-walk-%s/%d.png" % [direction, i]
			var texture := load(path) as Texture2D
			if texture == null:
				push_error("回家剧情缺少卡兹的无剑行走图：%s" % path)
				return
			frames.add_frame(direction, texture)
	_home_kaz_frames = sprite.sprite_frames
	sprite.sprite_frames = frames
	player.face(player.facing)


func _refresh_base_hint() -> void:
	if _hint_label == null:
		return
	if PartyData.is_home_night():
		_hint_label.text = "左键移动 · 点人对话 · 点床休息"
	elif PartyData.elan_housed and not PartyData.stew_used and not PartyData.home_morning_done:
		_hint_label.text = "左键移动 · 点灶台热菜 · 南门返回"
	else:
		_hint_label.text = "左键移动 · 南门返回"
	if _quest != null:
		var obj := PartyData.city_objective()
		_quest.text = obj
		_quest.visible = not obj.is_empty()


func _build_tip() -> void:
	_tip = Label.new()
	_tip.visible = false
	_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.position = Vector2(120.0, 320.0)
	_tip.size = Vector2(400.0, 28.0)
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.add_theme_font_size_override("font_size", 14)
	_tip.add_theme_color_override("font_color", Color8(244, 235, 211))
	_tip.add_theme_color_override("font_outline_color", Color8(25, 20, 19))
	_tip.add_theme_constant_override("outline_size", 4)
	_tip.z_index = 12
	add_child(_tip)


func _show_tip(text: String) -> void:
	if _tip == null:
		return
	_tip.text = text
	_tip.visible = true
	_tip.modulate = Color(1, 1, 1, 1)
	if _tip_tw != null and _tip_tw.is_valid():
		_tip_tw.kill()
	_tip_tw = create_tween()
	_tip_tw.tween_interval(2.0)
	_tip_tw.tween_property(_tip, "modulate:a", 0.0, 0.35)
	_tip_tw.tween_callback(func() -> void: _tip.visible = false)


func _drop_cover() -> void:
	var held := get_tree().root.get_node_or_null("SceneCover")
	if held != null:
		held.queue_free()


func _blocks(rects: Array) -> Array[Vector3]:
	var blocks: Array[Vector3] = []
	for values in rects:
		var rect := Rect2(ORIGIN + Vector2(values[0], values[1]), Vector2(values[2], values[3]))
		# 沿家具底边和两侧布置圆形阻挡，避免角色踩进桌子、床和柜台。
		_wall(blocks, rect.position, Vector2(rect.end.x, rect.position.y))
		_wall(blocks, rect.position, Vector2(rect.position.x, rect.end.y))
		_wall(blocks, Vector2(rect.end.x, rect.position.y), rect.end)
		_wall(blocks, Vector2(rect.position.x, rect.end.y), rect.end)
	return blocks


func _build_room_grid(min_x: float, max_x: float, min_y: float, max_y: float, furniture: Array) -> WalkGrid:
	var g := WalkGrid.new()
	g.setup(Vector2(min_x, min_y), Vector2(max_x, max_y), true)
	for values in furniture:
		var rect := Rect2(ORIGIN + Vector2(values[0], values[1]), Vector2(values[2], values[3]))
		# 家具实心占格；略内缩，贴边可走。
		g.fill_rect(rect.grow(-2.0), false)
	# 门口两格保证可出。
	g.stamp_circle(_exit, 28.0, true)
	g.stamp_circle(_spawn, 20.0, true)
	return g


func _wall(blocks: Array[Vector3], a: Vector2, b: Vector2) -> void:
	var steps := maxi(ceili(a.distance_to(b) / 16.0), 1)
	for i in steps + 1:
		var point := a.lerp(b, float(i) / float(steps))
		blocks.append(Vector3(point.x, point.y, 9.0))


func _labels(title: String) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 28
	add_child(layer)
	var wrap := Control.new()
	wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(wrap)
	var label := Label.new()
	label.text = title
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color8(244, 235, 211))
	label.add_theme_color_override("font_outline_color", Color8(25, 20, 19))
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2(18.0, 8.0)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(label)
	_quest = Label.new()
	_quest.add_theme_font_override("font", _font)
	_quest.add_theme_font_size_override("font_size", 14)
	_quest.add_theme_color_override("font_color", Color8(244, 235, 211))
	_quest.add_theme_color_override("font_outline_color", Color8(25, 20, 19))
	_quest.add_theme_constant_override("outline_size", 4)
	_quest.position = Vector2(18.0, 34.0)
	_quest.size = Vector2(320.0, 22.0)
	_quest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var obj := PartyData.city_objective() if kind == "base" else ""
	_quest.text = obj
	_quest.visible = not obj.is_empty()
	wrap.add_child(_quest)
	_hint_label = Label.new()
	_hint_label.text = "左键移动 · 南门返回"
	_hint_label.add_theme_font_override("font", _font)
	_hint_label.add_theme_font_size_override("font_size", 13)
	_hint_label.add_theme_color_override("font_color", Color8(223, 213, 191))
	_hint_label.add_theme_color_override("font_outline_color", Color8(25, 20, 19))
	_hint_label.add_theme_constant_override("outline_size", 4)
	_hint_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_hint_label.offset_left = -220.0
	_hint_label.offset_top = 12.0
	_hint_label.offset_right = -12.0
	_hint_label.offset_bottom = 32.0
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_hint_label)


func _build_coord() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	_coord = Label.new()
	# 左上角菜单与房间标题右侧，显示 rooms.json 局部坐标
	_coord.position = Vector2(176.0, 8.0)
	_coord.size = Vector2(150.0, 20.0)
	_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord.add_theme_font_override("font", _font)
	_coord.add_theme_font_size_override("font_size", 12)
	_coord.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_coord.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_coord.add_theme_constant_override("outline_size", 3)
	layer.add_child(_coord)


func _build_talk() -> void:
	_talk_bubble = UiFeedback.create_talk_bubble(self, 40, _advance_talk, _font)
	_talk = _talk_bubble.layer


func _say(who: String, line: String, then: Callable) -> void:
	_talk_next = then
	var head := _speaker_at(who) + Vector2(0, -52)
	var screen := get_viewport().get_canvas_transform() * head
	_talk_bubble.show_line(who, line, screen)
	_talk_open = true


func _speaker_at(who: String) -> Vector2:
	if who == "艾莉娜" and _alina != null and is_instance_valid(_alina):
		return _alina.global_position
	if who == "伊兰" and _elan != null and is_instance_valid(_elan):
		return _elan.global_position
	if who == "工会会长" and _guildmaster != null and is_instance_valid(_guildmaster):
		return _guildmaster.global_position
	if who == "夜鸦团成员" and _guild_speaker_nr != null and is_instance_valid(_guild_speaker_nr):
		return _guild_speaker_nr.global_position
	if who == "金狮团成员" and _guild_speaker_gl != null and is_instance_valid(_guild_speaker_gl):
		return _guild_speaker_gl.global_position
	if player != null:
		return player.global_position
	return Vector2.ZERO


func _advance_talk() -> void:
	if not _talk_open:
		return
	_talk_open = false
	_talk_bubble.hide_bubble()
	var then := _talk_next
	_talk_next = Callable()
	if then.is_valid():
		then.call()


func _is_advance(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		return mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT
	if event is InputEventKey:
		var key := event as InputEventKey
		return key.pressed and not key.echo and key.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z]
	return false


func _try_stew() -> bool:
	if kind != "base" or not PartyData.elan_housed:
		return false
	if PartyData.stew_used:
		_show_tip("炖菜已经吃过了。")
		return true
	PartyData.mark_stew_used()
	_refresh_base_hint()
	_show_tip("昨晚的炖菜热好了，感觉精神多了。")
	return true


func _try_alina_chat() -> bool:
	if kind != "base" or _alina == null:
		return false
	if not PartyData.home_intro_done:
		return false
	if PartyData.is_home_night():
		_home_night_chat([
			["艾莉娜", "三只猎犬，明天工会大概能结五十金币。"],
			["艾莉娜", "扣除这周的米面和炭火，还能剩一点。"],
			["卡兹", "嗯，辛苦你了。"],
			["艾莉娜", "（语气正经下来）哥哥，最近城外是不是越来越危险了？"],
			["艾莉娜", "下层区的米价都在涨，巡逻队也比前阵子多了一倍。"],
			["卡兹", "（抱着双臂，看着窗外）灰松林的魔物多了起来，像是被什么东西从深处赶出来的。"],
			["卡兹", "洛城这阵子气氛确实怪。"],
			["艾莉娜", "（盯着卡兹）我们只是混口饭吃。"],
			["艾莉娜", "那些大人物的棋盘，离远点。"],
			["卡兹", "（垂下眼，淡淡应了一声）我知道。"],
		], 0)
		return true
	_show_tip("艾莉娜：「账本可不是摆设。少给我哥惹事。」")
	return true


func _try_elan_chat() -> bool:
	if kind != "base" or _elan == null or not is_instance_valid(_elan):
		return false
	if not PartyData.is_home_night():
		return false
	_home_night_chat([
		["伊兰", "（立刻起身）卡兹？有什么吩咐吗？"],
		["卡兹", "坐下吧，不用跟站岗似的。"],
		["卡兹", "今晚先凑合歇一晚。明早换上我妹妹找出来的旧黑衣，把你这身惹眼的衣服收起来。"],
		["伊兰", "（点头）好。"],
		["卡兹", "还有，明天出门少露面，别随便跟陌生人搭话，守规矩。"],
		["卡兹", "在这儿，没人会因为你讲礼貌就放过你。"],
		["伊兰", "（沉默两秒，声音放轻）……我明白了。", 2.0],
		["伊兰", "今天的事，谢谢你，卡兹。"],
		["卡兹", "早点睡吧。"],
	], 0)
	return true


func _home_night_chat(lines: Array, index: int) -> void:
	if index >= lines.size():
		return
	var line: Array = lines[index]
	if line.size() > 2:
		_scripted = true
		if str(line[0]) == "伊兰":
			UiFeedback.show_emote(_elan, "ellipsis", minf(float(line[2]), 1.6))
		get_tree().create_timer(float(line[2])).timeout.connect(func():
			_scripted = false
			_home_night_say(lines, index)
		, CONNECT_ONE_SHOT)
	else:
		_home_night_say(lines, index)


func _home_night_say(lines: Array, index: int) -> void:
	var line: Array = lines[index]
	_say(line[0], line[1], func(): _home_night_chat(lines, index + 1))


func _try_bed() -> bool:
	if kind != "base" or not PartyData.is_home_night():
		return false
	_scripted = true
	player.frozen = true
	_say("卡兹", "（心想）先睡一觉吧。", _begin_sleep)
	return true


func _begin_sleep() -> void:
	# 简单黑屏过渡到早晨。
	var cover := ColorRect.new()
	cover.color = Color(0, 0, 0, 0)
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	cover.z_index = 80
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(cover)
	var tw := create_tween()
	tw.tween_property(cover, "color:a", 1.0, 0.55)
	tw.tween_callback(func():
		PartyData.mark_home_slept()
		_refresh_base_hint()
		_prepare_morning_talk()
	)
	tw.tween_interval(0.35)
	tw.tween_property(cover, "color:a", 0.0, 0.55)
	tw.tween_callback(func():
		layer.queue_free()
		_start_morning_talk()
	)


func _prepare_morning_talk() -> void:
	_scripted = true
	player.frozen = true
	_set_home_kaz_swordless(false)
	if is_instance_valid(_home_sword):
		_home_sword.queue_free()
		_home_sword = null
	# 门前站位：艾莉娜在北朝南；卡兹／伊兰在南朝北。
	if _alina != null and is_instance_valid(_alina):
		_alina.position = ORIGIN + ALINA_MORNING
		_alina_at = ORIGIN + ALINA_MORNING
	if _elan == null or not is_instance_valid(_elan):
		_elan = _plant_npc("res://assets/elan-north.png", ORIGIN + ELAN_MORNING)
	else:
		_elan.position = ORIGIN + ELAN_MORNING
		_set_npc_tex(_elan, "res://assets/elan-north.png")
	_elan_at = ORIGIN + ELAN_MORNING
	player.position = ORIGIN + KAZ_MORNING
	player.face("north")
	player.hold_facing = true
	_play_alina("idle")


func _start_morning_talk() -> void:
	_say("艾莉娜", "衣服倒是合身。", func():
		_say("艾莉娜", "不过你走路能不能别挺得像块木板？", func():
			_say("艾莉娜", "下层区没人拿你当贵客。", func():
				_say("伊兰", "多谢提醒，我会试着放松些。", _morning_farewell)
			)
		)
	)


func _morning_farewell() -> void:
	# 撒娇凑近卡兹
	_play_alina("cajole")
	_move_alina_to(Vector2(504.0, 430.0), 0.45)
	_say("艾莉娜", "哥哥，灰松林的委托报酬今天可要全部拿回来，不准被老头子扣掉零头哦。", func():
		player.play_oneshot("res://assets/kaz-green/anim-nod-north", 8.0)
		_say("卡兹", "放心，一分都不会少。你在家乖乖看门，别随便给陌生人开。", func():
			_play_alina("puff")
			# 生气叉腰，扭头看向伊兰
			_set_alina_facing_east_hint()
			UiFeedback.show_emote(_alina, "anger", 1.1)
			UiFeedback.act_jump(_alina, 8.0)
			_say("艾莉娜", "谁要乖乖看门啊！倒是你——带着这位「贵族剑士」，可别在外面惹出什么大麻烦！", func():
				_play_alina("idle")
				_play_elan_clip("res://assets/elan/anim-bow-north", 8.0)
				_say("伊兰", "我会和卡兹好好配合的，不会拖后腿。", func():
					_say("卡兹", "走了，先去工会交差。", _morning_walk_out)
				)
			)
		)
	)


func _set_alina_facing_east_hint() -> void:
	# 叉腰动画播着时不必换贴图；扭头用短位移暗示看向伊兰。
	if _alina == null or not is_instance_valid(_alina):
		return
	var tw := create_tween()
	tw.tween_property(_alina, "position:x", _alina.position.x + 10.0, 0.2)


func _morning_walk_out() -> void:
	_talk_open = false
	if _talk != null:
		_talk.visible = false
	player.hold_facing = false
	player.frozen = false
	player.face("south")
	PartyData.mark_home_morning_done()
	# 伊兰随后清掉：街上不跟随显示。
	if _elan != null and is_instance_valid(_elan):
		_elan.queue_free()
		_elan = null
		_elan_at = Vector2.ZERO
	_refresh_base_hint()
	_scripted = true
	player.frozen = false
	_walk_then = _finish_morning_leave
	_walk_wait = true
	_walk_retries = 0
	player.walk_to(_exit)


func _finish_morning_leave() -> void:
	_scripted = false
	_leaving = true
	get_tree().change_scene_to_file("res://scenes/city.tscn")


func _finish_morning_talk() -> void:
	# 兼容旧回调名；早晨收尾改走 _morning_walk_out。
	_morning_walk_out()


func _can_leave_home() -> bool:
	if kind != "base":
		return true
	if not PartyData.home_intro_done:
		return true
	return PartyData.home_morning_done


func _block_leave_home() -> void:
	if _exit_blocked_toast or _scripted or _talk_open:
		return
	_exit_blocked_toast = true
	_say("卡兹", "（心想）已经很晚了，明天再出门吧。", func():
		_exit_blocked_toast = false
		# 轻推回室内，避免贴在门上反复触发。
		if player != null:
			player.position = Vector2(player.position.x, _exit.y - 36.0)
			player.frozen = false
	)


func _make_marker() -> Polygon2D:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0)])
	poly.color = Color(0.95, 0.82, 0.35, 0.9)
	poly.z_index = 6
	poly.visible = false
	return poly


func _unhandled_input(event: InputEvent) -> void:
	if _shot or _verify_exit:
		return
	if _reward_busy or (_item_get != null and bool(_item_get.get("open"))):
		return
	if _talk_open and _is_advance(event):
		_advance_talk()
		get_viewport().set_input_as_handled()
		return
	if _scripted or _talk_open:
		return
	if not (event is InputEventMouseButton):
		return
	var mouse := event as InputEventMouseButton
	if not mouse.pressed or mouse.button_index != MOUSE_BUTTON_LEFT:
		return
	var point := get_global_mouse_position()
	if _guildmaster_at != Vector2.ZERO and point.distance_to(_guildmaster_at + Vector2(0.0, -28.0)) < 36.0:
		_try_guildmaster_talk()
		get_viewport().set_input_as_handled()
		return
	if kind == "base" and point.distance_to(_stew_at) < 42.0 and _try_stew():
		get_viewport().set_input_as_handled()
		return
	if kind == "base" and _bed_at != Vector2.ZERO and point.distance_to(_bed_at) < 48.0:
		if _try_bed():
			get_viewport().set_input_as_handled()
			return
	if kind == "base" and _alina_at != Vector2.ZERO and point.distance_to(_alina_at + Vector2(0.0, -28.0)) < 36.0:
		if _try_alina_chat():
			get_viewport().set_input_as_handled()
			return
	if kind == "base" and _elan_at != Vector2.ZERO and point.distance_to(_elan_at + Vector2(0.0, -28.0)) < 36.0:
		if _try_elan_chat():
			get_viewport().set_input_as_handled()
			return
	var local := point - ORIGIN
	if local.y > _room_size.y - 48.0 and absf(local.x - (_exit.x - ORIGIN.x)) < 58.0:
		point = _exit
	player.walk_to(point)
	_marker.position = point
	_marker.visible = true
	get_viewport().set_input_as_handled()


func _try_guildmaster_talk() -> void:
	if not PartyData.guild_standoff_done:
		_show_tip("工会长正盯着大厅里的动静。")
		return
	if PartyData.guild_briefed:
		_say("工会会长", "井口就在下层区小巷尽头。摸清情况，把碍事的清干净，报酬不会少。", Callable())
		return
	_start_guild_briefing()


func _start_guild_briefing() -> void:
	_scripted = true
	player.frozen = false
	player.hold_facing = false
	if _hint_label != null:
		_hint_label.text = "……"
	# 伊兰并肩上场（街上不跟，仅柜台戏）。
	if PartyData.has_member("elan"):
		if _elan == null or not is_instance_valid(_elan):
			_elan = _plant_npc("res://assets/elan-north.png", player.position + Vector2(40.0, 8.0))
		_set_npc_tex(_elan, "res://assets/elan-north.png")
		# 与卡兹同步走向柜台。
		var tw := create_tween()
		tw.tween_property(_elan, "position", ORIGIN + GUILD_COUNTER_ELAN, 0.9)
		_elan_at = ORIGIN + GUILD_COUNTER_ELAN
	_lock_cam(ORIGIN + Vector2(240.0, 220.0))
	_walk_then = _guild_brief_at_counter
	_walk_wait = true
	_walk_retries = 0
	player.walk_to(ORIGIN + GUILD_COUNTER_KAZ)


func _guild_brief_at_counter() -> void:
	player.face("north")
	player.hold_facing = true
	if _elan != null and is_instance_valid(_elan):
		var tw := create_tween()
		tw.tween_property(_elan, "position", ORIGIN + GUILD_COUNTER_ELAN, 0.35)
		_elan_at = ORIGIN + GUILD_COUNTER_ELAN
	_say("卡兹", "灰松林的三只猎犬已经解决了。这是素材，先把报酬结了吧。然后她是我们团的新人。", func():
		var bow_dur := _play_elan_clip("res://assets/elan/anim-bow-north", 8.0)
		get_tree().create_timer(maxf(bow_dur * 0.35, 0.2)).timeout.connect(func() -> void:
			_say("伊兰", "你好，会长。我是伊兰，现在是灰烬团的一员。", _guild_brief_pay)
		, CONNECT_ONE_SHOT)
	)


func _guild_brief_pay() -> void:
	# 会长接过凭证、递钱：略前倾。
	if _guildmaster != null and is_instance_valid(_guildmaster):
		var tw := create_tween()
		tw.tween_property(_guildmaster, "position:y", _guildmaster_at.y + 6.0, 0.2)
	_say("工会会长", "哟，没想到多年独狼的你，竟然会和其他人组队。酬金都在这里了，新人登记也算你们过了。刚才那幕……让你们看笑话了。", func():
		if _guildmaster != null and is_instance_valid(_guildmaster):
			var tw2 := create_tween()
			tw2.tween_property(_guildmaster, "position:y", _guildmaster_at.y, 0.2)
		_grant_guild_pay_rewards()
	)


func _grant_guild_pay_rewards() -> void:
	# 交差报酬：50g + 破甲打击；先入账再弹窗。
	PartyData.add_gold(50)
	PartyData.gain_card("armor_break_strike")
	_reward_busy = true
	if _item_get != null and _item_get.has_method("show_get"):
		_item_get.call(
			"show_get",
			"金币 ×50",
			"灰松林委托酬金",
			"coin",
			_show_armor_break_reward
		)
	else:
		_show_tip("获得金币 ×50、破甲打击")
		_after_guild_pay_rewards()


func _show_armor_break_reward() -> void:
	if _item_get != null and _item_get.has_method("show_get"):
		_item_get.call(
			"show_get",
			"破甲打击",
			"物理伤害 6，上 1 回合易伤",
			"res://assets/cards/strike-hand.png",
			_after_guild_pay_rewards
		)
	else:
		_after_guild_pay_rewards()


func _after_guild_pay_rewards() -> void:
	_reward_busy = false
	player.face("south")
	_say("卡兹", "金狮团连工会的物资都敢明吞，会长你就这么放他们走？", func():
		_say("工会会长", "唉……金狮团背后有贵族撑腰。工会也得顾全大局，不能轻易撕破脸。", func():
			player.face("north")
			_home_pose(player, "res://assets/kaz-green/anim-cross-arms-north")
			_say("卡兹", "行吧，大人物的麻烦我懒得管。我只问一句——你这儿还有没有报酬高一点的活？", _guild_brief_sewer)
		)
	)


func _guild_brief_sewer() -> void:
	_home_clear_pose(player)
	if _guildmaster != null and is_instance_valid(_guildmaster):
		var tw := create_tween()
		tw.tween_property(_guildmaster, "position:y", _guildmaster_at.y + 8.0, 0.18)
	_say("工会会长", "有。最近下水道很不对劲。据说有大型魔物盘踞在深处，还有人看到黑烛会的人在下面出没。", func():
		UiFeedback.show_emote(_elan, "alert", 1.15)
		UiFeedback.act_jump(_elan, 7.0)
		_say("伊兰", "黑烛会？是那个信奉魔族、替魔族卖命的人类叛徒组织吗？听说他们在大陆各地都有地下分部，一直躲在暗处活动，是各大国家都在通缉的要犯……", func():
			if PartyData.unlock_tip(
				"black_candle",
				"黑烛会",
				"信奉魔族、替魔族卖命的人类叛徒组织。大陆各地有地下分部，躲在暗处活动，是各大国家通缉的要犯。"
			):
				_show_tip("解锁笔记：黑烛会")
			get_tree().create_timer(0.45).timeout.connect(_guild_brief_accept, CONNECT_ONE_SHOT)
		)
	)


func _guild_brief_accept() -> void:
	if _guildmaster != null and is_instance_valid(_guildmaster):
		var tw := create_tween()
		tw.tween_property(_guildmaster, "position:y", _guildmaster_at.y, 0.18)
	_say("工会会长", "正是他们。又有大型魔物，又有黑烛会，单靠普通巡查根本应付不来。你们去下水道入口探查一趟，摸清里面的情况，顺便把碍事的麻烦清干净。报酬很丰厚哦。", func():
		# 转身看向伊兰
		player.face("east")
		if _elan != null and is_instance_valid(_elan):
			_set_npc_tex(_elan, "res://assets/elan-west.png" if ResourceLoader.exists("res://assets/elan-west.png") else "res://assets/elan-north.png")
		_say("卡兹", "这么多报酬，够艾莉娜高兴一阵子了。走吧，伊兰，去下水道看看。", func():
			_say("伊兰", "嗯，随时可以出发。", _finish_guild_briefing)
		)
	)


func _finish_guild_briefing() -> void:
	PartyData.mark_guild_briefed()
	_scripted = false
	_talk_open = false
	if _talk != null:
		_talk.visible = false
	player.hold_facing = false
	player.frozen = false
	_unlock_cam()
	if _elan != null and is_instance_valid(_elan):
		_elan.queue_free()
		_elan = null
		_elan_at = Vector2.ZERO
	if _hint_label != null:
		_hint_label.text = "左键移动 · 南门返回"
	if _quest != null:
		var obj := PartyData.city_objective()
		_quest.text = obj
		_quest.visible = not obj.is_empty()
	_show_tip("目标更新：去小巷尽头的井口探查")


func _process(_delta: float) -> void:
	if _coord != null:
		var local := get_global_mouse_position() - ORIGIN
		_coord.text = "%d , %d" % [int(local.x), int(local.y)]
	if _follow_cam and _camera != null and player != null and not _cam_locked:
		_camera.position = player.position
	if _shot:
		if Engine.get_process_frames() >= 50:
			var image := get_viewport().get_texture().get_image()
			image.save_png(ProjectSettings.globalize_path("res://../tools/_interior_%s.png" % kind))
			get_tree().quit()
		return
	if player == null:
		return
	if _walk_wait and not bool(player.get("moving")):
		var dest: Vector2 = player.get("target")
		if player.position.distance_to(dest) > 20.0 and _walk_retries < 2:
			_walk_retries += 1
			player.walk_to(dest)
		else:
			_walk_wait = false
			var then := _walk_then
			_walk_then = Callable()
			if then.is_valid():
				then.call()
		return
	if not bool(player.get("moving")) and _marker != null:
		_marker.visible = false
	if _scripted or _talk_open:
		return
	if not _leaving and player.position.y >= _exit.y - 4.0 and absf(player.position.x - _exit.x) < 48.0:
		if not _can_leave_home():
			_block_leave_home()
			return
		_leaving = true
		get_tree().change_scene_to_file("res://scenes/city.tscn")


func _verify_blocks(rects: Array) -> void:
	var failed := false
	if player.blocked(_spawn):
		failed = true
		push_error("Spawn is blocked: " + kind)
	for values in rects:
		var point := ORIGIN + Vector2(values[0] + values[2] * 0.5, values[1] + values[3] * 0.5)
		# 中心未必落在周界上，所以只检查四条边的实际采样点。
		var probes := [
			ORIGIN + Vector2(values[0] + values[2] * 0.5, values[1]),
			ORIGIN + Vector2(values[0] + values[2] * 0.5, values[1] + values[3]),
		]
		for probe in probes:
			if not player.blocked(probe):
				failed = true
				var nearest := 100000.0
				for block in player.blocks:
					nearest = minf(nearest, probe.distance_to(Vector2(block.x, block.y)) - block.z)
				push_error("Furniture collision missing: %s %s nearest=%f blocks=%d bounds=%s" % [kind, str(probe), nearest, player.blocks.size(), str(player.bound_min)])
	if failed:
		get_tree().quit(1)
	else:
		print("INTERIOR_COLLISIONS_OK ", kind, " rects=", rects.size())
		get_tree().quit()
