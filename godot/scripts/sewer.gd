extends Node3D

## 2.5D HD-2D 洛城下水道（三层阶梯立体箱庭）
## L1(+1.8m 干燥检修层/夜鸦栈道/东北高台) → L2(0.0m 漫水暗渠/黑烛拱廊/暗流密缝) → L3(-1.4m 沉水巨鼠王BOSS厅/腐淤巨像精英底池)
## 快捷键与洛城/灰松林统一：[1]后期 [2]光柱 [3]照明模式 [4/V]视角 滚轮缩放 [C]复位。镜头水平角锁死。

const CITY_SCENE := "res://scenes/city.tscn"
const POST_SHADER := preload("res://shaders/hd2d_post.gdshader")
const GODRAY_SHADER := preload("res://shaders/hd2d_godray.gdshader")
const SEWER_BGM := "res://assets/audio/bgm-sewer.mp3"
const SEWER_BATTLE_BGM := "res://assets/audio/bgm-sewer-battle.mp3"
const SEWER_BOSS_BGM := "res://assets/audio/bgm-sewer-boss.mp3"

const PPU := 48.0
const PIXEL_SIZE := 1.0 / PPU
const ACTOR_SCALE := 1.33
const KAZ_SPEED := 230.0 # px/s（约 4.8 m/s）
const DIRS: Array[String] = ["south", "west", "north", "east"]
const FRAME_COUNT := 6
const STEP_PX := 20.0

# 地图米制边界（WalkGrid 使用 px = 米 * 48）
const MAP_W_M := 31.0
const MAP_D_M := 40.0
const MAP_W := MAP_W_M * PPU
const MAP_H := MAP_D_M * PPU

# 三层标准海拔（米）
const Y_L1 := 1.80
const Y_L2 := 0.00
const Y_L3 := -1.40
const Y_WATER_MID := -0.36
const Y_WATER_DEEP := -1.54

# 角色与互动关键点（米制）
const SPAWN_M := Vector2(14.0, 3.6)
const EXIT_LADDER_M := Vector2(14.0, 1.8)
const WINCH_M := Vector2(6.6, 9.5)
const RAVEN_DOOR_M := Vector2(3.2, 9.5)
const BRIDGE_RECT_M := Rect2(12.6, 11.0, 2.8, 2.5)
const PLANK_SHORTCUT_RECT_M := Rect2(16.5, 3.0, 4.0, 1.8)
const PLANK_KICK_M := Vector2(20.9, 3.9)
const EAST_LADDER_BOTTOM_M := Vector2(24.4, 16.5)
const EAST_LADDER_TOP_M := Vector2(24.4, 14.8)
const CANDLE_DOOR_M := Vector2(23.4, 25.5)
const BONFIRE_M := Vector2(11.6, 25.6)
const EAST_GATE_RECT_M := Rect2(24.8, 20.8, 2.4, 6.8)
const EAST_LEVER_M := Vector2(25.9, 28.4)
const BOSS_M := Vector2(11.0, 34.8)
const ELITE_M := Vector2(25.2, 32.0)

# 平台与斜坡定义（用于 3D 建台、地面碰撞与角色脚底平滑海拔采样）
# type: "flat" 固定高度 y0；"slope_z" 沿 Z 从 y0 线性过渡到 y1；"gate" 需满足条件才通行
var _surfaces: Array[Dictionary] = [
	# ---- 上层 L1 (+1.80m) ----
	{"id": "entry", "r": Rect2(11.5, 1.5, 5.0, 4.0), "type": "flat", "y0": Y_L1, "y1": Y_L1},
	{"id": "entry_neck", "r": Rect2(12.5, 5.5, 3.0, 2.5), "type": "flat", "y0": Y_L1, "y1": Y_L1},
	{"id": "bridge_head", "r": Rect2(11.5, 8.0, 5.0, 3.0), "type": "flat", "y0": Y_L1, "y1": Y_L1},
	{"id": "raven_walk", "r": Rect2(3.0, 8.2, 8.5, 2.6), "type": "flat", "y0": Y_L1, "y1": Y_L1, "wood": true},
	{"id": "main_bridge", "r": BRIDGE_RECT_M, "type": "flat", "y0": Y_L1, "y1": Y_L1, "wood": true, "gate": "bridge"},
	{"id": "ne_vault", "r": Rect2(20.5, 2.0, 6.0, 4.5), "type": "flat", "y0": Y_L1, "y1": Y_L1},
	{"id": "ne_walk", "r": Rect2(23.0, 6.5, 2.8, 9.0), "type": "flat", "y0": Y_L1, "y1": Y_L1, "wood": true},
	{"id": "plank_shortcut", "r": PLANK_SHORTCUT_RECT_M, "type": "flat", "y0": Y_L1, "y1": Y_L1, "wood": true, "gate": "top_plank"},
	# ---- L1 -> L2 主石阶 ----
	{"id": "stairs_12", "r": Rect2(12.6, 13.5, 2.8, 3.0), "type": "slope_z", "y0": Y_L1, "y1": Y_L2, "stairs": 9},
	# ---- 中层 L2 (0.00m) ----
	{"id": "mid_hub", "r": Rect2(10.0, 16.5, 8.0, 4.5), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "west_crack_corr", "r": Rect2(6.5, 17.6, 3.5, 2.2), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "west_niche", "r": Rect2(2.5, 16.5, 4.0, 4.2), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "east_pipe_corr", "r": Rect2(18.0, 17.6, 4.5, 2.2), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "east_pipe_room", "r": Rect2(22.5, 16.2, 5.0, 4.6), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "mid_south_neck", "r": Rect2(12.6, 21.0, 2.8, 2.8), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "antechamber", "r": Rect2(10.5, 23.8, 7.0, 4.2), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	{"id": "candle_corr", "r": Rect2(17.5, 24.2, 6.2, 2.6), "type": "flat", "y0": Y_L2, "y1": Y_L2},
	# ---- L2 -> L3 主石阶 & 精英入口斜阶 & 东侧单向捷径斜阶 ----
	{"id": "stairs_boss", "r": Rect2(10.8, 28.0, 2.8, 2.4), "type": "slope_z", "y0": Y_L2, "y1": Y_L3, "stairs": 7},
	{"id": "stairs_elite", "r": Rect2(15.6, 28.0, 2.4, 2.4), "type": "slope_z", "y0": Y_L2, "y1": Y_L3, "stairs": 7},
	{"id": "elite_neck", "r": Rect2(18.0, 28.8, 3.5, 2.4), "type": "flat", "y0": Y_L3, "y1": Y_L3},
	{"id": "east_shortcut_stairs", "r": EAST_GATE_RECT_M, "type": "slope_z", "y0": Y_L2, "y1": Y_L3, "stairs": 10, "gate": "east_gate"},
	# ---- 底层 L3 (-1.40m) ----
	{"id": "boss_hall", "r": Rect2(5.0, 30.4, 12.0, 8.2), "type": "flat", "y0": Y_L3, "y1": Y_L3},
	{"id": "elite_pool", "r": Rect2(21.5, 27.6, 7.0, 7.4), "type": "flat", "y0": Y_L3, "y1": Y_L3},
]
# 和 _build_architecture 里的内墙同一批脚印。外墙在地图外，不进格子。
const SOLID_WALLS: Array[Rect2] = [
	Rect2(10.5, 0.2, 6.8, 1.3),
	Rect2(19.8, 0.7, 7.6, 1.3),
	Rect2(1.8, 6.8, 9.8, 1.4),
	Rect2(1.6, 15.2, 10.6, 1.3),
	Rect2(15.6, 15.2, 7.0, 1.3),
	Rect2(22.5, 14.9, 5.8, 1.3),
	Rect2(17.5, 23.0, 6.8, 1.2),
	Rect2(3.8, 29.2, 7.0, 1.2),
	Rect2(13.6, 29.2, 2.2, 1.2),
	Rect2(3.8, 29.2, 1.2, 10.2),
	Rect2(17.0, 30.4, 1.2, 9.0),
	Rect2(28.5, 26.8, 1.2, 9.0),
	Rect2(21.2, 26.6, 3.6, 1.0),
]

# 运行状态与节点引用
var player: Node3D
var _kaz_px := Vector2.ZERO
var _kaz_target := Vector2.ZERO
var _kaz_moving := false
var _kaz_frozen := false
var _kaz_facing := "south"
var _kaz_path: Array[Vector2i] = []
var _kaz_path_i := 0
var _kaz_carry := 0.0
var _kaz_frame := 0
var _kaz_walk: AnimatedSprite3D
var _grid: WalkGrid
var _input_enabled := true

var _camera: Camera3D
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _post_on := true
var _godrays_on := true
var _bright_mode := false
var _far_cam := false
var _cam_yaw_deg := 0.0
var _cam_zoom := 1.0
var _elapsed := 0.0
var _shot := false

var _godrays: Array[MeshInstance3D] = []
var _torch_lights: Array[OmniLight3D] = []
var _torch_base_energies: Array[float] = []
var _dust_particles: CPUParticles3D
var _occluders: Array[Dictionary] = []
var _map_labels: Array[Label3D] = []
var _marker: MeshInstance3D

# 动态机关视觉节点
var _bridge_pivot: Node3D
var _plank_pivot: Node3D
var _east_gate_bars: Node3D
var _winch_wheel: Node3D
var _east_lever_arm: Node3D

# 互动、怪物、宝箱与战斗
var _interactables: Array[Dictionary] = []
var _pending_interact: Dictionary = {}
var _mobs: Array[Dictionary] = []
var _active_mob_id := ""
var _chests: Dictionary = {}
var _speaker_pos_map: Dictionary = {}

var _battle: CanvasLayer
var _in_battle := false
var _battle_hidden: Array = []
var _talk_open := false
var _talk_bubble: UiFeedback.TalkBubble
var _talk: CanvasLayer
var _talk_next: Callable = Callable()
var _scripted := false
var _leaving := false

var _font: Font
var _toast: Label
var _toast_tw: Tween
var _quest: Label
var _hint: Label
var _coord: Label
var _sewer_bgm: AudioStreamPlayer
var _battle_bgm: AudioStreamPlayer
var _boss_bgm: AudioStreamPlayer

# 缓存共享材质（性能优先，绝不重复分配）
var _stone_floor_mat: StandardMaterial3D
var _stone_wall_mat: StandardMaterial3D
var _stone_trim_mat: StandardMaterial3D
var _wood_deck_mat: StandardMaterial3D
var _wood_dark_mat: StandardMaterial3D
var _barrel_mat: StandardMaterial3D
var _chest_wood_mat: StandardMaterial3D
var _chest_gold_mat: StandardMaterial3D
var _iron_mat: StandardMaterial3D
var _gold_mat: StandardMaterial3D
var _ember_mat: StandardMaterial3D
var _soft_glow_tex: Texture2D
var _flame_frames: SpriteFrames
var _flame_counter := 0
var _roamer_frames: SpriteFrames
var _encounter_cooldown := 0.0
var _water_mats: Array[StandardMaterial3D] = []


func _ready() -> void:
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_shot = "--screenshot" in OS.get_cmdline_user_args()

	_init_shared_materials()
	_build_environment()
	_build_water_basins()
	_build_architecture()
	_build_mechanisms()
	_build_props_and_landmarks()
	_build_mobs_and_chests()
	_build_godrays()
	_build_dust_particles()
	_build_bgm()
	_build_marker()
	_build_player()
	_rebuild_grid()
	_kaz_snap()
	_kaz_sync()
	_build_camera()
	_build_post_fx()
	_apply_lighting_mode(false)
	_build_hud()
	_build_talk()

	_battle = preload("res://scripts/battle.gd").new()
	add_child(_battle)
	var menu := preload("res://scripts/game_menu.gd").new()
	add_child(menu)
	menu.call("bind_battle", _battle)
	_refresh_quest()

	if _shot:
		var shot_at := SPAWN_M
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shotat="):
				var parts := arg.trim_prefix("--shotat=").split(",")
				if parts.size() == 2:
					shot_at = Vector2(parts[0].to_float(), parts[1].to_float())
			elif arg == "--shotfar":
				_far_cam = true
			elif arg == "--shotbright":
				_apply_lighting_mode(true)
		_kaz_px = shot_at * PPU
		_kaz_sync()
		_apply_camera(1.0)
	else:
		_line("洛城旧下水道 · 沿主路向下探查，留意高台与侧廊。")
	call_deferred("_drop_cover")


func _drop_cover() -> void:
	var held := get_tree().root.get_node_or_null("SceneCover")
	if held != null:
		held.queue_free()


# ==============================================================================
# 1. 共享材质与环境光影（阴湿砖石冷暗调 × 暖琥珀火盆 × 幽紫黑烛微光）
# ==============================================================================

func _init_shared_materials() -> void:
	var stone_tex := _load_pixel_tex("res://assets/sewer/sewer-floor-wet.png")
	var wall_tex := _load_pixel_tex("res://assets/sewer/sewer-wall-moss.png")
	var wood_tex := _load_pixel_tex("res://assets/hd2d_home/floor_wood.png")
	var barrel_tex := _load_pixel_tex("res://assets/hd2d_home/barrel_side_px.png")
	var chest_tex := _load_pixel_tex("res://assets/hd2d_home/chest_front.png")
	_stone_floor_mat = _triplanar_mat(stone_tex, 0.42, Color(0.76, 0.82, 0.82), 0.62)
	_stone_floor_mat.metallic_specular = 0.55
	_stone_wall_mat = _triplanar_mat(wall_tex, 0.52, Color(0.74, 0.78, 0.78), 0.86)
	_stone_trim_mat = _triplanar_mat(wall_tex, 0.58, Color(0.88, 0.90, 0.88), 0.82)
	_wood_deck_mat = _triplanar_mat(wood_tex, 0.95, Color(0.64, 0.52, 0.42), 0.88)
	_wood_dark_mat = _color_mat(Color(0.24, 0.17, 0.12), 0.92)
	_barrel_mat = _triplanar_mat(barrel_tex, 1.1, Color(0.76, 0.66, 0.56), 0.86)
	_chest_wood_mat = _flat_tex_mat(chest_tex, Color(0.90, 0.84, 0.78), 0.76)
	_chest_gold_mat = _flat_tex_mat(chest_tex, Color(1.18, 0.94, 0.42), 0.44)
	_iron_mat = _color_mat(Color(0.20, 0.21, 0.24), 0.52)
	_gold_mat = _color_mat(Color(0.88, 0.70, 0.26), 0.38)
	_ember_mat = _color_mat(Color(0.95, 0.36, 0.10), 0.60)
	_ember_mat.emission_enabled = true
	_ember_mat.emission = Color(1.0, 0.44, 0.12)
	_ember_mat.emission_energy_multiplier = 1.65
	# 缓存 4 帧无缝循环复古像素火焰动画（全场火盆与黑烛共享）
	_flame_frames = SpriteFrames.new()
	_flame_frames.add_animation("burn")
	_flame_frames.set_animation_speed("burn", 8.5)
	_flame_frames.set_animation_loop("burn", true)
	for i in 4:
		var ft := _load_pixel_tex("res://assets/sewer/brazier-flame-%d.png" % i)
		if ft != null:
			_flame_frames.add_frame("burn", ft)
	# 缓存通用探索明雷（魔息暗影）4向×6帧巡逻动画，全局共享零重复加载
	_roamer_frames = SpriteFrames.new()
	for d in DIRS:
		_roamer_frames.add_animation(d)
		_roamer_frames.set_animation_speed(d, 7.5)
		_roamer_frames.set_animation_loop(d, true)
		for i in FRAME_COUNT:
			var rt := _load_pixel_tex("res://assets/enemies/shadow_roamer/walk/walk-%s-%d.png" % [d, i])
			if rt != null:
				_roamer_frames.add_frame(d, rt)


func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.035, 0.048, 0.062)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.14, 0.22, 0.28)
	e.ambient_light_energy = 0.48
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.02
	e.fog_enabled = true
	e.fog_light_color = Color(0.08, 0.13, 0.16)
	e.fog_density = 0.022
	_env.environment = e
	add_child(_env)

	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(0.58, 0.78, 0.92)
	_sun.light_energy = 0.55
	_sun.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.6
	add_child(_sun)


func _apply_lighting_mode(bright: bool) -> void:
	_bright_mode = bright
	var e := _env.environment
	if bright:
		e.ambient_light_color = Color(0.24, 0.34, 0.40)
		e.ambient_light_energy = 0.72
		e.fog_density = 0.014
		_sun.light_energy = 0.84
	else:
		e.ambient_light_color = Color(0.15, 0.23, 0.30)
		e.ambient_light_energy = 0.50
		e.fog_density = 0.020
		_sun.light_energy = 0.56
	for i in _torch_lights.size():
		if is_instance_valid(_torch_lights[i]):
			_torch_lights[i].light_energy = _torch_base_energies[i] * (0.92 if bright else 1.10)


# ==============================================================================
# 2. 地下污水渠与三层立体建筑（高台、斜坡石阶、砖壁、拱柱、遮挡淡隐）
# ==============================================================================

func _build_water_basins() -> void:
	# 深沉水底（涵盖全图，绝不漏虚空）
	var bed_mat := _color_mat(Color(0.05, 0.08, 0.09), 0.96)
	_plane(Vector2(MAP_W_M + 24.0, MAP_D_M + 24.0), Vector3(MAP_W_M * 0.5, -2.25, MAP_D_M * 0.5), bed_mat)
	# 中层暗绿微光污水面（涵盖北/中段水渠，上层高台可清晰俯瞰水光流动）
	var water_tex := _make_water_pixel_tex()
	var w_mid := StandardMaterial3D.new()
	w_mid.albedo_texture = water_tex
	w_mid.albedo_color = Color(0.18, 0.44, 0.38, 0.86)
	w_mid.uv1_scale = Vector3(22.0, 22.0, 1.0)
	w_mid.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	w_mid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w_mid.roughness = 0.24
	w_mid.metallic_specular = 0.65
	w_mid.emission_enabled = true
	w_mid.emission = Color(0.06, 0.20, 0.18)
	w_mid.emission_energy_multiplier = 0.42
	_water_mats.append(w_mid)
	_plane(Vector2(MAP_W_M + 10.0, 29.0), Vector3(MAP_W_M * 0.5, Y_WATER_MID, 14.0), w_mid)
	# 底层沉水浅池水面（BOSS 厅与精英底池四周退潮浅水）
	var w_deep := w_mid.duplicate() as StandardMaterial3D
	w_deep.albedo_color = Color(0.14, 0.34, 0.36, 0.84)
	_water_mats.append(w_deep)
	_plane(Vector2(MAP_W_M + 10.0, 18.0), Vector3(MAP_W_M * 0.5, Y_WATER_DEEP, 33.5), w_deep)


func _build_architecture() -> void:
	# 1) 渲染所有三层石台、木栈道与实体石阶
	for s in _surfaces:
		var gate: String = str(s.get("gate", ""))
		if gate == "bridge" or gate == "top_plank":
			continue # 动态桥梁由 _build_mechanisms() 生成
		var r: Rect2 = s["r"]
		var stype: String = s["type"]
		if stype == "flat":
			var y_top: float = float(s["y0"])
			var is_wood: bool = bool(s.get("wood", false))
			if is_wood:
				# 悬空走私木栈道（木板面 + 下方深木支撑桩，视觉层次极强）
				_box_m(r, 0.22, _wood_deck_mat, y_top - 0.22)
				var px := r.position.x + 0.4
				while px <= r.end.x - 0.3:
					for pz in [r.position.y + 0.3, r.end.y - 0.3]:
						_box_m(Rect2(px - 0.12, pz - 0.12, 0.24, 0.24), y_top + 1.8, _wood_dark_mat, -2.0)
					px += 2.2
			else:
				# 实心砖石平台（下探到水底 + 顶部浅色压边石沿）
				var body_h := (y_top - (-2.25)) - 0.14
				_box_m(r, body_h, _stone_wall_mat, -2.25)
				_box_m(r.grow(0.08), 0.14, _stone_floor_mat, y_top - 0.14)
		elif stype == "slope_z":
			var steps := int(s.get("stairs", 8))
			var y0: float = float(s["y0"])
			var y1: float = float(s["y1"])
			var step_d := r.size.y / float(steps)
			for i in steps:
				var t := (float(i) + 0.5) / float(steps)
				var sy := lerpf(y0, y1, t)
				var sr := Rect2(r.position.x, r.position.y + float(i) * step_d, r.size.x, step_d + 0.04)
				_box_m(sr, sy - (-2.25), _stone_wall_mat, -2.25)
				_box_m(sr.grow(0.04), 0.10, _stone_trim_mat, sy - 0.10)

	# 2) 外围深邃地下穹顶砖石巨壁（彻底封死远景蓝天割裂感，并嵌入排水铁栅拱洞）
	_box_m(Rect2(-1.5, -1.6, MAP_W_M + 3.0, 1.8), 9.2, _stone_wall_mat, -2.4) # 北主外墙
	_box_m(Rect2(-1.8, -1.6, 2.0, MAP_D_M + 4.0), 8.6, _stone_wall_mat, -2.4) # 西外墙
	_box_m(Rect2(MAP_W_M - 0.2, -1.6, 2.0, MAP_D_M + 4.0), 8.6, _stone_wall_mat, -2.4) # 东外墙
	# 北主外墙嵌入周期排水铁栅暗口与扶壁石柱（增强地下水道宏伟纵深）
	for dx in [4.5, 9.2, 18.2, 27.6]:
		_box_m(Rect2(dx - 1.1, 0.12, 2.2, 0.35), 2.5, _color_mat(Color(0.03, 0.05, 0.06), 0.98), -0.5)
		_build_iron_portcullis(Vector3(dx, -0.5, 0.45), 2.1, 2.4, 0.0)
	for bx in [2.0, 6.8, 11.4, 16.6, 21.0, 25.6, 29.5]:
		_box_m(Rect2(bx - 0.45, -0.2, 0.90, 0.85), 8.8, _stone_trim_mat, -2.4)

	# 内部分层砖墙（形成三层阶梯立体箱庭包裹感）
	# 上层入口北墙 + 东北高台北墙
	_box_m(Rect2(10.5, 0.2, 6.8, 1.3), 4.6, _stone_wall_mat, -2.0)
	_box_m(Rect2(19.8, 0.7, 7.6, 1.3), 4.6, _stone_wall_mat, -2.0)
	# 西栈道北侧砖墙
	_box_m(Rect2(1.8, 6.8, 9.8, 1.4), 4.2, _stone_wall_mat, -2.0)
	# 中层北背墙（左侧、右侧排水管口上方、隐藏暗流室北墙）
	_box_m(Rect2(1.6, 15.2, 10.6, 1.3), 3.6, _stone_wall_mat, -2.0)
	_box_m(Rect2(15.6, 15.2, 7.0, 1.3), 3.6, _stone_wall_mat, -2.0)
	_box_m(Rect2(22.5, 14.9, 5.8, 1.3), 3.8, _stone_wall_mat, -2.0)
	# 黑烛会拱廊北墙 + 南矮墙（南墙注册遮挡淡隐）
	_box_m(Rect2(17.5, 23.0, 6.8, 1.2), 3.4, _stone_wall_mat, -2.0)
	# 底层沉水穹顶大厅：北墙（左右留主阶入口）+ 东西厚壁 + 四根宏伟石拱柱 + 中央干燥石坛
	_box_m(Rect2(3.8, 29.2, 7.0, 1.2), 4.6, _stone_wall_mat, -2.2)
	_box_m(Rect2(13.6, 29.2, 2.2, 1.2), 4.6, _stone_wall_mat, -2.2)
	_box_m(Rect2(3.8, 29.2, 1.2, 10.2), 4.6, _stone_wall_mat, -2.2)
	_box_m(Rect2(17.0, 30.4, 1.2, 9.0), 4.4, _stone_wall_mat, -2.2)
	# 沉水大厅中央干燥圆形石坛（略高于地面 0.14m，承托魔化巨鼠王）
	_cylinder(3.2, 0.16, Vector3(BOSS_M.x, Y_L3 + 0.08, BOSS_M.y), _stone_trim_mat, 16)
	# 沉水大厅四角宏伟石柱 + 顶部火盆
	for p in [Vector2(6.6, 31.8), Vector2(15.4, 31.8), Vector2(6.6, 37.2), Vector2(15.4, 37.2)]:
		_box_m(Rect2(p.x - 0.55, p.y - 0.55, 1.1, 1.1), 4.8, _stone_trim_mat, Y_L3)
		_add_brazier(Vector3(p.x, Y_L3 + 0.0, p.y + 0.85), Color(1.0, 0.62, 0.24), 1.05, 6.0)
	# 支线 C 腐淤底池北壁与东壁
	_box_m(Rect2(28.5, 26.8, 1.2, 9.0), 4.2, _stone_wall_mat, -2.2)
	_box_m(Rect2(21.2, 26.6, 3.6, 1.0), 3.6, _stone_wall_mat, -2.2)

	# 3) 上层入口东侧石栏杆（让玩家清晰感受“高台俯瞰水渠与对岸宝箱”的立体感！）
	for rz in [2.1, 4.9]:
		_box_m(Rect2(16.28, rz - 0.16, 0.24, 0.32), 0.78, _stone_trim_mat, Y_L1)
	_box_m(Rect2(16.32, 2.0, 0.16, 1.0), 0.52, _stone_trim_mat, Y_L1)
	_box_m(Rect2(16.32, 4.8, 0.16, 0.65), 0.52, _stone_trim_mat, Y_L1)


# ==============================================================================
# 3. 三大箱庭立体机关（绞盘降主桥、踢落木板回入口、单向水闸回中层）+ 两道锁闭阵营门
# ==============================================================================

func _build_mechanisms() -> void:
	# 1) 悬吊主铁桥（BRIDGE_RECT_M）：围绕南缘或北缘旋转，未放下时抬起 74° 拦路
	_bridge_pivot = Node3D.new()
	_bridge_pivot.position = Vector3(BRIDGE_RECT_M.get_center().x, Y_L1, BRIDGE_RECT_M.position.y)
	add_child(_bridge_pivot)
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(BRIDGE_RECT_M.size.x, 0.22, BRIDGE_RECT_M.size.y)
	var bmi := MeshInstance3D.new()
	bmi.mesh = bmesh
	bmi.material_override = _wood_deck_mat
	bmi.position = Vector3(0.0, -0.11, BRIDGE_RECT_M.size.y * 0.5)
	_bridge_pivot.add_child(bmi)
	# 两侧铁框梁
	for sx in [-BRIDGE_RECT_M.size.x * 0.48, BRIDGE_RECT_M.size.x * 0.48]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.14, 0.38, BRIDGE_RECT_M.size.y)
		rail.mesh = rm
		rail.material_override = _iron_mat
		rail.position = Vector3(sx, 0.08, BRIDGE_RECT_M.size.y * 0.5)
		_bridge_pivot.add_child(rail)
	_bridge_pivot.rotation_degrees.x = 0.0 if PartyData.sewer_bridge_down else -74.0

	# 2) 西栈道绞盘拉杆（操作主铁桥）
	_winch_wheel = _build_winch_prop(Vector3(WINCH_M.x, Y_L1, WINCH_M.y - 0.85))
	_register_interactable("winch", "铁桥绞盘", WINCH_M, WINCH_M + Vector2(0.0, 0.6), 1.35, Vector3(WINCH_M.x, Y_L1, WINCH_M.y - 0.85))
	_tag3d_m(Vector3(WINCH_M.x, Y_L1 + 1.55, WINCH_M.y - 0.85), "铁桥绞盘", true)

	# 3) 东北高台踢落木板（未踢落时竖立在东岸边，踢落后放平搭桥回入口！）
	_plank_pivot = Node3D.new()
	_plank_pivot.position = Vector3(PLANK_SHORTCUT_RECT_M.end.x, Y_L1, PLANK_SHORTCUT_RECT_M.get_center().y)
	add_child(_plank_pivot)
	var pmi := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(PLANK_SHORTCUT_RECT_M.size.x + 0.16, 0.16, PLANK_SHORTCUT_RECT_M.size.y)
	pmi.mesh = pm
	pmi.material_override = _wood_deck_mat
	pmi.position = Vector3(-PLANK_SHORTCUT_RECT_M.size.x * 0.5, -0.06, 0.0)
	_plank_pivot.add_child(pmi)
	_plank_pivot.rotation_degrees.z = 0.0 if PartyData.sewer_shortcut_top else -82.0
	_register_interactable("top_plank", "斜靠木板", PLANK_KICK_M, PLANK_KICK_M + Vector2(0.7, 0.0), 1.35, Vector3(PLANK_KICK_M.x, Y_L1, PLANK_KICK_M.y))
	_tag3d_m(Vector3(PLANK_KICK_M.x, Y_L1 + 1.55, PLANK_KICK_M.y), "快捷木板", true)

	# 4) 东排水管口 ↔ 东北高台 攀爬铁梯（双向传送，省去繁琐纯爬梯动画，手感干脆！）
	_build_wall_ladder(Vector3(EAST_LADDER_BOTTOM_M.x, Y_L2, EAST_LADDER_BOTTOM_M.y - 0.25), Y_L1 - Y_L2 + 0.2)
	_register_interactable("ladder_up", "通往高台的铁梯", EAST_LADDER_BOTTOM_M, EAST_LADDER_BOTTOM_M + Vector2(0.0, 1.0), 1.35, Vector3(EAST_LADDER_BOTTOM_M.x, Y_L2, EAST_LADDER_BOTTOM_M.y))
	_tag3d_m(Vector3(EAST_LADDER_BOTTOM_M.x, Y_L2 + 1.7, EAST_LADDER_BOTTOM_M.y), "↑ 爬上东北高台", false)
	_register_interactable("ladder_down", "返回排水管铁梯", EAST_LADDER_TOP_M, EAST_LADDER_TOP_M + Vector2(0.0, -0.8), 1.35, Vector3(EAST_LADDER_TOP_M.x, Y_L1, EAST_LADDER_TOP_M.y))
	_tag3d_m(Vector3(EAST_LADDER_TOP_M.x, Y_L1 + 1.35, EAST_LADDER_TOP_M.y), "↓ 下至排水管", true)

	# 5) 东南单向水闸捷径（精英池北侧拉杆 → 抬起东水闸铁栅）
	_east_gate_bars = _build_iron_portcullis(Vector3(EAST_GATE_RECT_M.get_center().x, Y_L3, EAST_GATE_RECT_M.end.y - 0.1), 2.5, 2.6, 0.0)
	_east_gate_bars.position.y = (Y_L3 + 2.5) if PartyData.sewer_shortcut_east else Y_L3
	_east_lever_arm = _build_winch_prop(Vector3(EAST_LEVER_M.x + 1.1, Y_L3, EAST_LEVER_M.y))
	_register_interactable("east_lever", "单向水闸拉杆", EAST_LEVER_M, EAST_LEVER_M + Vector2(-0.6, 0.8), 1.45, Vector3(EAST_LEVER_M.x + 1.1, Y_L3, EAST_LEVER_M.y))
	_tag3d_m(Vector3(EAST_LEVER_M.x + 0.8, Y_L3 + 1.55, EAST_LEVER_M.y), "水闸捷径拉杆", true)

	# 6) 锁闭阵营门 1：西栈道尽头北墙「夜鸦团本部暗门」（正面朝南迎向镜头，清晰呈现乌鸦纹章与铁链大锁）
	_build_locked_faction_door(Vector3(4.3, Y_L1, 8.24), 0.0, "res://assets/sewer/door-raven.png", Color(0.75, 0.85, 1.0), 0.14, "夜鸦团暗门（锁）")
	_register_interactable("raven_door", "夜鸦团暗门", Vector2(4.3, 8.6), Vector2(4.3, 9.6), 1.65, Vector3(4.3, Y_L1, 8.24))

	# 7) 锁闭阵营门 2：中层东拱廊尽头北墙「黑烛会封印铁门」（正面朝南迎向镜头，清晰呈现血紫法印与铁链）
	_build_locked_faction_door(Vector3(22.1, Y_L2, 24.22), 0.0, "res://assets/sewer/door-candle.png", Color(0.95, 0.72, 1.0), 0.22, "黑烛会封印门（锁）")
	_register_interactable("candle_door", "黑烛会封印门", Vector2(22.1, 24.6), Vector2(22.1, 25.6), 1.65, Vector3(22.1, Y_L2, 24.22))

	# 8) 入口返城绳梯（回洛城小巷旧水井）
	_build_wall_ladder(Vector3(EXIT_LADDER_M.x, Y_L1, EXIT_LADDER_M.y - 0.25), 2.8)
	_register_interactable("exit_city", "井口绳梯", EXIT_LADDER_M, EXIT_LADDER_M + Vector2(0.0, 0.9), 1.45, Vector3(EXIT_LADDER_M.x, Y_L1, EXIT_LADDER_M.y))
	_tag3d_m(Vector3(EXIT_LADDER_M.x, Y_L1 + 1.85, EXIT_LADDER_M.y), "↑ 返回洛城小巷", false)


func _build_props_and_landmarks() -> void:
	# 1) 各地标照明火盆 / 壁灯（构筑冷暖光影对比）
	_add_brazier(Vector3(12.3, Y_L1, 2.3), Color(1.0, 0.68, 0.30), 1.25, 6.8) # 入口检修台
	_add_brazier(Vector3(15.8, Y_L1, 8.6), Color(1.0, 0.65, 0.28), 1.10, 6.2) # 断桥口
	_add_brazier(Vector3(8.2, Y_L1, 8.6), Color(0.66, 0.82, 1.0), 0.95, 5.8)  # 夜鸦栈道冷蓝提灯
	_add_brazier(Vector3(22.2, Y_L1, 3.0), Color(1.0, 0.78, 0.36), 1.25, 6.5) # 东北高台照亮“望梅止渴”宝箱！
	_add_brazier(Vector3(11.0, Y_L2, 17.4), Color(1.0, 0.66, 0.28), 1.15, 6.6) # 漫水闸心
	_add_brazier(Vector3(24.0, Y_L2, 17.2), Color(0.70, 0.92, 0.78), 0.95, 5.8) # 东排水管口幽绿微光
	_add_brazier(Vector3(BONFIRE_M.x, Y_L2, BONFIRE_M.y), Color(1.0, 0.58, 0.20), 1.45, 7.2) # 战前休整火盆
	_register_interactable("bonfire", "休整火盆", BONFIRE_M, BONFIRE_M + Vector2(1.1, 0.4), 1.35, Vector3(BONFIRE_M.x, Y_L2, BONFIRE_M.y))
	_tag3d_m(Vector3(BONFIRE_M.x, Y_L2 + 1.35, BONFIRE_M.y), "休整火盆", true)
	# 黑烛会拱廊幽紫黑蜡烛光（沿走廊一路引向北墙黑烛封印门）
	for cx in [18.6, 20.3, 23.4]:
		_add_black_candle(Vector3(cx, Y_L2, 24.48))
	_add_light_tracked(Vector3(22.1, Y_L2 + 1.4, 25.4), Color(0.68, 0.34, 0.95), 1.45, 6.4)
	_add_light_tracked(Vector3(4.3, Y_L1 + 1.4, 9.2), Color(0.76, 0.88, 1.0), 0.95, 5.4)
	# 腐淤精英底池冷绿腐光 + 警示木牌
	_add_light_tracked(Vector3(ELITE_M.x, Y_L3 + 1.6, ELITE_M.y), Color(0.58, 0.86, 0.42), 1.15, 7.4)
	_tag3d_m(Vector3(16.8, Y_L2 + 1.2, 27.9), "⚠ 腐淤深池（强敌）", true)

	# 2) 真 3D 走私木箱 / 木桶（夜鸦西栈道避开北墙暗门、暗流密缝、东北高台库）
	_plant_3d_crate_m(Vector3(3.3, Y_L1, 10.2), 0.70, 12.0)
	_plant_3d_crate_m(Vector3(5.6, Y_L1, 8.65), 0.56, -8.0)
	_plant_3d_barrel_m(Vector3(4.1, Y_L1, 10.25), 0.32, 0.76)
	_plant_3d_barrel_m(Vector3(21.4, Y_L1, 5.6), 0.32, 0.76)
	_plant_3d_crate_m(Vector3(3.4, Y_L2, 17.3), 0.64, 14.0)
	_plant_3d_barrel_m(Vector3(3.6, Y_L2, 19.6), 0.32, 0.76)

	# 3) 支线 B · 暗流密缝世界观残页（可阅读线索）
	var note_pos := Vector2(4.4, 18.4)
	_box_m(Rect2(note_pos.x - 0.28, note_pos.y - 0.22, 0.56, 0.44), 0.04, _color_mat(Color(0.90, 0.84, 0.68), 0.85), Y_L2)
	_register_interactable("sewer_note", "湿润的旧笔记", note_pos, note_pos + Vector2(0.8, 0.0), 1.25, Vector3(note_pos.x, Y_L2, note_pos.y))
	_tag3d_m(Vector3(note_pos.x, Y_L2 + 0.95, note_pos.y), "旧笔记残页", true)


func _build_mobs_and_chests() -> void:
	# 1) 三个高回报探索宝箱（东北高台补给箱、暗流密缝材料箱、腐淤底池秘宝金箱）
	_plant_chest("ne_chest", Vector2(24.6, 3.3), Y_L1, false, "东北高台补给箱", 50, "荧光苔藓 ×3、废铁零件 ×2、金币 ×50")
	_plant_chest("west_chest", Vector2(3.5, 19.2), Y_L2, false, "暗流旧物箱", 35, "阴暗菌菇 ×2、陈旧止血草 ×2、金币 ×35")
	_plant_chest("elite_chest", Vector2(26.8, 33.4), Y_L3, true, "腐淤秘宝金箱", 100, "精炼腐铁核 ×1、高纯魔晶碎 ×2、金币 ×100")

	# 2) 普通遭遇使用通用 4向巡逻明雷（魔息暗影）；精英与 BOSS 保持专属大立绘原地镇守不动
	if not bool(PartyData.sewer_cleared_mobs.get("rats", false)):
		_plant_roamer_mob("rats", "暗影魔物 · 疫病沟鼠群", Vector2(14.0, 18.8), Y_L2, Rect2(11.6, 17.5, 4.8, 2.5))
	if not bool(PartyData.sewer_cleared_mobs.get("ooze_bat", false)):
		_plant_roamer_mob("ooze_bat", "暗影魔物 · 暗渠魔物", Vector2(14.8, 25.6), Y_L2, Rect2(12.8, 24.4, 3.8, 2.5))
	if not PartyData.sewer_elite_defeated:
		_plant_mob("elite_golem", "支线精英 · 腐淤铁栅巨像", "res://assets/sewer/enemies/elite-sludge-golem.png", ELITE_M, Y_L3, 2.35, 2.25)
	if not PartyData.sewer_boss_defeated:
		_plant_mob("boss_rat", "魔化巨鼠王 · 噬渠灾厄", "res://assets/sewer/enemies/boss-corrupted-rat.png", BOSS_M, Y_L3 + 0.16, 2.95, 2.65)


func _plant_chest(id: String, at_m: Vector2, y0: float, is_gold: bool, title: String, gold_amt: int, desc: String) -> void:
	var opened := bool(PartyData.sewer_chests_opened.get(id, false))
	var root := Node3D.new()
	root.position = Vector3(at_m.x, y0, at_m.y)
	add_child(root)
	var body_mat := _chest_gold_mat if is_gold else _chest_wood_mat
	var trim_mat := _gold_mat if is_gold else _iron_mat
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.92, 0.48, 0.60)
	body.mesh = bm
	body.material_override = body_mat
	body.position = Vector3(0.0, 0.24, 0.0)
	root.add_child(body)
	# 四角与底沿加固铁/金包边 + 正面铜锁扣
	for sx in [-0.45, 0.45]:
		var band := MeshInstance3D.new()
		var bdm := BoxMesh.new()
		bdm.size = Vector3(0.08, 0.50, 0.64)
		band.mesh = bdm
		band.material_override = trim_mat
		band.position = Vector3(sx, 0.25, 0.0)
		root.add_child(band)
	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.18, 0.20, 0.08)
	clasp.mesh = clm
	clasp.material_override = _gold_mat
	clasp.position = Vector3(0.0, 0.42, 0.31)
	root.add_child(clasp)
	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.96, 0.18, 0.64)
	lid.mesh = lm
	lid.material_override = body_mat
	lid.position = Vector3(0.0, 0.54, -0.18 if opened else 0.0)
	lid.rotation_degrees.x = -68.0 if opened else 0.0
	root.add_child(lid)
	_chests[id] = {"root": root, "lid": lid, "gold": gold_amt, "desc": desc, "title": title}
	_register_interactable("chest:" + id, title, at_m, at_m + Vector2(0.0, 0.95), 1.35, Vector3(at_m.x, y0, at_m.y))
	_tag3d_m(Vector3(at_m.x, y0 + 1.25, at_m.y), title if not opened else title + "（已开）", opened)


func _plant_roamer_mob(id: String, title: String, at_m: Vector2, y0: float, patrol_rect: Rect2) -> void:
	# 通用普通遇敌明雷：4向循环巡逻，进战后再切入具体怪物编组
	var root := Node3D.new()
	root.position = Vector3(at_m.x, y0, at_m.y)
	add_child(root)
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = _roamer_frames
	spr.animation = "south"
	spr.play("south")
	# 96x96 对齐画布（有效身高 ~62px，foot_y = 84），与卡兹 1.33x 等比协调
	spr.pixel_size = PIXEL_SIZE * 1.42
	spr.centered = false
	spr.offset = Vector2(-48.0, -11.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -6.0
	root.add_child(spr)
	root.add_child(_make_blob_shadow(1.35))
	# 脚下暗紫魔息微光环，强化“巡逻明雷”辨识度
	var aura := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.45, 1.15)
	aura.mesh = pm
	var amat := StandardMaterial3D.new()
	amat.albedo_texture = _get_soft_glow_tex()
	amat.albedo_color = Color(0.56, 0.22, 0.86, 0.34)
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	aura.material_override = amat
	aura.position = Vector3(0.0, 0.025, 0.0)
	root.add_child(aura)
	var lbl := _tag3d_m(Vector3(at_m.x, y0 + 2.05, at_m.y), title, false)
	var interact_item := {
		"id": "mob:" + id, "title": title, "at": at_m,
		"stand": at_m + Vector2(0.0, 0.9), "radius": 1.65, "world": Vector3(at_m.x, y0, at_m.y),
	}
	_interactables.append(interact_item)
	_speaker_pos_map[title] = interact_item["world"]
	var entry := {
		"id": id, "title": title, "node": root, "spr": spr, "label": lbl,
		"at": at_m, "y0": y0, "radius": 1.65, "roamer": true,
		"patrol_rect": patrol_rect, "goal": at_m, "wait": 0.4,
		"facing": "south", "interact": interact_item,
	}
	_mobs.append(entry)


func _plant_mob(id: String, title: String, tex_path: String, at_m: Vector2, y0: float, target_h_m: float, hit_r_m: float, extra_tex: String = "", extra_off: Vector3 = Vector3.ZERO, extra_h: float = 1.2) -> void:
	var tex := _load_pixel_tex(tex_path)
	if tex == null:
		return
	var root := Node3D.new()
	root.position = Vector3(at_m.x, y0, at_m.y)
	add_child(root)
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = target_h_m / float(maxi(tex.get_height(), 1))
	spr.centered = false
	spr.offset = Vector2(-float(tex.get_width()) * 0.5, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -6.0
	root.add_child(spr)
	root.add_child(_make_blob_shadow(target_h_m * 0.85))
	if not extra_tex.is_empty():
		var tex2 := _load_pixel_tex(extra_tex)
		if tex2 != null:
			var spr2 := Sprite3D.new()
			spr2.texture = tex2
			spr2.pixel_size = extra_h / float(maxi(tex2.get_height(), 1))
			spr2.centered = false
			spr2.offset = Vector2(-float(tex2.get_width()) * 0.5, 0.0)
			spr2.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			spr2.shaded = true
			spr2.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			spr2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			spr2.rotation_degrees.x = -6.0
			spr2.position = extra_off
			root.add_child(spr2)
	var lbl := _tag3d_m(Vector3(at_m.x, y0 + target_h_m + 0.35, at_m.y), title, false)
	var entry := {"id": id, "title": title, "node": root, "spr": spr, "label": lbl, "at": at_m, "y0": y0, "radius": hit_r_m, "roamer": false}
	_mobs.append(entry)
	_register_interactable("mob:" + id, title, at_m, at_m + Vector2(0.0, -1.6), hit_r_m, Vector3(at_m.x, y0, at_m.y))


# ==============================================================================
# 4. 丁达尔天窗冷光柱 & 地下漂浮微尘粒子
# ==============================================================================

func _build_godrays() -> void:
	# 沉水穹顶大厅头顶铁栅斜射两束冷青天窗光柱 + 入口井口垂直天光
	var specs: Array = [
		{"pos": Vector3(BOSS_M.x - 1.2, Y_L3 + 3.6, BOSS_M.y - 0.5), "sz": Vector2(3.6, 8.2), "rot": Vector3(14.0, -18.0, 14.0), "col": Color(0.62, 0.84, 1.0, 0.16)},
		{"pos": Vector3(BOSS_M.x + 1.6, Y_L3 + 3.6, BOSS_M.y + 0.6), "sz": Vector2(3.0, 8.0), "rot": Vector3(12.0, -22.0, 12.0), "col": Color(0.58, 0.80, 0.98, 0.14)},
		{"pos": Vector3(EXIT_LADDER_M.x, Y_L1 + 2.8, EXIT_LADDER_M.y + 0.8), "sz": Vector2(2.4, 6.2), "rot": Vector3(10.0, 0.0, 6.0), "col": Color(0.84, 0.90, 0.96, 0.15)},
	]
	for sp in specs:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = sp["sz"]
		mi.mesh = qm
		var mat := ShaderMaterial.new()
		mat.shader = GODRAY_SHADER
		mat.set_shader_parameter("ray_color", sp["col"])
		mat.set_shader_parameter("time_speed", 0.24)
		mi.material_override = mat
		mi.position = sp["pos"]
		mi.rotation_degrees = sp["rot"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_godrays.append(mi)


func _build_dust_particles() -> void:
	_dust_particles = CPUParticles3D.new()
	_dust_particles.amount = 34
	_dust_particles.lifetime = 4.6
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust_particles.emission_box_extents = Vector3(8.5, 2.8, 8.5)
	_dust_particles.direction = Vector3(0.15, 0.35, 0.1)
	_dust_particles.gravity = Vector3.ZERO
	_dust_particles.initial_velocity_min = 0.06
	_dust_particles.initial_velocity_max = 0.18
	var qm := QuadMesh.new()
	qm.size = Vector2(0.06, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_soft_glow_tex()
	mat.albedo_color = Color(0.68, 0.90, 0.84, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.surface_set_material(0, mat)
	_dust_particles.mesh = qm
	add_child(_dust_particles)


# ==============================================================================
# 5. 主角卡兹（格子寻路 + WASD + 三层平滑海拔采样）
# ==============================================================================

func _build_player() -> void:
	player = Node3D.new()
	add_child(player)
	_kaz_walk = _make_walk_sprite()
	player.add_child(_kaz_walk)
	player.add_child(_make_blob_shadow(0.68))
	_kaz_px = SPAWN_M * PPU


func _make_walk_sprite() -> AnimatedSprite3D:
	var sf := SpriteFrames.new()
	var offset := Vector2.ZERO
	var first := true
	for dir_name in DIRS:
		sf.add_animation(dir_name)
		sf.set_animation_loop(dir_name, true)
		sf.set_animation_speed(dir_name, 0.0)
		for i in FRAME_COUNT:
			var tex := _load_pixel_tex("res://assets/kaz-green/walk/walk-%s-%d.png" % [dir_name, i])
			if first and tex != null:
				offset = _actor_offset(tex)
				first = false
			if tex != null:
				sf.add_frame(dir_name, tex)
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = sf
	spr.animation = _kaz_facing
	spr.frame = 0
	spr.pixel_size = PIXEL_SIZE * ACTOR_SCALE
	spr.centered = false
	spr.offset = offset
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -6.0
	return spr


func _surface_height_at_m(p: Vector2) -> float:
	for s in _surfaces:
		var r: Rect2 = s["r"]
		if r.grow(0.18).has_point(p):
			if s["type"] == "slope_z":
				var t := clampf((p.y - r.position.y) / maxf(r.size.y, 0.01), 0.0, 1.0)
				return lerpf(float(s["y0"]), float(s["y1"]), t)
			return float(s["y0"])
	return Y_L2


func _rebuild_grid() -> void:
	var g := WalkGrid.new()
	g.setup(Vector2.ZERO, Vector2(MAP_W, MAP_H), false)
	for s in _surfaces:
		var gate: String = str(s.get("gate", ""))
		if gate == "bridge" and not PartyData.sewer_bridge_down:
			continue
		if gate == "top_plank" and not PartyData.sewer_shortcut_top:
			continue
		if gate == "east_gate" and not PartyData.sewer_shortcut_east:
			continue
		var r: Rect2 = s["r"]
		var px_r := Rect2(r.position * PPU, r.size * PPU)
		# 只收 4px。收 8px 会在相接的平台之间空出一整格，入口被封死。
		g.fill_rect(px_r.grow(-4.0), true)
	# 沉水大厅四角巨柱与火盆留出碰撞
	for p in [Vector2(6.6, 31.8), Vector2(15.4, 31.8), Vector2(6.6, 37.2), Vector2(15.4, 37.2), BONFIRE_M]:
		g.stamp_circle(p * PPU, 28.0, false)
	# 实体砖墙。地面填充会把贴墙的那一格标成可走，格子中心却落在墙体里。
	for w in SOLID_WALLS:
		var px_r := Rect2(w.position * PPU, w.size * PPU)
		g.fill_rect(px_r.grow(10.0), false)
	_grid = g


func _kaz_snap() -> void:
	if _grid == null:
		return
	var c := _grid.nearest_passable(_grid.world_to_cell(_kaz_px))
	_kaz_px = _grid.cell_center(c)


func _kaz_sync() -> void:
	if player == null:
		return
	var m := _kaz_px * PIXEL_SIZE
	player.position = Vector3(m.x, _surface_height_at_m(m), m.y)


func _kaz_walk_to(dest_px: Vector2) -> void:
	if _grid == null:
		return
	var start := _grid.world_to_cell(_kaz_px)
	var goal := _grid.nearest_passable(_grid.world_to_cell(dest_px))
	_kaz_target = _grid.cell_center(goal)
	_kaz_path = _grid.find_path(start, goal)
	_kaz_path_i = 0
	if _kaz_path.is_empty():
		_kaz_moving = false
		return
	if _kaz_path.size() > 1:
		_kaz_path_i = 1
	_kaz_moving = true


func _kaz_update(delta: float) -> void:
	if _kaz_frozen:
		return
	var dir := _read_move_keys() if _input_enabled else Vector2.ZERO
	if dir != Vector2.ZERO:
		_kaz_path.clear()
		_kaz_moving = false
		_pending_interact = {}
		var step := dir * KAZ_SPEED * delta
		var nx := _kaz_px + Vector2(step.x, 0.0)
		if _grid != null and _grid.is_passable_world(nx):
			_kaz_px = nx
		var ny := _kaz_px + Vector2(0.0, step.y)
		if _grid != null and _grid.is_passable_world(ny):
			_kaz_px = ny
		_kaz_face_vec(dir)
		_kaz_anim(step.length())
	elif _kaz_moving:
		if _grid == null or _kaz_path.is_empty() or _kaz_path_i >= _kaz_path.size():
			_kaz_moving = false
			_kaz_idle()
		else:
			var goal := _grid.cell_center(_kaz_path[_kaz_path_i])
			var to := goal - _kaz_px
			if to.length() <= 2.0:
				_kaz_px = goal
				if _kaz_path_i >= _kaz_path.size() - 1:
					_kaz_moving = false
					_kaz_idle()
				else:
					_kaz_path_i += 1
			else:
				var move := to.normalized() * minf(KAZ_SPEED * delta, to.length())
				_kaz_px += move
				_kaz_face_vec(move)
				_kaz_anim(move.length())
	else:
		_kaz_idle()
	_kaz_sync()


func _read_move_keys() -> Vector2:
	var x := (1.0 if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT) else 0.0) \
		- (1.0 if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT) else 0.0)
	var y := (1.0 if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) else 0.0) \
		- (1.0 if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP) else 0.0)
	var v := Vector2(x, y)
	return v.normalized() if v.length() > 0.0 else Vector2.ZERO


func _kaz_face_vec(v: Vector2) -> void:
	if v.length() < 0.01:
		return
	if absf(v.x) > absf(v.y):
		_kaz_facing = "east" if v.x > 0.0 else "west"
	else:
		_kaz_facing = "south" if v.y > 0.0 else "north"
	_kaz_walk.animation = _kaz_facing


func _kaz_anim(dist: float) -> void:
	_kaz_carry += dist
	while _kaz_carry >= STEP_PX:
		_kaz_carry -= STEP_PX
		_kaz_frame = (_kaz_frame + 1) % FRAME_COUNT
	_kaz_walk.frame = _kaz_frame


func _kaz_idle() -> void:
	_kaz_carry = 0.0
	_kaz_frame = 0
	if _kaz_walk != null:
		_kaz_walk.frame = 0


# ==============================================================================
# 6. 机关交互、阵营锁门、宝箱拾取与战斗触发
# ==============================================================================

func _register_interactable(id: String, title: String, at_m: Vector2, stand_m: Vector2, radius_m: float, world_pos: Vector3) -> void:
	_interactables.append({
		"id": id, "title": title, "at": at_m, "stand": stand_m, "radius": radius_m, "world": world_pos,
	})
	_speaker_pos_map[title] = world_pos


func _pick_interactable_m(pt_m: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 999.0
	for item in _interactables:
		var id: String = item["id"]
		if id.begins_with("mob:"):
			var mob_id := id.trim_prefix("mob:")
			if _find_mob(mob_id).is_empty():
				continue
		var d := pt_m.distance_to(item["at"])
		if d <= float(item["radius"]) and d < best_d:
			best = item
			best_d = d
	return best


func _run_interactable(item: Dictionary) -> void:
	var id: String = item["id"]
	if id == "exit_city":
		_leaving = true
		get_tree().set_meta("city_return_at", Vector2(92.0, 504.0))
		get_tree().change_scene_to_file(CITY_SCENE)
		return
	if id == "winch":
		if PartyData.sewer_bridge_down:
			_line("悬吊铁桥已经放平，可以顺着主路下潜至中层暗渠。")
			return
		PartyData.sewer_bridge_down = true
		_rebuild_grid()
		var tw := create_tween()
		tw.tween_property(_winch_wheel, "rotation_degrees:z", -360.0, 0.75)
		tw.parallel().tween_property(_bridge_pivot, "rotation_degrees:x", 0.0, 0.90).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_say("卡兹", "咔哒——轰隆！东边主渠的悬吊铁桥放下来了，现在可以往深处走了。", Callable())
		return
	if id == "top_plank":
		if PartyData.sewer_shortcut_top:
			_line("木板已经架好，可以直接跨过水渠返回旧水井入口。")
			return
		PartyData.sewer_shortcut_top = true
		_rebuild_grid()
		var tw := create_tween()
		tw.tween_property(_plank_pivot, "rotation_degrees:z", 0.0, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_say("卡兹", "砰！木板架稳了——原来东北高台就正对着入口水井，这下回城方便多了！", Callable())
		return
	if id == "ladder_up":
		_kaz_px = EAST_LADDER_TOP_M * PPU
		_kaz_snap()
		_kaz_sync()
		_line("顺着生锈铁梯爬上了东北高台！")
		return
	if id == "ladder_down":
		_kaz_px = (EAST_LADDER_BOTTOM_M + Vector2(0.0, 0.9)) * PPU
		_kaz_snap()
		_kaz_sync()
		_line("顺铁梯回到了东排水管口。")
		return
	if id == "east_lever":
		if PartyData.sewer_shortcut_east:
			_line("东侧水闸铁栅已经升起，可直接通往中层排水管口。")
			return
		PartyData.sewer_shortcut_east = true
		_rebuild_grid()
		var tw := create_tween()
		tw.tween_property(_east_lever_arm, "rotation_degrees:z", -320.0, 0.65)
		tw.parallel().tween_property(_east_gate_bars, "position:y", Y_L3 + 2.5, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_say("卡兹", "沉重的铁栅升起来了！这条近路能直接通回中层的东排水管口。", Callable())
		return
	if id == "raven_door":
		PartyData.mark_sewer_side_seen()
		_say("卡兹", "厚重的铁栅门从里面上了死栓，门板上刻着展翼乌鸦的记号……", func():
			_say("卡兹", "门缝里飘出草药和火药的味道，后面八成就是夜鸦团在洛城的地下本部。眼下打不开，先记着。", Callable())
		)
		return
	if id == "candle_door":
		_say("卡兹", "整扇铁门被黑蜡封条和锈铁链缠得死死的，空气里一股刺鼻的焦蜡味。", func():
			_say("卡兹", "门后隐约传来低沉的诵念声……这肯定是黑烛会的据点入口，普通钥匙绝对打不开。", Callable())
		)
		return
	if id == "bonfire":
		PartyData.rest_full_heal()
		_line("在温暖火盆边稍作休整，恢复了全部体力！（前方即为下水道最深处）")
		return
	if id == "sewer_note":
		_say("卡兹", "『拾遗残页』：最近南渠深处的魔气越来越浓，连下水道沟鼠都畸变成了怪物。那些黑衣人半夜总往黑烛封门那边搬运箱子……", Callable())
		return
	if id.begins_with("chest:"):
		var cid := id.trim_prefix("chest:")
		if bool(PartyData.sewer_chests_opened.get(cid, false)):
			_line("这个宝箱已经空了。")
			return
		PartyData.sewer_chests_opened[cid] = true
		var cinfo: Dictionary = _chests[cid]
		var lid: Node3D = cinfo["lid"]
		var tw := create_tween()
		tw.tween_property(lid, "rotation_degrees:x", -68.0, 0.35)
		tw.parallel().tween_property(lid, "position:z", -0.18, 0.35)
		PartyData.add_gold(int(cinfo["gold"]))
		_say("卡兹", "打开了%s！获得：%s。" % [str(cinfo["title"]), str(cinfo["desc"])], Callable())
		return
	if id.begins_with("mob:"):
		var mob_id := id.trim_prefix("mob:")
		_start_sewer_battle(mob_id)


func _find_mob(mob_id: String) -> Dictionary:
	for m in _mobs:
		if str(m["id"]) == mob_id:
			return m
	return {}


func _start_sewer_battle(mob_id: String) -> void:
	if _in_battle:
		return
	_active_mob_id = mob_id
	if mob_id == "boss_rat":
		_say("卡兹", "好大的魔化巨鼠……！脊背上全是被魔气侵蚀爆出的暗紫晶体，就是它盘踞在下水道深处作祟！", func(): _open_battle_now(mob_id))
	elif mob_id == "elite_golem":
		_say("卡兹", "淤泥和铁栅栏竟然凝成了巨怪……这家伙不好惹，但后面那只金箱子肯定值回票价！", func(): _open_battle_now(mob_id))
	else:
		_open_battle_now(mob_id)


func _open_battle_now(mob_id: String) -> void:
	_in_battle = true
	_kaz_frozen = true
	_set_field_hidden(true)
	var is_boss_tier := (mob_id == "boss_rat" or mob_id == "elite_golem")
	_switch_bgm("boss" if is_boss_tier else "battle")
	if not _battle.is_connected("finished", _on_battle_finished):
		_battle.connect("finished", _on_battle_finished)
	_battle.call("open_sewer_fight", mob_id)


func _on_battle_finished(result: String) -> void:
	_in_battle = false
	_battle.visible = false
	_switch_bgm("explore")
	_set_field_hidden(false)
	_kaz_frozen = false
	_encounter_cooldown = 2.4
	if result != "win":
		_line("暂时撤退，回火盆边休整后再战！" if result == "flee" else "太勉强了……先重整旗鼓。")
		return
	# 击败当前魔物：清除地图上的实体并持久化战果
	var mob := _find_mob(_active_mob_id)
	if not mob.is_empty():
		if is_instance_valid(mob["node"]):
			mob["node"].queue_free()
		if is_instance_valid(mob["label"]):
			mob["label"].queue_free()
		_mobs.erase(mob)
	if _active_mob_id == "boss_rat":
		PartyData.sewer_boss_defeated = true
		PartyData.mark_sewer_end_reached()
		_refresh_quest()
		_say("卡兹", "呼……终于放倒了这头魔化巨鼠王！取下它背上的魔化结晶当证物，可以回佣兵工会交差了。", Callable())
	elif _active_mob_id == "elite_golem":
		PartyData.sewer_elite_defeated = true
		_say("卡兹", "腐淤铁栅巨像倒下了！快去开后方的秘宝金箱，别忘了扳动北边的水闸捷径！", Callable())
	else:
		PartyData.sewer_cleared_mobs[_active_mob_id] = true
		_line("清理了暗渠魔物，前路畅通！")


func _set_field_hidden(hidden: bool) -> void:
	if hidden:
		_battle_hidden.clear()
		var nodes: Array = [player, _quest, _toast, _talk]
		for m in _mobs:
			nodes.append(m["node"])
		nodes.append_array(_map_labels)
		for n in nodes:
			if n != null and is_instance_valid(n):
				_battle_hidden.append({"node": n, "visible": n.visible})
				n.visible = false
	else:
		for entry in _battle_hidden:
			if is_instance_valid(entry["node"]):
				entry["node"].visible = entry["visible"]
		_battle_hidden.clear()


# ==============================================================================
# 7. 输入、相机、HUD 与每帧驱动
# ==============================================================================

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 29.0
	_camera.near = 0.5
	_camera.far = 90.0
	add_child(_camera)
	_camera.make_current()
	_apply_camera(1.0)


func _apply_camera(t: float) -> void:
	if _camera == null or player == null:
		return
	var focus: Vector3 = player.position
	var yaw_rad := deg_to_rad(_cam_yaw_deg)
	var dist := (13.6 if _far_cam else 9.8) * _cam_zoom
	var height := (15.4 if _far_cam else 7.4) * _cam_zoom
	var off := Vector3(sin(yaw_rad) * dist, height, cos(yaw_rad) * dist)
	var target := focus + Vector3(0.0, 0.85, 0.0)
	var goal := focus + off
	_camera.position = goal if t >= 0.99 else _camera.position.lerp(goal, t)
	_camera.look_at(target, Vector3.UP)


func _build_post_fx() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	# 严守 HD-2D 管线规范：绝不开全屏抽行或强描边，保五官锐利
	_post_mat.set_shader_parameter("pixel_snap", 0.0)
	_post_mat.set_shader_parameter("edge_ink", 0.0)
	_post_mat.set_shader_parameter("bloom_threshold", 0.72)
	_post_mat.set_shader_parameter("bloom_strength", 0.28)
	_post_mat.set_shader_parameter("vignette_strength", 0.36)
	_post_mat.set_shader_parameter("warmth", 0.02)
	_post_rect.material = _post_mat
	layer.add_child(_post_rect)


func _build_marker() -> void:
	_marker = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.18
	cyl.bottom_radius = 0.18
	cyl.height = 0.02
	_marker.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.84, 0.36, 0.9)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.material_override = m
	_marker.visible = false
	add_child(_marker)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	_quest = Label.new()
	_quest.add_theme_font_override("font", _font)
	_quest.add_theme_font_size_override("font_size", 11)
	_quest.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	_quest.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09, 0.92))
	_quest.add_theme_constant_override("outline_size", 3)
	_quest.position = Vector2(10.0, 38.0)
	_quest.size = Vector2(360.0, 18.0)
	layer.add_child(_quest)

	_hint = Label.new()
	_hint.position = Vector2(10.0, 338.0)
	_hint.size = Vector2(620.0, 18.0)
	_hint.add_theme_font_override("font", _font)
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.add_theme_color_override("font_color", Color(0.92, 0.88, 0.76, 0.88))
	_hint.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.06, 0.92))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.text = "左键移动／点机关与魔物互动 · WASD · [1]后期 [2]光柱 [3]照明 [4]视角 滚轮缩放 [C]复位"
	layer.add_child(_hint)

	_toast = Label.new()
	_toast.position = Vector2(40.0, 298.0)
	_toast.size = Vector2(560.0, 44.0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_override("font", _font)
	_toast.add_theme_font_size_override("font_size", 16)
	_toast.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	_toast.add_theme_constant_override("outline_size", 4)
	_toast.visible = false
	layer.add_child(_toast)

	# 调试：左上角实时显示鼠标落点坐标；独立于 HUD，避免被菜单层盖住
	var coord_layer := CanvasLayer.new()
	coord_layer.layer = 30
	add_child(coord_layer)
	_coord = Label.new()
	_coord.position = Vector2(176.0, 8.0)
	_coord.size = Vector2(150.0, 20.0)
	_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord.add_theme_font_override("font", _font)
	_coord.add_theme_font_size_override("font_size", 12)
	_coord.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_coord.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_coord.add_theme_constant_override("outline_size", 3)
	_coord.text = "-- , --"
	coord_layer.add_child(_coord)


func _refresh_quest() -> void:
	if _quest == null:
		return
	if PartyData.sewer_boss_defeated:
		_quest.text = "目标：已击败魔化巨鼠王，从北井绳梯回城交差"
	elif not PartyData.sewer_bridge_down:
		_quest.text = "目标：在西侧走私栈道寻找绞盘，放下主渠悬吊铁桥"
	else:
		_quest.text = "目标：沿主路下潜至底层沉水大厅，清除盘踞魔物"


func _line(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.visible = true
	_toast.modulate = Color.WHITE
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.4)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.35)


func _build_talk() -> void:
	_talk_bubble = UiFeedback.create_talk_bubble(self, 30, _advance_talk, _font)
	_talk = _talk_bubble.layer


func _say(who: String, line: String, then: Callable) -> void:
	_talk_next = then
	var head := player.global_position + Vector3(0.0, 1.75, 0.0)
	_talk_bubble.show_line(who, line, _camera.unproject_position(head))
	_talk_open = true


func _advance_talk() -> void:
	if not _talk_open:
		return
	_talk_open = false
	_talk_bubble.hide_bubble()
	var next := _talk_next
	_talk_next = Callable()
	if next.is_valid():
		next.call()


func _unhandled_input(event: InputEvent) -> void:
	if _shot:
		return
	if _talk_open:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_advance_talk()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_E]:
			_advance_talk()
			get_viewport().set_input_as_handled()
			return
	if _scripted or _in_battle:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1:
				_post_on = not _post_on
				if _post_rect != null:
					_post_rect.visible = _post_on
			KEY_2:
				_godrays_on = not _godrays_on
				for r in _godrays:
					r.visible = _godrays_on
			KEY_3:
				_apply_lighting_mode(not _bright_mode)
			KEY_4, KEY_V:
				_far_cam = not _far_cam
			KEY_C:
				_cam_yaw_deg = 0.0
				_cam_zoom = 1.0
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_zoom = clampf(_cam_zoom - 0.08, 0.78, 1.38)
			get_viewport().set_input_as_handled()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_zoom = clampf(_cam_zoom + 0.08, 0.78, 1.38)
			get_viewport().set_input_as_handled()
			return
		if not (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT):
			return
		var pt_m := _screen_to_m(mb.position)
		if not pt_m.is_finite():
			return
		_pending_interact = {}
		var hit := _pick_interactable_m(pt_m)
		if not hit.is_empty():
			_pending_interact = hit
			_kaz_walk_to(hit["stand"] * PPU)
			var sy := _surface_height_at_m(hit["stand"])
			_marker.position = Vector3(hit["stand"].x, sy + 0.03, hit["stand"].y)
			_marker.visible = true
			get_viewport().set_input_as_handled()
			return
		_kaz_walk_to(pt_m * PPU)
		_marker.position = Vector3(pt_m.x, _surface_height_at_m(pt_m) + 0.03, pt_m.y)
		_marker.visible = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_elapsed += delta
	if _shot and Engine.get_process_frames() >= 80:
		var out_name := "sewer_preview.png"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shotout="):
				out_name = arg.trim_prefix("--shotout=")
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://" + out_name))
		get_tree().quit()
		return
	if _coord != null:
		_coord.visible = not _in_battle
		var mouse_m := _screen_to_m(get_viewport().get_mouse_position())
		if mouse_m.is_finite():
			_coord.text = "%d , %d" % [roundi(mouse_m.x), roundi(mouse_m.y)]
		else:
			_coord.text = "-- , --"
	if _hint != null:
		_hint.visible = not (_talk_open or _in_battle)
	_input_enabled = not (_scripted or _in_battle or _talk_open)
	if _encounter_cooldown > 0.0:
		_encounter_cooldown = maxf(0.0, _encounter_cooldown - delta)
	if not _talk_open and not _in_battle:
		_kaz_update(delta)
		_update_mobs(delta)
	if _marker != null and not _kaz_moving:
		_marker.visible = false
	if not _pending_interact.is_empty() and not _kaz_moving:
		var item := _pending_interact
		_pending_interact = {}
		var cur_m := _kaz_px * PIXEL_SIZE
		if cur_m.distance_to(item["stand"]) < 1.85:
			_run_interactable(item)
	# 污水纹理缓慢向南流动 + 火盆微摇曳
	for wm in _water_mats:
		wm.uv1_offset.y = fmod(_elapsed * 0.14, 1.0)
	for i in _torch_lights.size():
		if is_instance_valid(_torch_lights[i]):
			var base_e := _torch_base_energies[i] * (0.92 if _bright_mode else 1.10)
			_torch_lights[i].light_energy = base_e + sin(_elapsed * 7.2 + float(i) * 1.9) * 0.14
	if _dust_particles != null and player != null:
		_dust_particles.position = player.position + Vector3(0.0, 1.8, 0.0)
	if not _in_battle:
		_apply_camera(1.0)


func _update_mobs(delta: float) -> void:
	if _shot or _scripted or _mobs.is_empty():
		return
	var kaz_m := _kaz_px * PIXEL_SIZE
	var kaz_y := player.position.y if player != null else Y_L2
	for i in _mobs.size():
		var m: Dictionary = _mobs[i]
		var node: Node3D = m["node"]
		if not is_instance_valid(node):
			continue
		if not bool(m.get("roamer", false)):
			# 精英与 BOSS 原地镇守不动，仅保留极其克制的缓慢呼吸起伏
			var spr: Node3D = m.get("spr")
			if spr != null and is_instance_valid(spr):
				spr.scale.y = 1.0 + sin(_elapsed * 2.1 + float(i) * 1.7) * 0.015
			continue
		# 普通明雷（通用魔息暗影）：在当前石台安全矩形内低开销巡逻并自动切换 4 向行走动画
		var pos_m: Vector2 = m["at"]
		var y0: float = float(m["y0"])
		var anim: AnimatedSprite3D = m["spr"]
		var wait_t: float = float(m["wait"])
		if wait_t > 0.0:
			m["wait"] = wait_t - delta
			if anim != null and anim.is_playing():
				anim.pause()
				anim.frame = 0
		else:
			var goal: Vector2 = m["goal"]
			var to: Vector2 = goal - pos_m
			var dist := to.length()
			if dist <= 0.16:
				# 到达目标点后短暂停顿，再在安全矩形内挑下一个巡逻点
				var pr: Rect2 = m["patrol_rect"]
				m["goal"] = Vector2(
					randf_range(pr.position.x, pr.end.x),
					randf_range(pr.position.y, pr.end.y)
				)
				m["wait"] = randf_range(0.75, 1.55)
			else:
				var dir := to / dist
				var step := dir * minf(1.25 * delta, dist)
				pos_m += step
				m["at"] = pos_m
				node.position = Vector3(pos_m.x, y0, pos_m.y)
				var lbl: Label3D = m["label"]
				if lbl != null and is_instance_valid(lbl):
					lbl.position = Vector3(pos_m.x, y0 + 2.05, pos_m.y)
				# 同步互动点击位置，确保点击或接近巡逻暗影都能精准命中
				var inter: Dictionary = m["interact"]
				inter["at"] = pos_m
				inter["stand"] = pos_m + Vector2(0.0, 0.85)
				inter["world"] = node.position
				var face: String = ("east" if dir.x > 0.0 else "west") if absf(dir.x) > absf(dir.y) else ("south" if dir.y > 0.0 else "north")
				if anim != null:
					if face != String(m["facing"]):
						m["facing"] = face
						anim.animation = face
					if not anim.is_playing():
						anim.play(face)
		# 玩家贴近巡逻暗影（碰雷触发普通战斗，撤退后有 2.4s 免疫保护）
		if _encounter_cooldown <= 0.0 and absf(kaz_y - y0) < 0.70 and kaz_m.distance_to(pos_m) <= 1.18:
			_kaz_path.clear()
			_kaz_moving = false
			_pending_interact = {}
			_start_sewer_battle(String(m["id"]))
		return


func _screen_to_m(screen: Vector2) -> Vector2:
	if _camera == null:
		return Vector2.INF
	var from := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector2.INF
	# 按三层海拔优先命中玩家所在平面，确保点击高台/底池精准不偏移
	var plane_y := player.position.y if player != null else Y_L2
	var heights: Array[float] = [plane_y, Y_L1, Y_L2, Y_L3]
	for try_y: float in heights:
		var t: float = (try_y - from.y) / dir.y
		if t <= 0.0:
			continue
		var hit: Vector3 = from + dir * t
		var pt := Vector2(hit.x, hit.z)
		if absf(_surface_height_at_m(pt) - try_y) < 0.65:
			return pt
	var t0 := (plane_y - from.y) / dir.y
	if t0 <= 0.0:
		return Vector2.INF
	var h0 := from + dir * t0
	return Vector2(h0.x, h0.z)


# ==============================================================================
# 8. 3D 道具构件、音频与通用几何工具
# ==============================================================================

func _build_winch_prop(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	# 石砌底座 + 双侧深木A型支架 + 横向铁卷筒 + 锻铁转轮
	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.92, 0.14, 0.54)
	plinth.mesh = pm
	plinth.material_override = _stone_trim_mat
	plinth.position = Vector3(0.0, 0.07, 0.0)
	root.add_child(plinth)
	for sx in [-0.34, 0.34]:
		var post := MeshInstance3D.new()
		var ptm := BoxMesh.new()
		ptm.size = Vector3(0.14, 0.86, 0.24)
		post.mesh = ptm
		post.material_override = _wood_dark_mat
		post.position = Vector3(sx, 0.50, 0.0)
		root.add_child(post)
	var drum := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.16
	dm.bottom_radius = 0.16
	dm.height = 0.64
	dm.radial_segments = 10
	drum.mesh = dm
	drum.material_override = _wood_deck_mat
	drum.rotation_degrees.z = 90.0
	drum.position = Vector3(0.0, 0.66, 0.0)
	root.add_child(drum)
	var wheel := Node3D.new()
	wheel.position = Vector3(0.45, 0.66, 0.04)
	root.add_child(wheel)
	for ang in [0.0, 45.0, 90.0, 135.0]:
		var spoke := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.08, 0.78, 0.08)
		spoke.mesh = sm
		spoke.material_override = _iron_mat
		spoke.rotation_degrees.x = ang
		wheel.add_child(spoke)
	var hub := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.16, 0.20, 0.20)
	hub.mesh = hm
	hub.material_override = _gold_mat
	wheel.add_child(hub)
	return wheel


func _build_wall_ladder(pos: Vector3, height_m: float) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	for sx in [-0.28, 0.28]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, height_m, 0.08)
		rail.mesh = rm
		rail.material_override = _iron_mat
		rail.position = Vector3(sx, height_m * 0.5, 0.0)
		root.add_child(rail)
	var rung_y := 0.32
	while rung_y < height_m - 0.15:
		var rung := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.60, 0.06, 0.06)
		rung.mesh = gm
		rung.material_override = _wood_deck_mat
		rung.position = Vector3(0.0, rung_y, 0.0)
		root.add_child(rung)
		rung_y += 0.36


func _build_iron_portcullis(pos: Vector3, width_m: float, height_m: float, yaw_deg: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	for ry in [0.35, height_m * 0.52, height_m - 0.25]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(width_m, 0.10, 0.12)
		bar.mesh = bm
		bar.material_override = _iron_mat
		bar.position = Vector3(0.0, ry, 0.0)
		root.add_child(bar)
	var cols := 6
	for i in cols:
		var x := -width_m * 0.45 + (width_m * 0.90) * float(i) / float(cols - 1)
		var v := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.09, height_m, 0.09)
		v.mesh = vm
		v.material_override = _iron_mat
		v.position = Vector3(x, height_m * 0.5, 0.0)
		root.add_child(v)
	return root


func _build_locked_faction_door(pos: Vector3, yaw_deg: float, tex_path: String, glow_col: Color, glow_energy: float, label: String) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	# 厚重石砌门框 + PixelLab 专属像素门面（双面贴附，略带自发光凸显纹章与封印）
	var frame_l := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.34, 2.82, 0.52)
	frame_l.mesh = fm
	frame_l.material_override = _stone_trim_mat
	frame_l.position = Vector3(-1.18, 1.41, 0.0)
	root.add_child(frame_l)
	var frame_r := frame_l.duplicate() as MeshInstance3D
	frame_r.position.x = 1.18
	root.add_child(frame_r)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(2.74, 0.38, 0.58)
	lintel.mesh = lm
	lintel.material_override = _stone_trim_mat
	lintel.position = Vector3(0.0, 2.82, 0.0)
	root.add_child(lintel)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(2.08, 2.60, 0.24)
	door.mesh = dm
	door.material_override = _iron_mat
	door.position = Vector3(0.0, 1.30, 0.0)
	root.add_child(door)
	var door_tex := _load_pixel_tex(tex_path)
	if door_tex != null:
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.04, 2.56)
		face.mesh = qm
		var dmat := StandardMaterial3D.new()
		dmat.albedo_texture = door_tex
		dmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		dmat.roughness = 0.78
		dmat.emission_enabled = true
		dmat.emission_texture = door_tex
		dmat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		dmat.emission = glow_col
		dmat.emission_energy_multiplier = glow_energy
		face.material_override = dmat
		face.position = Vector3(0.0, 1.30, 0.13)
		root.add_child(face)
	_tag3d_m(pos + Vector3(0.0, 3.05, 0.25), label, false)


func _add_brazier(pos: Vector3, col: Color, energy: float, rng: float) -> void:
	# 三段锻铁火盆：石基座 + 细腰支柱 + 上宽下窄铁火碗 + 烧红炭堆 + 4帧复古像素火焰动画
	_cylinder(0.36, 0.14, pos + Vector3(0.0, 0.07, 0.0), _stone_trim_mat, 8)
	_cylinder(0.16, 0.34, pos + Vector3(0.0, 0.30, 0.0), _iron_mat, 8)
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.38
	bm.bottom_radius = 0.20
	bm.height = 0.24
	bm.radial_segments = 8
	bowl.mesh = bm
	bowl.material_override = _iron_mat
	bowl.position = pos + Vector3(0.0, 0.56, 0.0)
	add_child(bowl)
	_cylinder(0.28, 0.10, pos + Vector3(0.0, 0.66, 0.0), _ember_mat, 7)
	# 复古 4 帧循环跳动像素火焰（支持暖琥珀/冷蓝/幽绿火盆染色）
	var flame := AnimatedSprite3D.new()
	flame.sprite_frames = _flame_frames
	flame.animation = "burn"
	flame.frame = _flame_counter % 4
	_flame_counter += 1
	flame.play("burn")
	flame.pixel_size = 0.0155
	flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flame.shaded = false
	flame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# 暖火保持原色像素，冷蓝/幽绿火盆平滑偏色染色
	var is_warm := col.r >= 0.9 and col.g <= 0.85
	flame.modulate = Color(1.0, 1.0, 1.0, 0.96) if is_warm else Color(col.r * 1.15, col.g * 1.15, col.b * 1.15, 0.96)
	flame.position = pos + Vector3(0.0, 1.02, 0.0)
	add_child(flame)
	# 克制的底部柔光晕，烘托火盆铁沿反光
	var halo := MeshInstance3D.new()
	var hm := QuadMesh.new()
	hm.size = Vector2(0.84, 0.84)
	halo.mesh = hm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_texture = _get_soft_glow_tex()
	fmat.albedo_color = Color(col.r, col.g, col.b, 0.34)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo.material_override = fmat
	halo.position = pos + Vector3(0.0, 0.96, 0.0)
	add_child(halo)
	_add_light_tracked(pos + Vector3(0.0, 1.10, 0.0), col, energy, rng)


func _add_black_candle(pos: Vector3) -> void:
	var wax := _color_mat(Color(0.14, 0.10, 0.18), 0.86)
	_cylinder(0.08, 0.36, pos + Vector3(0.0, 0.18, 0.0), wax, 6)
	var flame := AnimatedSprite3D.new()
	flame.sprite_frames = _flame_frames
	flame.animation = "burn"
	flame.frame = _flame_counter % 4
	_flame_counter += 1
	flame.play("burn")
	flame.pixel_size = 0.0072
	flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	flame.shaded = false
	flame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	flame.modulate = Color(0.38, 0.16, 1.0, 0.96)
	flame.position = pos + Vector3(0.0, 0.50, 0.0)
	add_child(flame)
	var glow := MeshInstance3D.new()
	var gm := QuadMesh.new()
	gm.size = Vector2(0.46, 0.46)
	glow.mesh = gm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_texture = _get_soft_glow_tex()
	gmat.albedo_color = Color(0.68, 0.24, 1.0, 0.55)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	glow.material_override = gmat
	glow.position = pos + Vector3(0.0, 0.50, 0.0)
	add_child(glow)


func _plant_3d_crate_m(pos: Vector3, sz: float, yaw_deg: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz, sz * 0.92, sz)
	mi.mesh = bm
	mi.material_override = _wood_deck_mat
	mi.position = Vector3(0.0, sz * 0.46, 0.0)
	root.add_child(mi)
	# 上下加固木框，做出真 3D 走私货箱层次
	for fy in [0.06, sz * 0.86]:
		var frame := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(sz + 0.05, 0.09, sz + 0.05)
		frame.mesh = fm
		frame.material_override = _wood_dark_mat
		frame.position = Vector3(0.0, fy, 0.0)
		root.add_child(frame)


func _plant_3d_barrel_m(pos: Vector3, rad: float, h: float) -> void:
	_cylinder(rad, h, pos + Vector3(0.0, h * 0.5, 0.0), _barrel_mat, 10)
	_cylinder(rad * 1.05, 0.06, pos + Vector3(0.0, h * 0.26, 0.0), _iron_mat, 10)
	_cylinder(rad * 1.05, 0.06, pos + Vector3(0.0, h * 0.74, 0.0), _iron_mat, 10)


func _add_light_tracked(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.35
	l.shadow_enabled = false
	add_child(l)
	_torch_lights.append(l)
	_torch_base_energies.append(energy)
	return l


func _tag3d_m(pos: Vector3, text: String, dim: bool) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 15 if dim else 20
	l.pixel_size = 0.011
	l.outline_size = 7
	l.outline_modulate = Color(0.03, 0.04, 0.05, 0.95)
	l.modulate = Color(0.76, 0.80, 0.82) if dim else Color(0.96, 0.92, 0.80)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 12
	l.position = pos
	add_child(l)
	_map_labels.append(l)
	return l


func _box_m(rect_m: Rect2, height_m: float, mat: Material, y0 := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(rect_m.size.x, height_m, rect_m.size.y)
	mi.mesh = bm
	mi.material_override = mat
	var c := rect_m.get_center()
	mi.position = Vector3(c.x, y0 + height_m * 0.5, c.y)
	add_child(mi)
	return mi


func _plane(size: Vector2, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _cylinder(rad: float, h: float, pos: Vector3, mat: Material, segs := 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rad
	cm.bottom_radius = rad
	cm.height = h
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _triplanar_mat(tex: Texture2D, scale_v: float, tint: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(scale_v, scale_v, scale_v)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	return m


func _flat_tex_mat(tex: Texture2D, col: Color, rough := 0.80) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = col
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	return m


func _color_mat(col: Color, rough := 0.90) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _load_pixel_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path) as Texture2D
		if res != null:
			return res
	var abs_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _actor_offset(tex: Texture2D) -> Vector2:
	var w := tex.get_width()
	var h := tex.get_height()
	var img := tex.get_image()
	var foot := h - 1
	if img != null:
		for y in range(h - 1, -1, -1):
			var has := false
			for x in w:
				if img.get_pixel(x, y).a > 0.15:
					has = true
					break
			if has:
				foot = y
				break
	return Vector2(-float(w) * 0.5, float(foot - (h - 1)))


func _make_blob_shadow(diameter: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter, diameter * 0.72)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _get_soft_glow_tex()
	m.albedo_color = Color(0.0, 0.0, 0.0, 0.42)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = m
	mi.position = Vector3(0.0, 0.018, 0.0)
	return mi


func _get_soft_glow_tex() -> Texture2D:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	var sz := 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half := float(sz - 1) * 0.5
	for y in sz:
		for x in sz:
			var dx := (float(x) - half) / half
			var dy := (float(y) - half) / half
			var a := clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a * a))
	_soft_glow_tex = ImageTexture.create_from_image(img)
	return _soft_glow_tex


func _make_water_pixel_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var wave := sin(float(x) * 0.42 + float(y) * 0.25) * 0.5 + cos(float(y) * 0.65) * 0.5
			var v := 0.72 + wave * 0.18
			if ((x + y * 3) % 19) == 0 and wave > 0.35:
				v = 1.0
			img.set_pixel(x, y, Color(v * 0.85, v, v * 0.92, 1.0))
	return ImageTexture.create_from_image(img)


func _build_bgm() -> void:
	_sewer_bgm = _make_bgm(SEWER_BGM, -12.0)
	_battle_bgm = _make_bgm(SEWER_BATTLE_BGM, -10.0)
	_boss_bgm = _make_bgm(SEWER_BOSS_BGM, -9.0)
	_sewer_bgm.play()


func _switch_bgm(mode: String) -> void:
	if _sewer_bgm == null or _battle_bgm == null or _boss_bgm == null:
		return
	if mode == "battle":
		_sewer_bgm.stream_paused = true
		_boss_bgm.stop()
		_battle_bgm.play()
	elif mode == "boss":
		_sewer_bgm.stream_paused = true
		_battle_bgm.stop()
		_boss_bgm.play()
	else:
		_battle_bgm.stop()
		_boss_bgm.stop()
		_sewer_bgm.stream_paused = false


func _make_bgm(path: String, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	var stream: AudioStream = null
	if ResourceLoader.exists(path):
		stream = load(path) as AudioStream
	if stream == null:
		# 兜底直接从磁盘加载 MP3，未重新打开编辑器 .import 也能正常发声
		var abs_path := ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var mp3 := AudioStreamMP3.new()
			mp3.data = FileAccess.get_file_as_bytes(abs_path)
			stream = mp3
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	audio.stream = stream
	audio.volume_db = volume
	add_child(audio)
	return audio
