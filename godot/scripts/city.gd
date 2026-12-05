extends Node3D

# 2.5D HD-2D「洛城」城区（Node3D 立体街区 + 地面烘焙图 + 立面建筑 + 真光影 + 统一后期）。
# 沿用 1 米 = 48 像素：所有逻辑坐标仍是城区像素 px（与原 2D 版一致，剧情站位、门口、格子碰撞不变），
# 显示与镜头统一换算为米制：world = px / 48。
# 操作：左键点地 / WASD 移动，点门口进入，[1] 后期，[4]/[V] 近景/高俯视。

const PPU := 48.0
const PIXEL_SIZE := 1.0 / PPU
const ACTOR_SCALE := 1.33
const KAZ_SPEED := 190.0
const KAZ_STRIDE := 16.0
const FRAME_COUNT := 8
const DIRS: Array[String] = [
	"east", "south-east", "south", "south-west",
	"west", "north-west", "north", "north-east",
]
const POST_SHADER := preload("res://shaders/hd2d_post.gdshader")
const GODRAY_SHADER := preload("res://shaders/hd2d_godray.gdshader")
const MAP_W := 1400.0
const MAP_H := 1920.0
const MAP_SCENE := "res://scenes/prologue.tscn"
const CITY_BGM := "res://assets/bgm/Cobblestones_at_Sunrise.mp3"
const BATTLE_BGM := "res://assets/bgm/Steel_Under_Lantern_Light.mp3"
const SPAWN := Vector2(660.0, 160.0)
const WALL_Y := 1500.0
const WALL_H := 2.2
# 北门出城。南边是上城区和宫殿，目前进不去。
const EXIT := Rect2(480.0, 0.0, 320.0, 100.0)
const MAIN_ST := Rect2(560.0, 0.0, 200.0, 1510.0)
# 北横街不再穿小巷：西段改成小巷本身，横街只从主路往东。
const NORTH_ST := Rect2(560.0, 400.0, 800.0, 140.0)
const PLAZA := Rect2(360.0, 720.0, 540.0, 420.0)
const CROSS := Rect2(180.0, 1240.0, 1060.0, 120.0)
# 小巷：东口通主路；西尽头井口进下水道井道；巷南到广场仍放空。
const ALLEY := Rect2(40.0, 380.0, 520.0, 150.0)
const ALLEY_PATH := Rect2(40.0, 380.0, 520.0, 150.0)
const ALLEY_MOUTH := Rect2(480.0, 380.0, 160.0, 150.0)
# 可行走区域与地面路缘一致；基地门口、工会门口和巷口均有完整连接。
const WALKABLE: Array[Rect2] = [
	MAIN_ST, NORTH_ST, CROSS, PLAZA, ALLEY_PATH,
	Rect2(800.0, 710.0, 380.0, 90.0),
	Rect2(80.0, 1180.0, 280.0, 180.0),
]
const GUILD := Rect2(900.0, 1060.0, 380.0, 180.0)
const BASE := Rect2(0.0, 1060.0, 320.0, 180.0)
# 小巷西尽头井口（热区／立绘），不再用大块下水道立面。
const WELL := Rect2(56.0, 412.0, 72.0, 72.0)
const WEAPON := Rect2(860.0, 560.0, 300.0, 150.0)
const BLACK := Rect2(860.0, 220.0, 320.0, 180.0)
const CAMPFIRE := Vector2(630.0, 985.0)
const GATE := Rect2(560.0, 1456.0, 160.0, 48.0)
# 广场核心设施（对齐 lower_city_npc_layout_v5：悬赏公告板、杂货摊、鱼摊）
const NOTICE_BOARD := Rect2(506.0, 728.0, 88.0, 26.0)
const GROCERY_STALL := Rect2(386.0, 774.0, 94.0, 68.0)
const FISH_STALL := Rect2(746.0, 998.0, 98.0, 68.0)
# 城镇常驻 NPC 配置（id、名称、贴图、坐标、碰撞半径、互动站位偏移）
const TOWN_NPC_SPECS: Array = [
	{
		"id": "gate_guard_l", "name": "金狮守卫", "tex": "res://assets/goldenlion/guard-armed-south.png",
		"at": Vector2(548.0, 1368.0), "stand": Vector2(592.0, 1368.0), "scale": 1.33,
	},
	{
		"id": "gate_guard_r", "name": "金狮守卫", "tex": "res://assets/goldenlion/guard-armed-south.png",
		"at": Vector2(732.0, 1368.0), "stand": Vector2(688.0, 1368.0), "scale": 1.33,
	},
	{
		"id": "north_guard", "name": "北门哨兵·赫德", "tex": "res://assets/goldenlion/guard-south.png",
		"at": Vector2(728.0, 212.0), "stand": Vector2(682.0, 224.0), "scale": 1.33,
	},
	{
		"id": "fishbuyer", "name": "鱼贩·老巴克", "tex": "res://assets/fishbuyer/south.png",
		"at": Vector2(716.0, 1052.0), "stand": Vector2(682.0, 1072.0), "scale": 1.24,
	},
	{
		"id": "lion_merc", "name": "金狮佣兵·奥斯", "tex": "res://assets/goldenlion/south.png",
		"at": Vector2(886.0, 1286.0), "stand": Vector2(842.0, 1304.0), "scale": 1.30,
	},
	{
		"id": "raven_scout", "name": "黑市放风人", "tex": "res://assets/nightraven/south.png",
		"at": Vector2(1078.0, 428.0), "stand": Vector2(1042.0, 474.0), "scale": 1.28,
	},
]
# 小巷相遇：就在这段空路上。先退到能看清的位置，再贴到伊兰右侧并肩朝北。
const ALLEY_LOOK := Vector2(430.0, 492.0)
const ALLEY_STAND := Vector2(366.0, 478.0)
const ALLEY_ELAN := Vector2(318.0, 470.0)
const ALLEY_COATS: Array[Vector2] = [
	Vector2(268.0, 420.0),
	Vector2(318.0, 408.0),
	Vector2(368.0, 420.0),
]
const HOUSES: Array[Rect2] = [
	Rect2(380.0, 240.0, 160.0, 140.0),
	Rect2(1220.0, 240.0, 140.0, 140.0),
	# 巷南到广场之间放空，不放民居。
	Rect2(160.0, 860.0, 180.0, 160.0),
	Rect2(920.0, 860.0, 220.0, 160.0),
	Rect2(1140.0, 880.0, 140.0, 140.0),
	Rect2(300.0, 1390.0, 160.0, 90.0),
	Rect2(900.0, 1390.0, 220.0, 90.0),
	Rect2(1140.0, 1390.0, 160.0, 90.0),
]
# 建筑 → Winlu 外景包离线拼装（屋顶+墙面+门窗，正面朝南）
const BUILDINGS: Array = [
	{"rect": Rect2(900.0, 1060.0, 380.0, 180.0), "tex": "winlu/guild"},
	{"rect": Rect2(0.0, 1060.0, 320.0, 180.0), "tex": "winlu/base"},
	{"rect": WEAPON, "tex": "winlu/weapon"},
	{"rect": Rect2(860.0, 220.0, 320.0, 180.0), "tex": "winlu/black"},
]
const HOUSE_TEXS: Array[String] = [
	"winlu/house-a", "winlu/house-b", "winlu/house-c",
	"winlu/house-d", "winlu/house-e", "winlu/house-f",
]
# 道具：tex + 脚底位置 + 目标宽度 + 碰撞半径（已错开公告板、杂货摊、鱼摊与长椅，零穿模）
const PROPS: Array = [
	{"tex": "winlu/sacks", "at": Vector2(582.0, 954.0), "w": 46.0, "br": 10.0},
	{"tex": "winlu/barrel", "at": Vector2(692.0, 962.0), "w": 36.0, "br": 9.0},
	{"tex": "winlu/lamp", "at": Vector2(364.0, 868.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(860.0, 800.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(415.0, 1120.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(860.0, 1120.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(545.0, 300.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(768.0, 260.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(620.0, 470.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(1200.0, 470.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(250.0, 1300.0), "w": 26.0, "br": 0.0},
	{"tex": "winlu/lamp", "at": Vector2(1160.0, 1300.0), "w": 26.0, "br": 0.0},
	# 城内角落生活物件
	{"tex": "winlu/target", "at": Vector2(345.0, 1245.0), "w": 36.0, "br": 8.0},
	{"tex": "winlu/hay", "at": Vector2(70.0, 1260.0), "w": 76.0, "br": 12.0},
	{"tex": "winlu/barrel", "at": Vector2(1130.0, 425.0), "w": 38.0, "br": 9.0},
	{"tex": "winlu/crate", "at": Vector2(1172.0, 434.0), "w": 36.0, "br": 9.0},
	{"tex": "winlu/weapon-rack", "at": Vector2(930.0, 750.0), "w": 110.0, "br": 12.0},
]

# 主角（卡兹）根节点：坐标由 px 换算，子节点为行走精灵与接触影
var player: Node3D
var _kaz_px := Vector2.ZERO
var _kaz_target := Vector2.ZERO
var _kaz_moving := false
var _kaz_frozen := false
var _kaz_hold := false
var _kaz_facing := "south"
var _kaz_path: Array[Vector2i] = []
var _kaz_path_i := 0
var _kaz_carry := 0.0
var _kaz_frame := 0
var _kaz_walk: AnimatedSprite3D
var _kaz_bounds := Rect2(24.0, 24.0, MAP_W - 48.0, WALL_Y - 30.0)
var _grid: WalkGrid
var _input_enabled := true

var _camera: Camera3D
var _env: WorldEnvironment
var _sky_mat: ProceduralSkyMaterial
var _sun: DirectionalLight3D
var _post_rect: ColorRect
var _post_mat: ShaderMaterial
var _post_on := true
var _godrays_on := true
var _mood_idx := 0 # 0=黄昏暖金（默认八方旅人风） 1=晨雾暖阳 2=蓝调夜色
var _far_cam := false
var _cam_yaw_deg := 0.0
var _cam_zoom := 1.0
var _godrays: Array[Node3D] = []
var _lamp_lights: Array[OmniLight3D] = []
var _lamp_halo_mat: StandardMaterial3D
var _lamp_pool_mat: StandardMaterial3D
var _soft_glow_tex: Texture2D
var _dust_particles: CPUParticles3D
var _campfire_base_energy := 1.45
var _campfire_spr: AnimatedSprite3D
var _campfire_light: OmniLight3D
var _marker: MeshInstance3D
var _toast: Label
var _toast_tw: Tween
var _quest: Label
var _hint: Label
var _coord: Label
var _occluders: Array[Dictionary] = []
var _wood_wall_tex: Texture2D
var _plaster_wall_tex: Texture2D
var _font: Font
var _talk_bubble: UiFeedback.TalkBubble
var _talk: CanvasLayer
var _talk_open := false
var _talk_next: Callable = Callable()
var _battle: CanvasLayer
var _heard := false
var _alley_done := false
var _scripted := false
var _in_battle := false
var _battle_hidden: Array[Dictionary] = []
var _map_labels: Array = []
var _guild_said := false
var _base_said := false
var _sewer_said := false
var _leaving := false
var _shot := false
var _pending_kind := ""
var _pending_door := Vector2.ZERO
var _pending_interact: Dictionary = {}
var _town_npcs: Array[Dictionary] = []
var _interactables: Array[Dictionary] = []
var _speaker_pos_map: Dictionary = {}
var _crate_wood_mat: StandardMaterial3D
var _crate_trim_mat: StandardMaterial3D
var _barrel_side_mat: StandardMaterial3D
var _barrel_top_mat: StandardMaterial3D
var _iron_band_mat: StandardMaterial3D
var _city_bgm: AudioStreamPlayer
var _battle_bgm: AudioStreamPlayer
var _coat_nodes: Array = []
var _elan_node: Node3D = null
var _alley_poses: Dictionary = {}
var _walk_wait := false
var _walk_then: Callable = Callable()
var _walk_retries := 0
var _elapsed := 0.0


## 脚底对齐偏移：找到最低一行不透明像素，让它落在节点原点（地面）。Sprite3D 与 AnimatedSprite3D 通用。
static func actor_offset(tex: Texture2D) -> Vector2:
	if tex == null:
		return Vector2.ZERO
	var img := tex.get_image()
	var w := img.get_width()
	var h := img.get_height()
	var foot := 0
	for y in range(h - 1, -1, -1):
		var found := false
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				found = true
				break
		if found:
			foot = y
			break
	return Vector2(-float(w) * 0.5, -float(h - 1 - foot))


## 脚底软接触影（配合真实方向光投影，消除纸片漂浮感）。
static func make_blob_shadow(diameter: float) -> MeshInstance3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 32:
		for x in 32:
			var nx := (float(x) - 15.5) / 15.5
			var ny := (float(y) - 15.5) / 15.5
			var r2 := nx * nx + ny * ny
			if r2 < 1.0:
				img.set_pixel(x, y, Color(0.03, 0.02, 0.04, pow(1.0 - r2, 1.6) * 0.42))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter * 1.15, diameter * 0.72)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.015, 0.0)
	return mi


func _ready() -> void:
	_shot = OS.get_cmdline_user_args().has("--screenshot")
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_build_environment()
	_build_ground()
	_build_walls_and_gate()
	_build_north_gate_and_backdrop()
	_build_alley()
	_build_well()
	_build_buildings()
	_dress_major_buildings()
	_build_props()
	_build_plaza_landmarks()
	_build_courtyard_details()
	_build_campfire()
	_build_godrays()
	_build_dust_particles()
	_build_bgm()
	_build_marker()
	_build_player()
	_plant_alley_standoff()
	_build_town_npcs()
	_build_camera()
	_build_post_fx()
	_apply_mood(_mood_idx)
	_build_hud()
	_build_talk()
	_battle = preload("res://scripts/battle.gd").new()
	add_child(_battle)
	var menu := preload("res://scripts/game_menu.gd").new()
	add_child(menu)
	menu.call("bind_battle", _battle)
	_refresh_quest()
	if _shot:
		var shot_at := Vector2(640.0, 1060.0)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shotat="):
				var parts := arg.trim_prefix("--shotat=").split(",")
				if parts.size() == 2:
					shot_at = Vector2(parts[0].to_float(), parts[1].to_float())
			elif arg == "--shotfar":
				_far_cam = true
			elif arg.begins_with("--shotmood="):
				_mood_idx = clampi(arg.trim_prefix("--shotmood=").to_int(), 0, 2)
				_apply_mood(_mood_idx)
		_kaz_teleport(shot_at)
		_apply_camera(1.0)
	# 大地图进城时黑幕挂在根节点上，场景建完必须揭开，否则正常游玩会一直黑屏。
	call_deferred("_drop_cover")


func _drop_cover() -> void:
	var held := get_tree().root.get_node_or_null("SceneCover")
	if held != null:
		held.queue_free()


# ==============================================================================
# 1. 环境与光照（《八方旅人》HD-2D 冷暖光比 + 雾气 + 丁达尔光柱 + 三档昼夜预设）
# ==============================================================================

func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.ground_horizon_color = Color(0.28, 0.25, 0.30)
	_sky_mat.ground_bottom_color = Color(0.12, 0.12, 0.16)
	sky.sky_material = _sky_mat
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.96
	e.fog_enabled = true
	_env.environment = e
	add_child(_env)

	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.6
	add_child(_sun)


func _apply_mood(idx: int) -> void:
	# 三档 HD-2D 氛围预设：0=黄昏暖金（默认经典八方旅人）、1=晨雾暖阳、2=蓝调夜色
	_mood_idx = posmod(idx, 3)
	var e := _env.environment
	var lamp_e := 1.15
	var lamp_r := 6.0
	var halo_a := 0.52
	var pool_a := 0.28
	var win_e := 0.82
	var ray_col := Color(1.0, 0.84, 0.50, 0.13)
	var dust_col := Color(1.0, 0.88, 0.62, 0.55)
	if _mood_idx == 0:
		# 0. 黄昏暖金：冷蓝紫深影 × 低斜琥珀夕阳 × 暖光窗与街灯
		_sky_mat.sky_top_color = Color(0.14, 0.22, 0.42)
		_sky_mat.sky_horizon_color = Color(0.86, 0.58, 0.40)
		e.ambient_light_color = Color(0.17, 0.21, 0.36)
		e.ambient_light_energy = 0.38
		e.fog_light_color = Color(0.36, 0.32, 0.40)
		e.fog_density = 0.013
		e.tonemap_exposure = 0.96
		_sun.light_color = Color(1.0, 0.72, 0.42)
		_sun.light_energy = 0.92
		_sun.rotation_degrees = Vector3(-31.0, 38.0, 0.0)
		_campfire_base_energy = 1.45
		lamp_e = 1.25
		lamp_r = 6.2
		halo_a = 0.58
		pool_a = 0.30
		win_e = 0.85
		ray_col = Color(1.0, 0.80, 0.46, 0.13)
		dust_col = Color(1.0, 0.86, 0.56, 0.55)
		if _post_mat != null:
			_post_mat.set_shader_parameter("focus_center", 0.54)
			_post_mat.set_shader_parameter("focus_band", 0.17)
			_post_mat.set_shader_parameter("top_blur", 3.4)
			_post_mat.set_shader_parameter("bottom_blur", 4.2)
			_post_mat.set_shader_parameter("bloom_threshold", 0.68)
			_post_mat.set_shader_parameter("bloom_strength", 0.36)
			_post_mat.set_shader_parameter("vignette_strength", 0.36)
			_post_mat.set_shader_parameter("warmth", 0.11)
			_post_mat.set_shader_parameter("shadow_blue", 0.11)
			_post_mat.set_shader_parameter("color_contrast", 1.12)
	elif _mood_idx == 1:
		# 1. 晨雾暖阳：清透微冷晨雾 × 柔和斜阳
		_sky_mat.sky_top_color = Color(0.20, 0.38, 0.60)
		_sky_mat.sky_horizon_color = Color(0.76, 0.80, 0.72)
		e.ambient_light_color = Color(0.20, 0.28, 0.38)
		e.ambient_light_energy = 0.44
		e.fog_light_color = Color(0.48, 0.56, 0.58)
		e.fog_density = 0.012
		e.tonemap_exposure = 0.96
		_sun.light_color = Color(1.0, 0.86, 0.62)
		_sun.light_energy = 0.88
		_sun.rotation_degrees = Vector3(-34.0, 32.0, 0.0)
		_campfire_base_energy = 1.15
		lamp_e = 0.65
		lamp_r = 4.6
		halo_a = 0.30
		pool_a = 0.14
		win_e = 0.42
		ray_col = Color(1.0, 0.92, 0.66, 0.12)
		dust_col = Color(1.0, 0.96, 0.78, 0.45)
		if _post_mat != null:
			_post_mat.set_shader_parameter("focus_center", 0.54)
			_post_mat.set_shader_parameter("focus_band", 0.18)
			_post_mat.set_shader_parameter("top_blur", 3.2)
			_post_mat.set_shader_parameter("bottom_blur", 4.0)
			_post_mat.set_shader_parameter("bloom_threshold", 0.75)
			_post_mat.set_shader_parameter("bloom_strength", 0.24)
			_post_mat.set_shader_parameter("vignette_strength", 0.30)
			_post_mat.set_shader_parameter("warmth", 0.06)
			_post_mat.set_shader_parameter("shadow_blue", 0.08)
			_post_mat.set_shader_parameter("color_contrast", 1.09)
	else:
		# 2. 蓝调夜色：深蓝月幕 × 炽暖路灯、窗户与篝火
		_sky_mat.sky_top_color = Color(0.05, 0.08, 0.18)
		_sky_mat.sky_horizon_color = Color(0.14, 0.20, 0.34)
		e.ambient_light_color = Color(0.11, 0.16, 0.32)
		e.ambient_light_energy = 0.36
		e.fog_light_color = Color(0.10, 0.14, 0.26)
		e.fog_density = 0.019
		e.tonemap_exposure = 0.98
		_sun.light_color = Color(0.46, 0.64, 1.0)
		_sun.light_energy = 0.44
		_sun.rotation_degrees = Vector3(-38.0, -26.0, 0.0)
		_campfire_base_energy = 1.90
		lamp_e = 1.85
		lamp_r = 7.4
		halo_a = 0.84
		pool_a = 0.44
		win_e = 1.55
		ray_col = Color(0.46, 0.66, 1.0, 0.09)
		dust_col = Color(1.0, 0.84, 0.48, 0.70)
		if _post_mat != null:
			_post_mat.set_shader_parameter("focus_center", 0.54)
			_post_mat.set_shader_parameter("focus_band", 0.17)
			_post_mat.set_shader_parameter("top_blur", 3.5)
			_post_mat.set_shader_parameter("bottom_blur", 4.3)
			_post_mat.set_shader_parameter("bloom_threshold", 0.60)
			_post_mat.set_shader_parameter("bloom_strength", 0.46)
			_post_mat.set_shader_parameter("vignette_strength", 0.40)
			_post_mat.set_shader_parameter("warmth", 0.05)
			_post_mat.set_shader_parameter("shadow_blue", 0.14)
			_post_mat.set_shader_parameter("color_contrast", 1.14)

	# 联动路灯点光源、共享光晕/光池、建筑亮窗、丁达尔光柱与浮尘
	for l in _lamp_lights:
		l.light_energy = lamp_e
		l.omni_range = lamp_r
	if _lamp_halo_mat != null:
		_lamp_halo_mat.albedo_color = Color(1.0, 0.78, 0.40, halo_a)
	if _lamp_pool_mat != null:
		_lamp_pool_mat.albedo_color = Color(1.0, 0.72, 0.34, pool_a)
	for entry in _occluders:
		var gmat := entry["glow_mat"] as StandardMaterial3D
		if gmat != null:
			entry["glow_energy"] = win_e
			gmat.emission_energy_multiplier = win_e * float(entry["alpha"])
	for r in _godrays:
		for child in r.get_children():
			var mi := child as MeshInstance3D
			if mi != null and mi.material_override is ShaderMaterial:
				var sm := mi.material_override as ShaderMaterial
				var c := ray_col
				if absf(mi.rotation_degrees.y) > 1.0:
					c.a *= 0.55
				sm.set_shader_parameter("ray_color", c)
	if _dust_particles != null and _dust_particles.mesh != null:
		var dmat := _dust_particles.mesh.surface_get_material(0) as StandardMaterial3D
		if dmat != null:
			dmat.albedo_color = dust_col


func _build_godrays() -> void:
	# 城内 5 束柔和斜射丁达尔阳光柱（小巷口、广场、工会门口、家门口、北主街）
	var specs := [
		{"at": Vector2(510.0, 455.0), "size": Vector2(2.6, 8.8), "alpha": 0.13},
		{"at": Vector2(640.0, 860.0), "size": Vector2(3.2, 9.6), "alpha": 0.14},
		{"at": Vector2(1060.0, 1270.0), "size": Vector2(2.8, 9.0), "alpha": 0.12},
		{"at": Vector2(210.0, 1270.0), "size": Vector2(2.8, 9.0), "alpha": 0.12},
		{"at": Vector2(660.0, 240.0), "size": Vector2(3.0, 9.2), "alpha": 0.12},
	]
	for spec in specs:
		var root := Node3D.new()
		var p := _w(spec["at"] as Vector2)
		root.position = Vector3(p.x, 3.8, p.z)
		root.rotation_degrees = Vector3(-14.0, 16.0, -26.0)
		var sz := spec["size"] as Vector2
		var base_a := float(spec["alpha"])
		var y_rots: Array[float] = [0.0, 32.0]
		for ry in y_rots:
			var quad := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = sz
			quad.mesh = qm
			var sm := ShaderMaterial.new()
			sm.shader = GODRAY_SHADER
			sm.set_shader_parameter("ray_color", Color(1.0, 0.80, 0.46, base_a if ry == 0.0 else base_a * 0.55))
			quad.material_override = sm
			quad.rotation_degrees.y = ry
			root.add_child(quad)
		add_child(root)
		_godrays.append(root)


func _build_dust_particles() -> void:
	# 空气浮尘光点（程序径向柔圆贴图，跟随主角区域缓慢飘浮，赋予画面空气与温度）
	_dust_particles = CPUParticles3D.new()
	_dust_particles.amount = 34
	_dust_particles.lifetime = 5.5
	_dust_particles.preprocess = 3.0
	_dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust_particles.emission_box_extents = Vector3(7.0, 2.2, 6.0)
	_dust_particles.direction = Vector3(0.35, 0.25, 0.15)
	_dust_particles.spread = 45.0
	_dust_particles.gravity = Vector3(0.0, 0.02, 0.0)
	_dust_particles.initial_velocity_min = 0.08
	_dust_particles.initial_velocity_max = 0.22
	_dust_particles.scale_amount_min = 0.6
	_dust_particles.scale_amount_max = 1.35
	var qm := QuadMesh.new()
	qm.size = Vector2(0.065, 0.065)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_soft_glow_tex()
	mat.albedo_color = Color(1.0, 0.86, 0.56, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.surface_set_material(0, mat)
	_dust_particles.mesh = qm
	add_child(_dust_particles)


func _get_soft_glow_tex() -> Texture2D:
	if _soft_glow_tex != null:
		return _soft_glow_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var nx := (float(x) - 15.5) / 15.5
			var ny := (float(y) - 15.5) / 15.5
			var d := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a * (0.4 + 0.6 * a)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	_soft_glow_tex = ImageTexture.create_from_image(img)
	return _soft_glow_tex


# ==============================================================================
# 2. 地面、城墙、城门与小巷
# ==============================================================================

func _build_ground() -> void:
	# 地面整图已离线烘焙（街道/广场/小巷分区），直接铺成一张像素贴图平面
	var tex := load("res://assets/city/ground.png") as Texture2D
	var size := Vector2(float(tex.get_width()) * PIXEL_SIZE, float(tex.get_height()) * PIXEL_SIZE)
	_plane(size, Vector3(size.x * 0.5, 0.0, size.y * 0.5), _tex_mat(tex, 0.95))
	# 南墙以外的上城区：压暗，明确「目前进不去」
	var beyond := Vector2(MAP_W * PIXEL_SIZE, (MAP_H - WALL_Y) * PIXEL_SIZE)
	_plane(beyond, Vector3(MAP_W * PIXEL_SIZE * 0.5, 0.01, (WALL_Y + MAP_H) * 0.5 * PIXEL_SIZE), _color_mat(Color(0.30, 0.29, 0.31)))


func _build_walls_and_gate() -> void:
	# 南城墙：三平面青石墙 + 石踢脚线 + 浅灰压顶 + 城墙垛口（merlons）
	var wall_tex := load("res://assets/city/alley-wall.png") as Texture2D
	var stone := _triplanar_mat(wall_tex, 2.0, Color(0.74, 0.72, 0.74), 0.94)
	var coping := _triplanar_mat(wall_tex, 1.4, Color(0.88, 0.86, 0.83), 0.90)
	var plinth := _triplanar_mat(wall_tex, 1.5, Color(0.46, 0.44, 0.46), 0.96)
	var wall_h := 2.65
	var west_seg := Rect2(0.0, WALL_Y, GATE.position.x, 42.0)
	var east_seg := Rect2(GATE.end.x, WALL_Y, MAP_W - GATE.end.x, 42.0)
	var segs: Array[Rect2] = [west_seg, east_seg]
	for seg in segs:
		var seg_stone := stone.duplicate() as StandardMaterial3D
		var seg_cap := coping.duplicate() as StandardMaterial3D
		var seg_base := plinth.duplicate() as StandardMaterial3D
		_build_dressed_wall(seg, wall_h, seg_stone, seg_cap, seg_base, 260.0, [])
		# 顶部中世纪城垛
		var x0: float = seg.position.x + 18.0
		while x0 + 36.0 < seg.end.x - 12.0:
			_solid_box(Rect2(x0, seg.position.y + 4.0, 34.0, 20.0), 0.48, seg_cap, wall_h + 0.14)
			x0 += 68.0
		_register_occluder(seg, wall_h + 0.7, [seg_stone, seg_cap, seg_base], 0.24)
	# 城门门楼：左右石门墩 + 石门楣 + 铁箍双开木门（靠近城门时整体平滑淡隐不挡主角）
	var gate_cap := coping.duplicate() as StandardMaterial3D
	var pillar_w := 28.0
	_solid_box(Rect2(GATE.position.x - pillar_w * 0.5, WALL_Y - 8.0, pillar_w, 58.0), wall_h + 0.75, gate_cap)
	_solid_box(Rect2(GATE.end.x - pillar_w * 0.5, WALL_Y - 8.0, pillar_w, 58.0), wall_h + 0.75, gate_cap)
	_solid_box(Rect2(GATE.position.x - 16.0, WALL_Y - 6.0, GATE.size.x + 32.0, 54.0), 0.55, gate_cap, wall_h + 0.22)
	var gate_wood := _triplanar_mat(_get_wood_wall_tex(), 1.3, Color(0.58, 0.44, 0.32), 0.88)
	var iron := _color_mat(Color(0.20, 0.21, 0.23), 0.58)
	_solid_box(Rect2(GATE.position.x + 6.0, WALL_Y + 6.0, GATE.size.x - 12.0, 30.0), 2.35, gate_wood)
	# 双扇门缝与横铁箍
	_solid_box(Rect2(GATE.get_center().x - 2.0, WALL_Y + 4.0, 4.0, 34.0), 2.35, iron)
	for bar_y in [0.55, 1.35, 1.98]:
		_solid_box(Rect2(GATE.position.x + 8.0, WALL_Y + 4.0, GATE.size.x - 16.0, 34.0), 0.10, iron, bar_y)
	_register_occluder(Rect2(GATE.position.x - 16.0, WALL_Y - 8.0, GATE.size.x + 32.0, 58.0), wall_h + 0.9, [gate_cap, gate_wood, iron], 0.24)
	# 城门两侧暖灯与金狮团旗帜
	var banner_gold := _color_mat(Color(0.76, 0.58, 0.22), 0.85)
	var banner_blue := _color_mat(Color(0.18, 0.26, 0.44), 0.88)
	for sx in [-1.0, 1.0]:
		var px := GATE.position.x - 12.0 if sx < 0.0 else GATE.end.x + 12.0
		_plant_wall_banner(Vector2(px, WALL_Y - 11.0), 2.15, banner_blue, banner_gold)
		_add_bracket_lantern(Vector2(px, WALL_Y - 12.0), 2.38, true)
	_tag3d(Vector2(GATE.get_center().x, WALL_Y + 20.0), "上城区城门（戒严）", false, 3.65)
	_build_upper_city_silhouette(wall_tex)


func _build_upper_city_silhouette(wall_tex: Texture2D) -> void:
	# 南城墙外（上城区不可达区域）：只铺贴地宽石阶大道与矮栏，把高塔剪影放远到 y>=1980 避开南横街相机走廊
	var road_mat := _triplanar_mat(wall_tex, 1.8, Color(0.42, 0.41, 0.45), 0.96)
	_solid_box(Rect2(GATE.position.x - 10.0, WALL_Y + 42.0, GATE.size.x + 20.0, MAP_H - WALL_Y - 42.0), 0.08, road_mat)
	# 城门外低矮仪仗石栏（高度 <= 0.75m，不挡南横街镜头）
	var curb_mat := _triplanar_mat(wall_tex, 1.5, Color(0.50, 0.49, 0.54), 0.94)
	_solid_box(Rect2(GATE.position.x - 24.0, WALL_Y + 46.0, 14.0, 320.0), 0.65, curb_mat)
	_solid_box(Rect2(GATE.end.x + 10.0, WALL_Y + 46.0, 14.0, 320.0), 0.65, curb_mat)
	var sil_stone := _triplanar_mat(wall_tex, 2.2, Color(0.38, 0.39, 0.46), 0.95)
	var sil_roof := _color_mat(Color(0.24, 0.27, 0.36), 0.92)
	var sil_trim := _color_mat(Color(0.48, 0.48, 0.54), 0.90)
	# 远景上城区塔楼放在 y=1980+（远在南横街相机位置之后，绝不贴脸穿镜头）
	var towers: Array = [
		{"r": Rect2(140.0, 1980.0, 180.0, 160.0), "h": 4.2, "spire": false},
		{"r": Rect2(380.0, 2000.0, 120.0, 120.0), "h": 5.8, "spire": true},
		{"r": Rect2(780.0, 2000.0, 120.0, 120.0), "h": 5.8, "spire": true},
		{"r": Rect2(960.0, 1980.0, 180.0, 160.0), "h": 4.2, "spire": false},
	]
	for t in towers:
		var r: Rect2 = t["r"]
		var h: float = t["h"]
		_solid_box(r, h, sil_stone)
		_solid_box(r.grow(6.0), 0.22, sil_trim, h)
		if t["spire"]:
			var c := _w(r.get_center())
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.08
			cm.bottom_radius = r.size.x * PIXEL_SIZE * 0.52
			cm.height = 2.4
			cm.radial_segments = 6
			cone.mesh = cm
			cone.material_override = sil_roof
			cone.position = c + Vector3(0.0, h + 1.4, 0.0)
			add_child(cone)
		else:
			_build_gable_roof(r, h + 0.16, 1.25, sil_roof, sil_stone, sil_trim, 0.12, 0.18, 1.0)


func _build_north_gate_and_backdrop() -> void:
	# 封死北端悬崖：北城墙 + 开放式北城门拱楼 + 城外官道 + 灰松林远景林带 + 3D 出城路牌
	var wall_tex := load("res://assets/city/alley-wall.png") as Texture2D
	var stone := _triplanar_mat(wall_tex, 2.0, Color(0.72, 0.71, 0.73), 0.94)
	var coping := _triplanar_mat(wall_tex, 1.4, Color(0.86, 0.85, 0.82), 0.90)
	var plinth := _triplanar_mat(wall_tex, 1.5, Color(0.45, 0.44, 0.46), 0.96)
	var wall_h := 2.45
	var ny := -42.0
	var west_seg := Rect2(0.0, ny, EXIT.position.x, 42.0)
	var east_seg := Rect2(EXIT.end.x, ny, MAP_W - EXIT.end.x, 42.0)
	for seg in [west_seg, east_seg]:
		_build_dressed_wall(seg, wall_h, stone, coping, plinth, 240.0, [])
		var x0: float = seg.position.x + 18.0
		while x0 + 36.0 < seg.end.x - 12.0:
			_solid_box(Rect2(x0, seg.position.y + 4.0, 34.0, 20.0), 0.44, coping, wall_h + 0.14)
			x0 += 68.0
	# 开放式北城门双石墩与拱楼门楣（保留中央 EXIT 全宽通行）
	var pw := 30.0
	_solid_box(Rect2(EXIT.position.x - pw * 0.5, ny - 8.0, pw, 58.0), wall_h + 1.05, coping)
	_solid_box(Rect2(EXIT.end.x - pw * 0.5, ny - 8.0, pw, 58.0), wall_h + 1.05, coping)
	_solid_box(Rect2(EXIT.position.x - 18.0, ny - 6.0, EXIT.size.x + 36.0, 54.0), 0.62, coping, wall_h + 0.25)
	# 门楼顶部小瓦顶
	var gate_roof_mat := _color_mat(Color(0.32, 0.27, 0.28), 0.90)
	var gate_trim := _color_mat(Color(0.24, 0.18, 0.14), 0.90)
	_build_gable_roof(Rect2(EXIT.position.x - 24.0, ny - 10.0, EXIT.size.x + 48.0, 62.0), wall_h + 0.85, 0.92, gate_roof_mat, stone, gate_trim, 0.10, 0.14, 1.0)
	# 北门双侧蓝金旗帜与暖灯
	var banner_gold := _color_mat(Color(0.76, 0.58, 0.22), 0.85)
	var banner_blue := _color_mat(Color(0.18, 0.26, 0.44), 0.88)
	for sx in [-1.0, 1.0]:
		var px := EXIT.position.x - 14.0 if sx < 0.0 else EXIT.end.x + 14.0
		_plant_wall_banner(Vector2(px, ny + 52.0), 2.15, banner_blue, banner_gold)
		_add_bracket_lantern(Vector2(px, ny + 53.0), 2.38, true)
	_tag3d(Vector2(EXIT.get_center().x, 10.0), "北门 · 往灰松林", false, 3.85)

	# 城门外远景地皮（覆盖 y = -540..0，宽度比城区宽以防偏转视角漏边）
	var grass_tex := load("res://assets/hd2d_forest/grass_moss.png") as Texture2D
	var dirt_tex := load("res://assets/hd2d_forest/dirt_path.png") as Texture2D
	var outside_w := (MAP_W + 760.0) * PIXEL_SIZE
	var outside_d := 560.0 * PIXEL_SIZE
	var grass_mat := _triplanar_mat(grass_tex, 0.55, Color(0.56, 0.62, 0.52), 0.96) if grass_tex != null else _color_mat(Color(0.22, 0.28, 0.20), 0.96)
	_plane(Vector2(outside_w, outside_d), Vector3(MAP_W * 0.5 * PIXEL_SIZE, -0.02, -outside_d * 0.5), grass_mat)
	# 城外延伸官道 + 门洞青石门槛（平滑过渡城内石板与城外泥土官道）
	var threshold_mat := _triplanar_mat(wall_tex, 1.5, Color(0.66, 0.64, 0.62), 0.94)
	_solid_box(Rect2(EXIT.position.x - 4.0, -48.0, EXIT.size.x + 8.0, 54.0), 0.03, threshold_mat)
	var road_mat := _triplanar_mat(dirt_tex, 0.75, Color(0.64, 0.60, 0.56), 0.95) if dirt_tex != null else _color_mat(Color(0.45, 0.40, 0.34), 0.95)
	_plane(Vector2(EXIT.size.x * 1.12 * PIXEL_SIZE, outside_d), Vector3(EXIT.get_center().x * PIXEL_SIZE, 0.005, -outside_d * 0.5), road_mat)
	# 城外灰松林与远景林带（多层错落，彻底取代天空虚空）
	var pine_tex := load("res://assets/trees/ashpine-preview.png") as Texture2D
	var tree_tex := load("res://assets/forest/ancient/tree1.png") as Texture2D
	var bush_tex := load("res://assets/forest/octo-bush-0.png") as Texture2D
	var outside_trees: Array = [
		{"at": Vector2(110.0, -95.0), "w": 156.0, "pine": true},
		{"at": Vector2(260.0, -145.0), "w": 172.0, "pine": true},
		{"at": Vector2(395.0, -88.0), "w": 146.0, "pine": false},
		{"at": Vector2(485.0, -165.0), "w": 168.0, "pine": true},
		{"at": Vector2(795.0, -96.0), "w": 150.0, "pine": false},
		{"at": Vector2(910.0, -162.0), "w": 172.0, "pine": true},
		{"at": Vector2(1055.0, -108.0), "w": 158.0, "pine": true},
		{"at": Vector2(1195.0, -148.0), "w": 168.0, "pine": false},
		# 第二排远景密林
		{"at": Vector2(-40.0, -260.0), "w": 205.0, "pine": true},
		{"at": Vector2(145.0, -295.0), "w": 218.0, "pine": true},
		{"at": Vector2(330.0, -275.0), "w": 200.0, "pine": true},
		{"at": Vector2(465.0, -320.0), "w": 215.0, "pine": true},
		{"at": Vector2(820.0, -310.0), "w": 215.0, "pine": true},
		{"at": Vector2(985.0, -275.0), "w": 205.0, "pine": true},
		{"at": Vector2(1145.0, -305.0), "w": 215.0, "pine": true},
		{"at": Vector2(1310.0, -265.0), "w": 205.0, "pine": true},
	]
	for t in outside_trees:
		var use_tex: Texture2D = pine_tex if (t["pine"] and pine_tex != null) else tree_tex
		if use_tex == null:
			continue
		var spr := Sprite3D.new()
		spr.texture = use_tex
		spr.pixel_size = PIXEL_SIZE * float(t["w"]) / float(use_tex.get_width())
		spr.centered = false
		spr.offset = actor_offset(use_tex)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = true
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		spr.rotation_degrees.x = -5.0
		spr.position = _w(t["at"])
		if float(t["at"].y) < -220.0:
			spr.modulate = Color(0.76, 0.80, 0.88)
		add_child(spr)
	if bush_tex != null:
		for bp in [Vector2(492.0, -78.0), Vector2(532.0, -135.0), Vector2(752.0, -82.0), Vector2(790.0, -145.0), Vector2(340.0, -68.0), Vector2(960.0, -74.0)]:
			var bs := Sprite3D.new()
			bs.texture = bush_tex
			bs.pixel_size = PIXEL_SIZE * 54.0 / float(bush_tex.get_width())
			bs.centered = false
			bs.offset = actor_offset(bush_tex)
			bs.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			bs.shaded = true
			bs.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			bs.position = _w(bp)
			add_child(bs)
	# 城北门内右侧真 3D 木质指路牌
	_plant_signpost(Vector2(764.0, 96.0))
	# 封死城西（小巷外）与城东边界的地面与远景林木，彻底消除侧边悬崖虚空
	var side_w := 440.0 * PIXEL_SIZE
	var side_d := (MAP_H + 120.0) * PIXEL_SIZE
	_plane(Vector2(side_w, side_d), Vector3(-side_w * 0.5, -0.02, MAP_H * 0.5 * PIXEL_SIZE), grass_mat)
	_plane(Vector2(side_w, side_d), Vector3(MAP_W * PIXEL_SIZE + side_w * 0.5, -0.02, MAP_H * 0.5 * PIXEL_SIZE), grass_mat)
	for st in [
		{"at": Vector2(-95.0, 290.0), "w": 168.0},
		{"at": Vector2(-175.0, 420.0), "w": 182.0},
		{"at": Vector2(-88.0, 565.0), "w": 156.0},
		{"at": Vector2(-160.0, 740.0), "w": 175.0},
		{"at": Vector2(-110.0, 960.0), "w": 168.0},
		{"at": Vector2(1375.0, 380.0), "w": 168.0},
		{"at": Vector2(1410.0, 720.0), "w": 175.0},
	]:
		var use_t: Texture2D = pine_tex if pine_tex != null else tree_tex
		if use_t == null:
			continue
		var spr := Sprite3D.new()
		spr.texture = use_t
		spr.pixel_size = PIXEL_SIZE * float(st["w"]) / float(use_t.get_width())
		spr.centered = false
		spr.offset = actor_offset(use_t)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = true
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.rotation_degrees.x = -5.0
		spr.position = _w(st["at"])
		spr.modulate = Color(0.80, 0.84, 0.90)
		add_child(spr)


func _plant_wall_banner(at: Vector2, top_y: float, cloth_mat: Material, trim_mat: Material) -> void:
	var c := _w(at)
	# 横木杆
	var rod := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3(0.56, 0.06, 0.06)
	rod.mesh = rmesh
	rod.material_override = trim_mat
	rod.position = c + Vector3(0.0, top_y, 0.0)
	add_child(rod)
	# 竖布旗本体 + 底部金边
	var flag := MeshInstance3D.new()
	var fmesh := BoxMesh.new()
	fmesh.size = Vector3(0.42, 0.96, 0.03)
	flag.mesh = fmesh
	flag.material_override = cloth_mat
	flag.position = c + Vector3(0.0, top_y - 0.50, 0.0)
	add_child(flag)
	var hem := MeshInstance3D.new()
	var hmesh := BoxMesh.new()
	hmesh.size = Vector3(0.44, 0.12, 0.04)
	hem.mesh = hmesh
	hem.material_override = trim_mat
	hem.position = c + Vector3(0.0, top_y - 0.96, 0.0)
	add_child(hem)


func _add_bracket_lantern(at: Vector2, y: float, with_light := false) -> void:
	var c := _w(at)
	var iron := _color_mat(Color(0.18, 0.19, 0.21), 0.55)
	var glass := _color_mat(Color(1.0, 0.84, 0.46), 0.25)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.78, 0.36)
	glass.emission_energy_multiplier = 1.65
	var arm := MeshInstance3D.new()
	var amesh := BoxMesh.new()
	amesh.size = Vector3(0.07, 0.07, 0.30)
	arm.mesh = amesh
	arm.material_override = iron
	arm.position = c + Vector3(0.0, y + 0.18, 0.0)
	add_child(arm)
	var lamp := MeshInstance3D.new()
	var lmesh := BoxMesh.new()
	lmesh.size = Vector3(0.18, 0.24, 0.18)
	lamp.mesh = lmesh
	lamp.material_override = glass
	lamp.position = c + Vector3(0.0, y, 0.0)
	add_child(lamp)
	if with_light:
		var l := _add_light(c + Vector3(0.0, y - 0.05, 0.0), Color(1.0, 0.74, 0.38), 1.15, 5.6)
		_lamp_lights.append(l)


func _plant_signpost(at: Vector2) -> void:
	var c := _w(at)
	var wood := _color_mat(Color(0.36, 0.25, 0.16), 0.90)
	var board_mat := _color_mat(Color(0.56, 0.43, 0.28), 0.88)
	var post := MeshInstance3D.new()
	var pmesh := BoxMesh.new()
	pmesh.size = Vector3(0.12, 1.55, 0.12)
	post.mesh = pmesh
	post.material_override = wood
	post.position = c + Vector3(0.0, 0.775, 0.0)
	add_child(post)
	var sign_b := MeshInstance3D.new()
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.76, 0.24, 0.06)
	sign_b.mesh = smesh
	sign_b.material_override = board_mat
	sign_b.position = c + Vector3(0.08, 1.28, 0.05)
	add_child(sign_b)
	_tag3d(at, "↑ 灰松林", true, 1.85)


func _alley_wall_rects() -> Array[Rect2]:
	# 小巷夹道墙体（格子碰撞用全套矩形；视觉渲染时北墙在 HOUSES[0] 西缘收口防穿模）
	var p := ALLEY_PATH
	var span_w := p.size.x - 36.0
	var south_span := p.size.x - 146.0
	var out: Array[Rect2] = []
	out.append(Rect2(p.position.x - 32.0, p.position.y - 40.0, 32.0, 48.0))
	out.append(Rect2(p.position.x - 32.0, p.end.y - 24.0, 32.0, 64.0))
	out.append(Rect2(p.position.x, p.position.y - 64.0, span_w, 64.0))
	out.append(Rect2(p.position.x, p.end.y, south_span, 66.0))
	out.append(Rect2(p.end.x - 36.0, p.position.y - 40.0, 24.0, 40.0))
	return out


func _build_alley() -> void:
	# 小巷围墙：改用青灰大石砖（三平面不拉伸）+ 浅石压顶 + 深石踢脚线 + 石柱墩
	var wall_tex := load("res://assets/city/alley-wall.png") as Texture2D
	var brick_tex := load("res://assets/city/wall-brick.png") as Texture2D
	var north_stone := _triplanar_mat(wall_tex, 1.75, Color(0.76, 0.75, 0.74), 0.94)
	var north_cap := _triplanar_mat(wall_tex, 1.35, Color(0.90, 0.88, 0.84), 0.90)
	var north_base := _triplanar_mat(brick_tex, 1.15, Color(0.50, 0.47, 0.45), 0.96)
	var p := ALLEY_PATH
	# 西端北/南两段夹墙 + 北墙（到 HOUSES[0] 西墙 x=380 处收口，彻底消除 3D 穿模）
	var west_north := Rect2(p.position.x - 32.0, p.position.y - 40.0, 32.0, 48.0)
	var west_south := Rect2(p.position.x - 32.0, p.end.y - 24.0, 32.0, 64.0)
	var north_rect := Rect2(p.position.x, p.position.y - 64.0, HOUSES[0].position.x - p.position.x, 64.0)
	_build_dressed_wall(west_north, 2.35, north_stone, north_cap, north_base, 0.0, [])
	_build_dressed_wall(west_south, 2.05, north_stone, north_cap, north_base, 0.0, [])
	_build_dressed_wall(north_rect, 2.35, north_stone, north_cap, north_base, 175.0, [])
	# 南侧巷墙：独立材质组登记为智能遮挡体，卡兹走进小巷时平滑淡隐不挡人物
	var south_rect := Rect2(p.position.x, p.end.y, p.size.x - 146.0, 62.0)
	var south_stone := _triplanar_mat(wall_tex, 1.75, Color(0.74, 0.72, 0.70), 0.94)
	var south_cap := _triplanar_mat(wall_tex, 1.35, Color(0.90, 0.87, 0.82), 0.90)
	var south_base := _triplanar_mat(brick_tex, 1.15, Color(0.48, 0.45, 0.43), 0.96)
	var south_mats: Array[StandardMaterial3D] = [south_stone, south_cap, south_base]
	_build_dressed_wall(south_rect, 1.48, south_stone, south_cap, south_base, 185.0, [])
	_register_occluder(south_rect, 1.65, south_mats, 0.22)


func _build_dressed_wall(
	rect: Rect2, height: float, body_mat: StandardMaterial3D,
	cap_mat: StandardMaterial3D, base_mat: StandardMaterial3D,
	pillar_step_px: float, extra_mats: Array[StandardMaterial3D]
) -> void:
	# 实心墙体 + 底部踢脚线 + 顶部外挑压顶石 + 间隔石柱墩
	_solid_box(rect, height, body_mat)
	_solid_box(rect.grow(3.0), 0.28, base_mat, 0.0)
	_solid_box(rect.grow(5.0), 0.15, cap_mat, height)
	if pillar_step_px > 0.0 and rect.size.x > 120.0:
		var pw := 24.0
		var ph := height + 0.24
		var xs: Array[float] = [rect.position.x, rect.end.x - pw]
		var cx := rect.position.x + pillar_step_px
		while cx < rect.end.x - pillar_step_px * 0.55:
			xs.append(cx - pw * 0.5)
			cx += pillar_step_px
		for px in xs:
			var pr := Rect2(px, rect.position.y - 4.0, pw, rect.size.y + 8.0)
			_solid_box(pr, ph, body_mat)
			_solid_box(pr.grow(4.0), 0.14, cap_mat, ph)
	if not extra_mats.is_empty():
		pass


func _build_well() -> void:
	# 高精 HD-2D 像素露天铁栅下水道井口（苔藓石井沿 + 铁链铸铁栅盖 + 木梯 + 井沿黄铜提灯）
	var tex := _load_pixel_tex("res://assets/city/sewer-well-open.png")
	if tex == null:
		return
	var c := _w(Vector2(WELL.get_center().x + 4.0, WELL.position.y + 26.0))
	var root := Node3D.new()
	root.position = c
	add_child(root)
	var spr := Sprite3D.new()
	spr.texture = tex
	var target_w_px := 104.0
	spr.pixel_size = PIXEL_SIZE * target_w_px / float(tex.get_width())
	spr.centered = false
	spr.offset = actor_offset(tex)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -6.0
	root.add_child(spr)
	root.add_child(make_blob_shadow(1.80))
	# 精准锚定左侧井沿黄铜提灯的克制暖光晕与柔和点光源（不糊灯体、随昼夜联动）
	var sprite_w := float(tex.get_width()) * spr.pixel_size
	var sprite_h := float(tex.get_height()) * spr.pixel_size
	var lantern_off := Vector3(-sprite_w * 0.28, sprite_h * 0.43, 0.08)
	var halo := MeshInstance3D.new()
	var hqm := QuadMesh.new()
	hqm.size = Vector2(0.34, 0.34)
	halo.mesh = hqm
	var hmat := StandardMaterial3D.new()
	hmat.albedo_texture = _get_soft_glow_tex()
	hmat.albedo_color = Color(1.0, 0.76, 0.34, 0.42)
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	halo.material_override = hmat
	halo.position = lantern_off
	root.add_child(halo)
	var l := _add_light(c + lantern_off + Vector3(0.0, 0.14, 0.26), Color(1.0, 0.72, 0.36), 0.78, 4.2)
	_lamp_lights.append(l)
	var label := "旧水井（下水道）" if PartyData.guild_briefed else "旧水井"
	_tag3d(Vector2(WELL.get_center().x + 4.0, WELL.position.y + 32.0), label, false, sprite_h + 0.16)


# ==============================================================================
# 3. 建筑（真 3D 四面墙体 + 双坡人字瓦顶 + 窗户微光 + 遮挡淡隐）与道具
# ==============================================================================

func _build_buildings() -> void:
	for entry in BUILDINGS:
		_plant_building(entry["rect"], entry["tex"], true)
	for i in HOUSES.size():
		_plant_building(HOUSES[i], HOUSE_TEXS[i % HOUSE_TEXS.size()], false)


func _dress_major_buildings() -> void:
	# 四大主建筑门前标志：阵营竖旗 + 暖光门灯 + 功能名牌（一眼辨识全城地标）
	var gold_trim := _color_mat(Color(0.76, 0.60, 0.24), 0.84)
	var wood_trim := _color_mat(Color(0.32, 0.22, 0.14), 0.90)
	var specs: Array = [
		{
			"rect": GUILD, "label": "佣兵工会", "flag": Color(0.72, 0.46, 0.16), "trim": gold_trim,
			"light": true, "lamp_col": Color(1.0, 0.78, 0.38),
		},
		{
			"rect": BASE, "label": "卡兹的家", "flag": Color(0.24, 0.42, 0.26), "trim": wood_trim,
			"light": true, "lamp_col": Color(1.0, 0.76, 0.42),
		},
		{
			"rect": WEAPON, "label": "武器店", "flag": Color(0.56, 0.20, 0.18), "trim": gold_trim,
			"light": false, "lamp_col": Color(1.0, 0.64, 0.30),
		},
		{
			"rect": BLACK, "label": "黑市 · 旧货行", "flag": Color(0.28, 0.18, 0.38), "trim": wood_trim,
			"light": false, "lamp_col": Color(0.76, 0.56, 1.0),
		},
	]
	for sp in specs:
		var r: Rect2 = sp["rect"]
		var cx := r.get_center().x
		var y_front := r.end.y + 4.0
		var cloth := _color_mat(sp["flag"], 0.88)
		_plant_wall_banner(Vector2(cx - 56.0, y_front), 2.35, cloth, sp["trim"])
		_plant_wall_banner(Vector2(cx + 56.0, y_front), 2.35, cloth, sp["trim"])
		_add_bracket_lantern(Vector2(cx - 32.0, y_front + 2.0), 2.25, sp["light"])
		_add_bracket_lantern(Vector2(cx + 32.0, y_front + 2.0), 2.25, false)
		_tag3d(Vector2(cx, r.end.y - 6.0), sp["label"], false, 3.65)


func _plant_building(rect: Rect2, tex_name: String, is_major: bool) -> void:
	var tex := load("res://assets/city/%s.png" % tex_name) as Texture2D
	if tex == null:
		return
	var img := tex.get_image()
	var tw := img.get_width()
	var th := img.get_height()
	var half := th / 2
	# 裁掉立面左右透明边，避免贴面后建筑两侧出现黑边缝隙
	var x_bounds := _find_opaque_x_bounds(img, half, th)
	var fx0: int = x_bounds.x
	var fw: int = maxi(x_bounds.y - x_bounds.x, 8)
	var facade_img := img.get_region(Rect2i(fx0, half, fw, th - half))
	var roof_img := img.get_region(Rect2i(0, 0, tw, half))
	var facade_tex := ImageTexture.create_from_image(facade_img)
	var roof_tex := ImageTexture.create_from_image(roof_img)

	# 真实米制比例：主建筑 2.85~3.25m，普通民居 2.35~2.75m（确保门高稳高于 1.72m 的卡兹）
	var natural_h := float(th - half) * (rect.size.x / float(fw)) * PIXEL_SIZE
	var wall_h := clampf(natural_h * (1.15 if is_major else 1.28), 2.85 if is_major else 2.32, 3.25 if is_major else 2.75)
	var d_m := rect.size.y * PIXEL_SIZE
	var roof_h := clampf(d_m * 0.44, 0.96, 1.92)

	# 按建筑类型生成四面三平面侧墙材质（不再是纯色方块）
	var side_mat := _make_building_side_mat(tex_name, facade_img)
	var base_stone := _triplanar_mat(load("res://assets/city/alley-wall.png") as Texture2D, 1.35, Color(0.56, 0.55, 0.56), 0.95)
	var trim_wood := _color_mat(Color(0.25, 0.18, 0.13), 0.90)
	var facade_mat := _tex_mat(facade_tex, 0.90)
	var em_tex := _extract_window_emission(facade_img)
	var has_glow := em_tex != null
	if has_glow:
		facade_mat.emission_enabled = true
		facade_mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		facade_mat.emission_texture = em_tex
		facade_mat.emission = Color(1.0, 0.88, 0.62)
		facade_mat.emission_energy_multiplier = 0.55
	var roof_mat := _tex_mat(roof_tex, 0.88)
	roof_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 1) 实心主体墙（带四面纹理）+ 东西北三侧深石踢脚线（南侧不挡大门）+ 四角深木立柱
	_solid_box(rect, wall_h, side_mat)
	var base_rect := Rect2(rect.position.x - 3.0, rect.position.y - 3.0, rect.size.x + 6.0, rect.size.y + 1.0)
	_solid_box(base_rect, 0.36, base_stone, 0.0)
	var post_px := 10.0
	var corners: Array[Vector2] = [
		Vector2(rect.position.x, rect.position.y),
		Vector2(rect.end.x - post_px, rect.position.y),
		Vector2(rect.position.x, rect.end.y - post_px),
		Vector2(rect.end.x - post_px, rect.end.y - post_px),
	]
	for corner in corners:
		_solid_box(Rect2(corner.x, corner.y, post_px, post_px), wall_h, trim_wood)

	# 2) 南立面（完整 Winlu 门窗与暖光窗）
	var fc := Vector3(rect.get_center().x * PIXEL_SIZE, wall_h * 0.5, rect.end.y * PIXEL_SIZE + 0.012)
	_plane(Vector2(rect.size.x * PIXEL_SIZE, wall_h), fc, facade_mat, 90.0)

	# 3) 真 3D 双坡人字屋顶（瓦片按原比例平铺，不拉伸、不压扁）
	var ov_x := 0.04
	var ov_z := 0.24
	var roof_w := rect.size.x * PIXEL_SIZE + ov_x * 2.0
	var half_span := d_m * 0.5 + ov_z
	var slope_len := sqrt(half_span * half_span + roof_h * roof_h)
	var tile_aspect := float(tw) / maxf(float(half), 1.0)
	var u_rep := clampf((roof_w / maxf(slope_len, 0.1)) / maxf(tile_aspect, 0.3), 0.9, 3.2)
	_build_gable_roof(rect, wall_h, roof_h, roof_mat, side_mat, trim_wood, ov_x, ov_z, u_rep)

	# 登记整栋建筑为智能遮挡体（卡兹走到建筑北侧被挡住时自动平滑淡隐）
	var occ_mats: Array[StandardMaterial3D] = [side_mat, base_stone, trim_wood, facade_mat, roof_mat]
	_register_occluder(rect, wall_h + roof_h, occ_mats, 0.28, facade_mat if has_glow else null, 0.65)


func _build_gable_roof(
	rect: Rect2, wall_h: float, roof_h: float,
	roof_mat: StandardMaterial3D, gable_mat: StandardMaterial3D, trim_mat: StandardMaterial3D,
	ov_x: float, ov_z: float, u_rep: float
) -> void:
	# 构造双坡人字屋顶网格（南坡 + 北坡 + 东西三角形山墙 + 屋脊横梁 + 东西斜封檐板）
	var bx0 := rect.position.x * PIXEL_SIZE
	var bx1 := rect.end.x * PIXEL_SIZE
	var bz0 := rect.position.y * PIXEL_SIZE
	var bz1 := rect.end.y * PIXEL_SIZE
	var x0 := bx0 - ov_x
	var x1 := bx1 + ov_x
	var z0 := bz0 - ov_z
	var z1 := bz1 + ov_z
	var zc := (bz0 + bz1) * 0.5
	var y_eave := wall_h - 0.06
	var y_ridge := wall_h + roof_h
	var dz := z1 - zc
	var dh := y_ridge - y_eave

	# 瓦片双坡网格
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_south := Vector3(0.0, dz, dh).normalized()
	_st_quad(st,
		Vector3(x0, y_ridge, zc), Vector3(x1, y_ridge, zc),
		Vector3(x1, y_eave, z1), Vector3(x0, y_eave, z1),
		Vector2(0.0, 0.0), Vector2(u_rep, 0.0), Vector2(u_rep, 1.0), Vector2(0.0, 1.0),
		n_south
	)
	var n_north := Vector3(0.0, dz, -dh).normalized()
	_st_quad(st,
		Vector3(x1, y_ridge, zc), Vector3(x0, y_ridge, zc),
		Vector3(x0, y_eave, z0), Vector3(x1, y_eave, z0),
		Vector2(0.0, 0.0), Vector2(u_rep, 0.0), Vector2(u_rep, 1.0), Vector2(0.0, 1.0),
		n_north
	)
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = st.commit()
	roof_mi.material_override = roof_mat
	add_child(roof_mi)

	# 东西三角形山墙（紧贴建筑本体东西面，与三平面墙材浑然一体）
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 西山墙 (-X)
	_st_tri(gst,
		Vector3(bx0, y_ridge, zc), Vector3(bx0, y_eave, bz1), Vector3(bx0, y_eave, bz0),
		Vector2(0.5, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), Vector3.LEFT
	)
	# 东山墙 (+X)
	_st_tri(gst,
		Vector3(bx1, y_ridge, zc), Vector3(bx1, y_eave, bz0), Vector3(bx1, y_eave, bz1),
		Vector2(0.5, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector3.RIGHT
	)
	var gable_mi := MeshInstance3D.new()
	gable_mi.mesh = gst.commit()
	gable_mi.material_override = gable_mat
	add_child(gable_mi)

	# 屋脊深木脊瓦梁
	var ridge := MeshInstance3D.new()
	var rmesh := BoxMesh.new()
	rmesh.size = Vector3((x1 - x0) + 0.06, 0.14, 0.18)
	ridge.mesh = rmesh
	ridge.material_override = trim_mat
	ridge.position = Vector3((x0 + x1) * 0.5, y_ridge + 0.02, zc)
	add_child(ridge)

	# 东西山墙斜木封檐条（bargeboards）
	var slope_len := sqrt(dz * dz + dh * dh)
	var slope_deg := rad_to_deg(atan2(dh, dz))
	for sx in [x0 + 0.02, x1 - 0.02]:
		for side in [-1.0, 1.0]:
			var bar := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(0.09, 0.11, slope_len + 0.06)
			bar.mesh = bmesh
			bar.material_override = trim_mat
			bar.position = Vector3(sx, (y_ridge + y_eave) * 0.5, zc + side * dz * 0.5)
			bar.rotation_degrees.x = slope_deg * side
			add_child(bar)


func _st_quad(
	st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, v3: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, n: Vector3
) -> void:
	_st_tri(st, v0, v1, v2, uv0, uv1, uv2, n)
	_st_tri(st, v0, v2, v3, uv0, uv2, uv3, n)


func _st_tri(
	st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, n: Vector3
) -> void:
	st.set_normal(n)
	st.set_uv(uv0)
	st.add_vertex(v0)
	st.set_normal(n)
	st.set_uv(uv1)
	st.add_vertex(v1)
	st.set_normal(n)
	st.set_uv(uv2)
	st.add_vertex(v2)


func _find_opaque_x_bounds(img: Image, y0: int, y1: int) -> Vector2i:
	var w := img.get_width()
	var left := 0
	var right := w
	for x in w:
		var has_px := false
		for y in range(y0, y1):
			if img.get_pixel(x, y).a > 0.5:
				has_px = true
				break
		if has_px:
			left = x
			break
	for x in range(w - 1, left, -1):
		var has_px := false
		for y in range(y0, y1):
			if img.get_pixel(x, y).a > 0.5:
				has_px = true
				break
		if has_px:
			right = x + 1
			break
	return Vector2i(left, right)


func _extract_window_emission(facade_img: Image) -> Texture2D:
	# 自动筛选立面里的暖黄灯光窗像素，生成自发光蒙版（无亮窗则返回 null）
	var w := facade_img.get_width()
	var h := facade_img.get_height()
	var em := Image.create(w, h, false, Image.FORMAT_RGBA8)
	em.fill(Color(0.0, 0.0, 0.0, 1.0))
	var lit_count := 0
	for y in h:
		for x in w:
			var c := facade_img.get_pixel(x, y)
			if c.a > 0.5 and c.r > 0.80 and c.g > 0.65 and c.b > 0.32 and (c.r - c.b) > 0.14:
				em.set_pixel(x, y, Color(c.r, c.g, c.b, 1.0))
				lit_count += 1
	if lit_count < 8:
		return null
	return ImageTexture.create_from_image(em)


func _make_building_side_mat(tex_name: String, facade_img: Image) -> StandardMaterial3D:
	# 依据建筑材质风格匹配三平面侧墙（石砖 / 竖木板 / 半木灰泥），并吸收立面主色保持统一
	var tint := _sample_wall_tint(facade_img)
	if tex_name.ends_with("weapon") or tex_name.ends_with("house-c"):
		var stex := load("res://assets/city/alley-wall.png") as Texture2D
		return _triplanar_mat(stex, 1.45, tint.lerp(Color(0.76, 0.76, 0.74), 0.35), 0.94)
	if tex_name.ends_with("base") or tex_name.ends_with("black"):
		return _triplanar_mat(_get_wood_wall_tex(), 1.35, tint.lerp(Color(0.68, 0.56, 0.46), 0.35), 0.91)
	return _triplanar_mat(_get_plaster_wall_tex(), 1.75, tint.lerp(Color(0.82, 0.82, 0.78), 0.35), 0.92)


func _sample_wall_tint(img: Image) -> Color:
	var w := img.get_width()
	var h := img.get_height()
	var acc := Vector3.ZERO
	var cnt := 0
	for y in range(int(h * 0.25), int(h * 0.75), 3):
		for x in range(4, w - 4, 4):
			var c := img.get_pixel(x, y)
			# 排除亮窗和过暗缝隙
			if c.a > 0.5 and c.get_luminance() > 0.18 and not (c.r > 0.82 and c.g > 0.68 and (c.r - c.b) > 0.14):
				acc += Vector3(c.r, c.g, c.b)
				cnt += 1
	if cnt == 0:
		return Color(0.72, 0.68, 0.62)
	acc /= float(cnt)
	return Color(clampf(acc.x * 1.15, 0.35, 0.95), clampf(acc.y * 1.15, 0.35, 0.95), clampf(acc.z * 1.15, 0.35, 0.95))


func _get_wood_wall_tex() -> Texture2D:
	if _wood_wall_tex != null:
		return _wood_wall_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var seam := (x % 8 == 0)
			var grain := sin(float(y) * 0.65 + float(x / 8) * 1.9) * 0.04
			var v := 0.52 if seam else (0.82 + grain + (0.04 if (x % 8 == 1) else 0.0))
			img.set_pixel(x, y, Color(v, v * 0.92, v * 0.84, 1.0))
	_wood_wall_tex = ImageTexture.create_from_image(img)
	return _wood_wall_tex


func _get_plaster_wall_tex() -> Texture2D:
	if _plaster_wall_tex != null:
		return _plaster_wall_tex
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var is_beam := (x < 3 or x >= 29 or y < 3 or (y >= 15 and y <= 17))
			if is_beam:
				var bv := 0.38 + (0.04 if (x == 1 or y == 16) else 0.0)
				img.set_pixel(x, y, Color(bv * 1.08, bv * 0.90, bv * 0.74, 1.0))
			else:
				var noise := (float(((x * 37 + y * 17) % 11) - 5)) * 0.012
				var pv := 0.88 + noise
				img.set_pixel(x, y, Color(pv, pv * 0.99, pv * 0.96, 1.0))
	_plaster_wall_tex = ImageTexture.create_from_image(img)
	return _plaster_wall_tex


func _register_occluder(
	rect: Rect2, y_top: float, mats: Array[StandardMaterial3D],
	min_alpha := 0.26, glow_mat: StandardMaterial3D = null, glow_energy := 0.0
) -> void:
	_occluders.append({
		"min": Vector3(rect.position.x * PIXEL_SIZE - 0.15, 0.0, rect.position.y * PIXEL_SIZE - 0.15),
		"max": Vector3(rect.end.x * PIXEL_SIZE + 0.15, y_top + 0.15, rect.end.y * PIXEL_SIZE + 0.25),
		"mats": mats,
		"min_alpha": min_alpha,
		"alpha": 1.0,
		"glow_mat": glow_mat,
		"glow_energy": glow_energy,
	})


func _update_occluders(delta: float) -> void:
	# 智能镜头遮挡淡隐：射线从卡兹胸口指向相机，穿过的建筑/南巷墙平滑半透明
	if _camera == null or player == null or _occluders.is_empty():
		return
	var p0 := player.global_position + Vector3(0.0, 0.95, 0.0)
	var p1 := _camera.global_position
	var step := minf(delta * 9.0, 1.0)
	for entry in _occluders:
		var hit := _segment_hits_aabb(p0, p1, entry["min"], entry["max"])
		var target_a: float = float(entry["min_alpha"]) if hit else 1.0
		var cur_a: float = float(entry["alpha"])
		if absf(cur_a - target_a) < 0.004:
			continue
		var next_a := lerpf(cur_a, target_a, step)
		if absf(next_a - target_a) < 0.008:
			next_a = target_a
		entry["alpha"] = next_a
		var fading := next_a < 0.99
		for mat in entry["mats"]:
			var sm := mat as StandardMaterial3D
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if fading else BaseMaterial3D.TRANSPARENCY_DISABLED
			sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED if fading else BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
			var c := sm.albedo_color
			c.a = next_a
			sm.albedo_color = c
		var gmat := entry["glow_mat"] as StandardMaterial3D
		if gmat != null:
			gmat.emission_energy_multiplier = float(entry["glow_energy"]) * next_a


func _segment_hits_aabb(p0: Vector3, p1: Vector3, bmin: Vector3, bmax: Vector3) -> bool:
	# 3D 线段与 AABB 求交（Slab 法，只取 t ∈ (0.04, 0.96) 排除主角身后或贴脸的误判）
	var d := p1 - p0
	var tmin := 0.04
	var tmax := 0.96
	for axis in 3:
		var o: float = p0[axis]
		var dir: float = d[axis]
		if absf(dir) < 0.00001:
			if o < float(bmin[axis]) or o > float(bmax[axis]):
				return false
		else:
			var inv: float = 1.0 / dir
			var t1: float = (float(bmin[axis]) - o) * inv
			var t2: float = (float(bmax[axis]) - o) * inv
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return false
	return true


func _build_props() -> void:
	# 所有路灯共用 2 份柔和暖光材质（灯头星芒光晕 + 地面暖光池），零额外光源开销且 O(1) 切换昼夜
	_lamp_halo_mat = StandardMaterial3D.new()
	_lamp_halo_mat.albedo_texture = _get_soft_glow_tex()
	_lamp_halo_mat.albedo_color = Color(1.0, 0.78, 0.40, 0.58)
	_lamp_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lamp_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lamp_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_lamp_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_lamp_pool_mat = StandardMaterial3D.new()
	_lamp_pool_mat.albedo_texture = _get_soft_glow_tex()
	_lamp_pool_mat.albedo_color = Color(1.0, 0.72, 0.34, 0.30)
	_lamp_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lamp_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lamp_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var lamp_i := 0
	for spec in PROPS:
		var tname: String = spec["tex"]
		var w: float = spec["w"]
		var at: Vector2 = spec["at"]
		# 铁律：木箱与木桶全部用真 3D 像素几何体替代 2D 俯视纸片，避免视角穿帮
		if tname == "winlu/crate":
			_plant_3d_crate(at, w * PIXEL_SIZE * 0.92, 0.0)
			continue
		if tname == "winlu/barrel":
			_plant_3d_barrel(at, w * PIXEL_SIZE * 0.44, w * PIXEL_SIZE * 1.05, 0.0)
			continue
		var tex := load("res://assets/city/%s.png" % tname) as Texture2D
		if tex == null:
			continue
		var root := Node3D.new()
		root.position = _w(at)
		add_child(root)
		var spr := Sprite3D.new()
		spr.texture = tex
		spr.pixel_size = PIXEL_SIZE * w / float(tex.get_width())
		spr.centered = false
		spr.offset = actor_offset(tex)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = true
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		spr.rotation_degrees.x = -6.0
		root.add_child(spr)
		if float(spec["br"]) > 0.0:
			root.add_child(make_blob_shadow(w * PIXEL_SIZE * 1.2))
		if tname == "winlu/lamp":
			# 按灯柱实际高度精准锚定灯罩柔光晕与地面暖光池
			var lamp_top_y := float(tex.get_height()) * spr.pixel_size * 0.84
			var halo := MeshInstance3D.new()
			var hqm := QuadMesh.new()
			hqm.size = Vector2(0.82, 0.82)
			halo.mesh = hqm
			halo.material_override = _lamp_halo_mat
			halo.position = Vector3(0.0, lamp_top_y, 0.04)
			root.add_child(halo)
			var pool := MeshInstance3D.new()
			var ppm := PlaneMesh.new()
			ppm.size = Vector2(2.6, 2.6)
			pool.mesh = ppm
			pool.material_override = _lamp_pool_mat
			pool.position = Vector3(0.0, 0.018, 0.0)
			root.add_child(pool)
			lamp_i += 1
			if lamp_i % 2 == 1:
				var l := _add_light(_w(at) + Vector3(0.0, lamp_top_y + 0.15, 0.0), Color(1.0, 0.72, 0.36), 1.25, 6.2)
				_lamp_lights.append(l)


func _ensure_3d_prop_mats() -> void:
	if _crate_wood_mat != null:
		return
	var beam_tex := load("res://assets/hd2d_home/beam_wood.png") as Texture2D
	_crate_wood_mat = _triplanar_mat(beam_tex, 1.4, Color(0.86, 0.74, 0.58), 0.90) if beam_tex != null else _color_mat(Color(0.56, 0.41, 0.26), 0.90)
	_crate_trim_mat = _color_mat(Color(0.32, 0.22, 0.14), 0.92)
	var bside := load("res://assets/hd2d_home/barrel_side_px.png") as Texture2D
	var btop := load("res://assets/hd2d_home/barrel_top_px.png") as Texture2D
	_barrel_side_mat = _tex_mat(bside, 0.90) if bside != null else _color_mat(Color(0.50, 0.36, 0.22), 0.90)
	_barrel_top_mat = _tex_mat(btop, 0.90) if btop != null else _color_mat(Color(0.46, 0.33, 0.20), 0.90)
	_iron_band_mat = _color_mat(Color(0.20, 0.21, 0.23), 0.56)


func _plant_3d_crate(at: Vector2, size_m: float, y0 := 0.0, yaw_deg := 0.0) -> void:
	_ensure_3d_prop_mats()
	var root := Node3D.new()
	root.position = _w(at) + Vector3(0.0, y0, 0.0)
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size_m, size_m * 0.92, size_m)
	body.mesh = bm
	body.material_override = _crate_wood_mat
	body.position = Vector3(0.0, size_m * 0.46, 0.0)
	root.add_child(body)
	# 上下加固木框条，增强像素层次
	for ty in [0.08, size_m * 0.84]:
		var rim := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(size_m + 0.04, 0.09, size_m + 0.04)
		rim.mesh = rm
		rim.material_override = _crate_trim_mat
		rim.position = Vector3(0.0, ty, 0.0)
		root.add_child(rim)


func _plant_3d_barrel(at: Vector2, radius_m: float, height_m: float, y0 := 0.0) -> void:
	_ensure_3d_prop_mats()
	var root := Node3D.new()
	root.position = _w(at) + Vector3(0.0, y0, 0.0)
	add_child(root)
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius_m * 0.92
	cm.bottom_radius = radius_m * 0.94
	cm.height = height_m
	cm.radial_segments = 10
	body.mesh = cm
	body.material_override = _barrel_side_mat
	body.position = Vector3(0.0, height_m * 0.5, 0.0)
	root.add_child(body)
	# 桶顶盖板
	var top := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = radius_m * 0.88
	tm.bottom_radius = radius_m * 0.88
	tm.height = 0.03
	tm.radial_segments = 10
	top.mesh = tm
	top.material_override = _barrel_top_mat
	top.position = Vector3(0.0, height_m + 0.005, 0.0)
	root.add_child(top)
	# 上下双铁箍
	for f in [0.24, 0.74]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = radius_m * 0.97
		bm.bottom_radius = radius_m * 0.97
		bm.height = 0.055
		bm.radial_segments = 10
		band.mesh = bm
		band.material_override = _iron_band_mat
		band.position = Vector3(0.0, height_m * f, 0.0)
		root.add_child(band)


func _build_plaza_landmarks() -> void:
	# 广场粗模摊位和公告板先撤掉，以后改成能进的房子。营火和长椅留着。
	_plant_bench(Vector2(548.0, 995.0), 90.0)
	_plant_bench(Vector2(630.0, 898.0), 0.0)
	_plant_bench(Vector2(548.0, 995.0), 90.0)
	_plant_bench(Vector2(630.0, 898.0), 0.0)


func _plant_market_stall(rect: Rect2, stripe_a: Color, stripe_b: Color, label: String) -> void:
	var wood := _color_mat(Color(0.34, 0.23, 0.14), 0.90)
	var counter := _crate_wood_mat
	var mat_a := _color_mat(stripe_a, 0.88)
	var mat_b := _color_mat(stripe_b, 0.88)
	# 四角立柱（前柱略矮制造自然前倾遮阳棚）
	var posts: Array = [
		{"x": rect.position.x + 6.0, "y": rect.position.y + 6.0, "h": 2.15},
		{"x": rect.end.x - 6.0, "y": rect.position.y + 6.0, "h": 2.15},
		{"x": rect.position.x + 6.0, "y": rect.end.y - 6.0, "h": 1.82},
		{"x": rect.end.x - 6.0, "y": rect.end.y - 6.0, "h": 1.82},
	]
	for p in posts:
		_solid_box(Rect2(float(p["x"]) - 3.5, float(p["y"]) - 3.5, 7.0, 7.0), float(p["h"]), wood)
	# 货台柜体 + 突出木台面
	var table_r := Rect2(rect.position.x + 6.0, rect.position.y + 10.0, rect.size.x - 12.0, rect.size.y - 24.0)
	_solid_box(table_r, 0.72, wood)
	_solid_box(table_r.grow(4.0), 0.08, counter, 0.72)
	# 5 条红白/青白交替斜布篷
	var stripe_n := 5
	var sw := (rect.size.x + 12.0) / float(stripe_n)
	var canopy_d := (rect.size.y + 14.0) * PIXEL_SIZE
	for i in stripe_n:
		var sx := rect.position.x - 6.0 + sw * (float(i) + 0.5)
		var strip := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sw * PIXEL_SIZE * 0.98, 0.06, canopy_d)
		strip.mesh = bm
		strip.material_override = mat_a if (i % 2 == 0) else mat_b
		strip.position = Vector3(sx * PIXEL_SIZE, 2.02, rect.get_center().y * PIXEL_SIZE)
		strip.rotation_degrees.x = 14.0
		add_child(strip)
	_tag3d(Vector2(rect.get_center().x, rect.position.y), label, true, 2.55)


func _plant_bench(at: Vector2, yaw_deg := 0.0) -> void:
	_ensure_3d_prop_mats()
	var root := Node3D.new()
	root.position = _w(at)
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var seat := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(1.15, 0.09, 0.36)
	seat.mesh = sm
	seat.material_override = _crate_wood_mat
	seat.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(seat)
	for lx in [-0.44, 0.44]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.11, 0.42, 0.32)
		leg.mesh = lm
		leg.material_override = _crate_trim_mat
		leg.position = Vector3(lx, 0.21, 0.0)
		root.add_child(leg)


func _build_courtyard_details() -> void:
	# 填补巷南空地、南横街北侧矩形空地与屋旁裸土区：花坛、灌木、城内大树、晾衣绳与矮木栅栏
	var wall_tex := load("res://assets/city/alley-wall.png") as Texture2D
	var bush_tex := load("res://assets/forest/octo-bush-0.png") as Texture2D
	var tree_tex := load("res://assets/trees/ashpine-preview.png") as Texture2D
	var laundry_tex := load("res://assets/city/winlu/laundry.png") as Texture2D
	var grass_tex := load("res://assets/hd2d_forest/grass_moss.png") as Texture2D
	var stone_rim := _triplanar_mat(wall_tex, 1.3, Color(0.76, 0.74, 0.72), 0.92)
	var soil_mat := _triplanar_mat(grass_tex, 0.9, Color(0.44, 0.54, 0.38), 0.95) if grass_tex != null else _color_mat(Color(0.24, 0.32, 0.20), 0.95)
	var fence_mat := _color_mat(Color(0.36, 0.25, 0.16), 0.90)

	# 1) 石砌花坛（巷南空地、南横街北侧东西两块空地）
	var planters: Array[Rect2] = [
		Rect2(96.0, 622.0, 176.0, 128.0),
		Rect2(436.0, 1184.0, 120.0, 48.0),
		Rect2(724.0, 1184.0, 120.0, 48.0),
	]
	for pr in planters:
		_solid_box(pr, 0.30, stone_rim)
		_solid_box(pr.grow(-7.0), 0.34, soil_mat)
		# 花坛内种灌木
		if bush_tex != null:
			var bx := pr.position.x + 28.0
			while bx < pr.end.x - 16.0:
				var bs := Sprite3D.new()
				bs.texture = bush_tex
				bs.pixel_size = PIXEL_SIZE * 42.0 / float(bush_tex.get_width())
				bs.centered = false
				bs.offset = actor_offset(bush_tex)
				bs.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				bs.shaded = true
				bs.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
				bs.position = _w(Vector2(bx, pr.get_center().y)) + Vector3(0.0, 0.32, 0.0)
				add_child(bs)
				bx += 42.0
	# 巷南空地种一棵城内绿树 + 晾衣绳 + 木围栏，彻底消灭西侧大片光秃土块
	if tree_tex != null:
		for tp in [Vector2(182.0, 722.0), Vector2(1188.0, 742.0), Vector2(1214.0, 1168.0)]:
			var ts := Sprite3D.new()
			ts.texture = tree_tex
			ts.pixel_size = PIXEL_SIZE * 112.0 / float(tree_tex.get_width())
			ts.centered = false
			ts.offset = actor_offset(tree_tex)
			ts.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ts.shaded = true
			ts.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			ts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			ts.rotation_degrees.x = -5.0
			ts.position = _w(tp)
			add_child(ts)
	if laundry_tex != null:
		for lp in [Vector2(298.0, 650.0), Vector2(1136.0, 916.0)]:
			var ls := Sprite3D.new()
			ls.texture = laundry_tex
			ls.pixel_size = PIXEL_SIZE * 68.0 / float(laundry_tex.get_width())
			ls.centered = false
			ls.offset = actor_offset(laundry_tex)
			ls.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			ls.shaded = true
			ls.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			ls.position = _w(lp)
			add_child(ls)
	# 巷南院落矮木栅栏
	_solid_box(Rect2(72.0, 782.0, 224.0, 8.0), 0.14, fence_mat, 0.56)
	_solid_box(Rect2(72.0, 782.0, 224.0, 8.0), 0.10, fence_mat, 0.28)
	for fx in [76.0, 128.0, 182.0, 236.0, 290.0]:
		_solid_box(Rect2(fx - 3.5, 780.0, 7.0, 12.0), 0.78, fence_mat)
	# 城内墙角点缀灌木，柔和石墙与地面的硬直角
	if bush_tex != null:
		var wall_bushes: Array[Vector2] = [
			Vector2(76.0, 1478.0), Vector2(468.0, 1478.0), Vector2(812.0, 1478.0),
			Vector2(1196.0, 1478.0), Vector2(448.0, 38.0), Vector2(832.0, 38.0),
			Vector2(92.0, 846.0), Vector2(1204.0, 514.0),
		]
		for bp in wall_bushes:
			var bs := Sprite3D.new()
			bs.texture = bush_tex
			bs.pixel_size = PIXEL_SIZE * 46.0 / float(bush_tex.get_width())
			bs.centered = false
			bs.offset = actor_offset(bush_tex)
			bs.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			bs.shaded = true
			bs.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			bs.position = _w(bp)
			add_child(bs)


func _build_campfire() -> void:
	var frames := SpriteFrames.new()
	frames.add_animation("burn")
	frames.set_animation_speed("burn", 5.0)
	frames.set_animation_loop("burn", true)
	var first: Texture2D = null
	for i in 3:
		var tex := load("res://assets/city/winlu/campfire-%d.png" % i) as Texture2D
		if first == null:
			first = tex
		frames.add_frame("burn", tex)
	var root := Node3D.new()
	root.position = _w(CAMPFIRE)
	add_child(root)
	_campfire_spr = AnimatedSprite3D.new()
	_campfire_spr.sprite_frames = frames
	_campfire_spr.pixel_size = PIXEL_SIZE * 1.4
	_campfire_spr.centered = false
	_campfire_spr.offset = actor_offset(first)
	_campfire_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_campfire_spr.shaded = false
	_campfire_spr.play("burn")
	root.add_child(_campfire_spr)
	root.add_child(make_blob_shadow(0.9))
	# 篝火地面暖红光池 + 上升火星粒子
	var pool := MeshInstance3D.new()
	var ppm := PlaneMesh.new()
	ppm.size = Vector2(3.8, 3.8)
	pool.mesh = ppm
	var pmat := StandardMaterial3D.new()
	pmat.albedo_texture = _get_soft_glow_tex()
	pmat.albedo_color = Color(1.0, 0.56, 0.18, 0.42)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pool.material_override = pmat
	pool.position = Vector3(0.0, 0.02, 0.0)
	root.add_child(pool)
	var sparks := CPUParticles3D.new()
	sparks.position = Vector3(0.0, 0.35, 0.0)
	sparks.amount = 16
	sparks.lifetime = 1.65
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sparks.emission_sphere_radius = 0.28
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 22.0
	sparks.gravity = Vector3(0.0, 0.15, 0.0)
	sparks.initial_velocity_min = 0.65
	sparks.initial_velocity_max = 1.15
	sparks.scale_amount_min = 0.7
	sparks.scale_amount_max = 1.3
	var sqm := QuadMesh.new()
	sqm.size = Vector2(0.075, 0.075)
	var smat := StandardMaterial3D.new()
	smat.albedo_texture = _get_soft_glow_tex()
	smat.albedo_color = Color(1.0, 0.70, 0.24, 0.92)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	sqm.surface_set_material(0, smat)
	sparks.mesh = sqm
	root.add_child(sparks)
	_campfire_light = _add_light(_w(CAMPFIRE) + Vector3(0.0, 1.05, 0.0), Color(1.0, 0.56, 0.20), _campfire_base_energy, 7.2)


# ==============================================================================
# 4. 角色：卡兹（格子寻路 + WASD）、小巷 NPC 与动作
# ==============================================================================

func _build_player() -> void:
	player = Node3D.new()
	add_child(player)
	_kaz_walk = _make_walk_sprite()
	_kaz_walk.name = "Walk"
	player.add_child(_kaz_walk)
	player.add_child(make_blob_shadow(0.68))
	var start: Vector2 = SPAWN
	if get_tree().has_meta("city_return_at"):
		start = get_tree().get_meta("city_return_at")
		get_tree().remove_meta("city_return_at")
	_kaz_px = start
	_grid = _build_city_grid()
	_kaz_snap()
	_kaz_sync()


func _build_marker() -> void:
	# 点地目标标记：金色扁圆片，始终不受光照影响
	_marker = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 0.02
	_marker.mesh = cyl
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.95, 0.82, 0.35, 0.9)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker.material_override = m
	_marker.visible = false
	add_child(_marker)


func _make_walk_sprite() -> AnimatedSprite3D:
	var sf := SpriteFrames.new()
	var offset := Vector2.ZERO
	var first := true
	for dir_name in DIRS:
		sf.add_animation(dir_name)
		sf.set_animation_loop(dir_name, true)
		sf.set_animation_speed(dir_name, 0.0)
		for i in FRAME_COUNT:
			var tex := load("res://assets/kaz-green/walk/walk-%s-%d.png" % [dir_name, i]) as Texture2D
			if first:
				offset = actor_offset(tex)
				first = false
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


func _kaz_teleport(at: Vector2) -> void:
	_kaz_px = at
	_kaz_target = at
	_kaz_moving = false
	_kaz_path.clear()
	_kaz_sync()


func _kaz_snap() -> void:
	if _grid == null:
		return
	var c := _grid.nearest_passable(_grid.world_to_cell(_kaz_px))
	_kaz_px = _grid.cell_center(c)


func _kaz_sync() -> void:
	player.position = _w(_kaz_px)


func _kaz_free(p: Vector2) -> bool:
	return _grid == null or _grid.is_passable_world(p)


func _kaz_walk_to(where: Vector2) -> void:
	if _grid == null:
		return
	var start := _grid.world_to_cell(_kaz_px)
	var goal := _grid.nearest_passable(_grid.world_to_cell(where))
	# _kaz_target 记录「最终目的地」，供剧情等待判断是否到达
	_kaz_target = _grid.cell_center(goal)
	_kaz_path = _grid.find_path(start, goal)
	_kaz_path_i = 0
	if _kaz_path.is_empty():
		_kaz_moving = false
		return
	# 已在起点，从下一格开始
	if _kaz_path.size() > 1:
		_kaz_path_i = 1
	_kaz_moving = _kaz_px.distance_to(_grid.cell_center(_kaz_path[_kaz_path_i])) > 1.0 or _kaz_path_i < _kaz_path.size() - 1


func _kaz_update(delta: float) -> void:
	if _kaz_frozen:
		return
	var dir := _read_move_keys() if _input_enabled else Vector2.ZERO
	if dir != Vector2.ZERO:
		# 键盘优先：打断点地路径，按格子逐轴滑动
		_kaz_path.clear()
		_kaz_moving = false
		_pending_kind = ""
		_pending_interact = {}
		var step := dir * KAZ_SPEED * delta
		var nx := _kaz_px + Vector2(step.x, 0.0)
		if _kaz_free(nx):
			_kaz_px = nx
		var ny := _kaz_px + Vector2(0.0, step.y)
		if _kaz_free(ny):
			_kaz_px = ny
		_kaz_px = _kaz_px.clamp(_kaz_bounds.position, _kaz_bounds.end)
		if not _kaz_hold:
			_kaz_face_vec(dir)
		_kaz_anim(step.length())
	elif _kaz_moving:
		_kaz_path_step(delta)
	else:
		_kaz_idle()
	_kaz_sync()


func _kaz_path_step(delta: float) -> void:
	if _grid == null or _kaz_path.is_empty() or _kaz_path_i >= _kaz_path.size():
		_kaz_moving = false
		_kaz_idle()
		return
	var goal := _grid.cell_center(_kaz_path[_kaz_path_i])
	var to := goal - _kaz_px
	if to.length() <= 1.5:
		_kaz_px = goal
		if _kaz_path_i >= _kaz_path.size() - 1:
			_kaz_moving = false
			_kaz_idle()
			return
		_kaz_path_i += 1
		to = _grid.cell_center(_kaz_path[_kaz_path_i]) - _kaz_px
	var step := to.limit_length(KAZ_SPEED * delta)
	_kaz_px += step
	if not _kaz_hold:
		_kaz_face_vec(step)
	_kaz_anim(step.length())


func _kaz_anim(dist: float) -> void:
	_kaz_carry += dist
	while _kaz_carry >= KAZ_STRIDE:
		_kaz_carry -= KAZ_STRIDE
		_kaz_frame = (_kaz_frame + 1) % FRAME_COUNT
	if _kaz_walk != null:
		_kaz_walk.frame = _kaz_frame


func _kaz_idle() -> void:
	_kaz_carry = 0.0
	_kaz_frame = 0
	if _kaz_walk != null:
		_kaz_walk.frame = 0


func _kaz_face(dir_name: String) -> void:
	if not DIRS.has(dir_name):
		return
	_kaz_facing = dir_name
	if _kaz_walk != null:
		_kaz_walk.animation = dir_name
		_kaz_walk.frame = _kaz_frame


func _kaz_face_vec(v: Vector2) -> void:
	if v.length_squared() < 0.0001:
		return
	# 屏幕右是东，屏幕下是南（px 的 +y 即世界 +z）
	var step := roundi(atan2(v.y, v.x) / (PI / 4.0))
	var index := ((step % 8) + 8) % 8
	_kaz_face(DIRS[index])


func _read_move_keys() -> Vector2:
	var d := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		d.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		d.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		d.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		d.y += 1.0
	return d.normalized()


func _script_walk(to: Vector2, then: Callable) -> void:
	_kaz_frozen = false
	_walk_then = then
	_walk_wait = true
	_walk_retries = 0
	_kaz_walk_to(to)


func _plant_alley_standoff() -> void:
	_coat_nodes.clear()
	if PartyData.has_member("elan"):
		return
	for at in ALLEY_COATS:
		var node := _npc_node("res://assets/blackcoat-south.png", at)
		if node != null:
			_coat_nodes.append(node)
	_elan_node = _npc_node("res://assets/elan-maid/north.png", ALLEY_ELAN)


func _npc_node(path: String, at: Vector2, scale_mul := ACTOR_SCALE) -> Node3D:
	var tex := _load_pixel_tex(path)
	if tex == null:
		return null
	var node := Node3D.new()
	node.position = _w(at)
	var body := _actor_sprite(tex, scale_mul)
	body.name = "Body"
	node.add_child(body)
	node.add_child(make_blob_shadow(0.56))
	add_child(node)
	return node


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


func _actor_sprite(tex: Texture2D, scale_mul := ACTOR_SCALE) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = PIXEL_SIZE * scale_mul
	s.centered = false
	s.offset = actor_offset(tex)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = true
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	s.rotation_degrees.x = -6.0
	return s


func _build_town_npcs() -> void:
	# 落地 6 位常驻城镇 NPC 并注册所有城镇可交互热点（NPC + 公告板 + 营火 + 武器店 + 黑市）
	_town_npcs.clear()
	_interactables.clear()
	_speaker_pos_map.clear()
	for spec in TOWN_NPC_SPECS:
		var at: Vector2 = spec["at"]
		var node := _npc_node(spec["tex"], at, float(spec.get("scale", ACTOR_SCALE)))
		if node == null:
			continue
		var entry := {
			"id": spec["id"],
			"name": spec["name"],
			"node": node,
			"at": at,
			"stand": spec["stand"],
			"radius": 34.0,
		}
		_town_npcs.append(entry)
		_interactables.append(entry)
		_speaker_pos_map[spec["name"]] = node.global_position
	# 设施交互热点
	_interactables.append({
		"id": "notice_board", "name": "悬赏公告板", "node": null,
		"at": NOTICE_BOARD.get_center(), "stand": Vector2(NOTICE_BOARD.get_center().x, NOTICE_BOARD.end.y + 30.0),
		"radius": 48.0,
	})
	_interactables.append({
		"id": "campfire", "name": "广场营火", "node": null,
		"at": CAMPFIRE, "stand": CAMPFIRE + Vector2(0.0, 44.0),
		"radius": 34.0,
	})
	_interactables.append({
		"id": "weapon_shop", "name": "武器店", "node": null,
		"at": WEAPON.get_center(), "stand": _door_for(WEAPON),
		"rect": WEAPON.grow(10.0), "radius": 0.0,
	})
	_interactables.append({
		"id": "black_market", "name": "黑市 · 旧货行", "node": null,
		"at": BLACK.get_center(), "stand": _door_for(BLACK),
		"rect": BLACK.grow(10.0), "radius": 0.0,
	})
	_interactables.append({
		"id": "old_well", "name": "旧水井", "node": null,
		"at": WELL.get_center(), "stand": _door_for(WELL),
		"rect": WELL.grow(14.0), "radius": 0.0,
	})
	_speaker_pos_map["悬赏公告板"] = _w(NOTICE_BOARD.get_center())
	_speaker_pos_map["武器店老板"] = _w(Vector2(WEAPON.get_center().x, WEAPON.end.y))
	_speaker_pos_map["黑市伙计"] = _w(Vector2(BLACK.get_center().x, BLACK.end.y))


func _pick_interactable(point: Vector2) -> Dictionary:
	for item in _interactables:
		if item.has("rect"):
			var r: Rect2 = item["rect"]
			if r.has_point(point):
				return item
		else:
			var at: Vector2 = item["at"]
			if point.distance_to(at) <= float(item["radius"]):
				return item
	return {}


func _approach_interactable(item: Dictionary) -> void:
	_pending_kind = ""
	_pending_interact = item
	var stand: Vector2 = item["stand"]
	_kaz_walk_to(stand)
	_marker.position = _w(stand) + Vector3(0.0, 0.02, 0.0)
	_marker.visible = true


func _run_interactable(item: Dictionary) -> void:
	var id: String = item["id"]
	var target_at: Vector2 = item["at"]
	var delta := target_at - _kaz_px
	if absf(delta.x) > absf(delta.y):
		_kaz_face("east" if delta.x > 0.0 else "west")
	else:
		_kaz_face("south" if delta.y > 0.0 else "north")
	var npc_node: Node3D = item.get("node", null)
	if npc_node != null and is_instance_valid(npc_node):
		_nod3d(npc_node, 2.5)
	match id:
		"gate_guard_l", "gate_guard_r":
			_say("金狮守卫", "奉团长之命，通往上城区的城门暂行戒严。下城佣兵没有通行令不得入内。", func():
				_say("金狮守卫", "城北的灰松林最近魔物闹得凶，想赚赏金去佣兵工会接活吧。", Callable())
			)
		"north_guard":
			_say("北门哨兵·赫德", "出了这道北门就是灰松林官道。最近林子里的灰狼和哥布林不安分，出门记得备好伤药。", func():
				_say("北门哨兵·赫德", "往南顺着石板大道直走是中央广场，佣兵工会在东南边。", Callable())
			)
		"fishbuyer":
			_say("鱼贩·老巴克", "今早灰松林水潭那边水雾太大，鱼商没送来新货，摊子上只剩几筐腌银鱼啦。", func():
				_say("鱼贩·老巴克", "小伙子要是顺路在林子里钓到新鲜银鳞鱼，记得先拿来我这儿估价！", Callable())
			)
		"lion_merc":
			if PartyData.guild_standoff_done:
				_say("金狮佣兵·奥斯", "刚才工会里动静可不小啊……灰烬团就你们几个人，胆子倒真不小。", Callable())
			else:
				_say("金狮佣兵·奥斯", "佣兵工会就在东边。不过高星悬赏早被我们金狮团接得差不多了，小团就先从清林子干起吧。", Callable())
		"raven_scout":
			_say("黑市放风人", "嘘——小声点。这排旧货行白天不开正门，真家伙要等入夜听暗号才放行。", func():
				_say("黑市放风人", "对了，西边死胡同的旧水井最近半夜老传出铁器刮石头的响声，别乱凑过去。", Callable())
			)
		"notice_board":
			_say("悬赏公告板", "【洛城悬赏栏】1. 灰松林清剿哥布林斥候（佣兵工会核发）  2. 上城区城门戒严令（金狮团署）", func():
				_say("悬赏公告板", "角落还压着一张泛黄旧启事：『寻人——城西老井附近若有异动，速报工会值守。』", Callable())
			)
		"campfire":
			_line("温暖的木柴火光驱散了黄昏的寒意。")
		"weapon_shop":
			_say("武器店老板", "门板后面传来打铁声：「新一批精钢长剑还在淬火，过阵子再来挑货吧！」", Callable())
		"black_market":
			_say("黑市伙计", "门缝里递出一句低语：「生面孔？没带夜鸦的信物，今天不做买卖。」", Callable())
		"old_well":
			_say("卡兹", "生锈的铁栅栏被人撬开了，绳梯直通井底……下面应该连着洛城的旧下水道。", func():
				_say("卡兹", "先回佣兵工会打听清楚再下去探查吧。", Callable())
			)


## 角色上真正做位移／弹跳的可视节点（动作精灵优先，其次本体）
func _visual(node: Node3D) -> Node3D:
	for child_name in ["Pose", "Body", "Walk"]:
		var c := node.get_node_or_null(child_name)
		if c != null and c is Node3D:
			return c as Node3D
	return node


func _alley_pose(actor: Variant, folder: String) -> void:
	if actor == null or not is_instance_valid(actor):
		push_error("小巷动作缺少角色：%s" % folder)
		return
	var frames := SpriteFrames.new()
	frames.add_animation("pose")
	frames.set_animation_loop("pose", false)
	frames.set_animation_speed("pose", 8.0)
	var first: Texture2D = null
	for i in 8:
		var path := "%s/%d.png" % [folder, i]
		if not ResourceLoader.exists(path):
			push_error("小巷动作素材缺失：%s" % path)
			return
		var tex := load(path) as Texture2D
		if tex == null:
			push_error("小巷动作素材加载失败：%s" % path)
			return
		if first == null:
			first = tex
		frames.add_frame("pose", tex)
	_alley_clear_pose(actor)
	var originals: Array = []
	for child in actor.get_children():
		if child is SpriteBase3D and (child as SpriteBase3D).visible:
			originals.append(child)
			(child as SpriteBase3D).visible = false
	var sprite := AnimatedSprite3D.new()
	sprite.name = "Pose"
	sprite.sprite_frames = frames
	sprite.pixel_size = PIXEL_SIZE * ACTOR_SCALE
	sprite.centered = false
	sprite.offset = actor_offset(first)
	sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sprite.shaded = true
	sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	sprite.rotation_degrees.x = -6.0
	actor.add_child(sprite)
	_alley_poses[actor] = {"sprite": sprite, "originals": originals}
	sprite.play("pose")


func _alley_clear_pose(actor: Variant) -> void:
	if not _alley_poses.has(actor):
		return
	var pose: Dictionary = _alley_poses[actor]
	var spr = pose["sprite"]
	if is_instance_valid(spr):
		spr.queue_free()
	for o in pose["originals"]:
		if is_instance_valid(o):
			o.visible = true
	_alley_poses.erase(actor)


func _alley_clear_all_poses() -> void:
	for actor in _alley_poses.keys():
		_alley_clear_pose(actor)


func _face_elan_toward_kaz() -> void:
	_kaz_face("west")
	_kaz_hold = true
	if _elan_node == null or not is_instance_valid(_elan_node):
		return
	var body := _elan_node.get_node_or_null("Body") as Sprite3D
	var tex := load("res://assets/elan-maid/east.png") as Texture2D
	if body != null and tex != null:
		body.texture = tex
		body.offset = actor_offset(tex)


func _animate_coat_flee(node: Node3D) -> void:
	for child in node.get_children():
		child.queue_free()
	var sf := SpriteFrames.new()
	sf.add_animation("east")
	sf.set_animation_speed("east", 8.0)
	sf.set_animation_loop("east", true)
	var first: Texture2D = null
	for i in 4:
		var path := "res://assets/blackcoat/walk-east-%d.png" % i
		if ResourceLoader.exists(path):
			var tex := load(path) as Texture2D
			if first == null:
				first = tex
			sf.add_frame("east", tex)
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = sf
	spr.pixel_size = PIXEL_SIZE * ACTOR_SCALE
	spr.centered = false
	spr.offset = actor_offset(first)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -6.0
	node.add_child(spr)
	spr.play("east")
	var tw := create_tween()
	tw.tween_property(node, "position", node.position + Vector3(420.0 * PIXEL_SIZE, 0.0, 0.0), 1.0)
	tw.tween_callback(func() -> void:
		if is_instance_valid(node):
			node.visible = false
	)


# ==============================================================================
# 5. 小巷相遇剧情、战斗衔接
# ==============================================================================

func _start_alley_event() -> void:
	_scripted = true
	_kaz_frozen = true
	_marker.visible = false
	_emote3d(player, "alert", 1.1)
	_bounce3d(player, 9.0)
	_say("卡兹", "（心想）怎么有打斗声？过去看看。", func(): _script_walk(ALLEY_LOOK, Callable(self, "_alley_after_look")))


func _alley_after_look() -> void:
	_kaz_frozen = true
	_kaz_face("west")
	_alley_pose(player, "res://assets/kaz-green/anim-cross-arms-west")
	_emote3d(player, "question", 1.2)
	_say("卡兹", "（心想）穿着侍女服却使着宫廷剑术？这背后肯定有隐情……先过去看看再说。", func():
		_alley_clear_pose(player)
		_script_walk(ALLEY_STAND, Callable(self, "_alley_pre_fight"))
	)


func _alley_pre_fight() -> void:
	_kaz_frozen = true
	_kaz_face("north")
	_alley_pose(player, "res://assets/kaz-green/anim-draw-sword-north")
	_lunge3d(player, Vector2.UP, 6.0)
	_say("卡兹", "几个人打一个？我来帮你！", func():
		_alley_pose(_elan_node, "res://assets/elan-maid/anim-raise-sword-north")
		_nod3d(_elan_node, 2.5)
		_say("金发女人", "谢谢。但是小心，他们怕是要动真格的了。", func():
			if not _coat_nodes.is_empty():
				_emote3d(_coat_nodes[0], "alert", 1.0)
				_shake3d(_coat_nodes[0], 2.0)
			_say("黑衣人小弟", "老大，我们时间拖太久，把人引过来了！", func():
				if _coat_nodes.size() > 1:
					_emote3d(_coat_nodes[1], "anger", 1.0)
					_lunge3d(_coat_nodes[1], Vector2.DOWN, 6.0)
				_say("黑衣人", "看来不能留手，得速战速决了。", _open_alley_battle)
			)
		)
	)


func _open_alley_battle() -> void:
	if _talk_open:
		_talk_open = false
		_talk_next = Callable()
		_talk_bubble.hide_bubble()
	_in_battle = true
	_kaz_frozen = true
	_set_field_hidden(true)
	_switch_bgm(true)
	if not _battle.is_connected("finished", _on_alley_battle_finished):
		_battle.connect("finished", _on_alley_battle_finished)
	_battle.call("open_alley_fight")


func _set_field_hidden(hidden: bool) -> void:
	if hidden:
		_battle_hidden.clear()
		var nodes: Array = [player, _elan_node, _quest, _toast, _talk]
		nodes.append_array(_coat_nodes)
		for entry in _town_npcs:
			nodes.append(entry["node"])
		nodes.append_array(_map_labels)
		for node in nodes:
			if node != null and is_instance_valid(node):
				_battle_hidden.append({"node": node, "visible": node.visible})
				node.visible = false
	else:
		for entry in _battle_hidden:
			if is_instance_valid(entry["node"]):
				entry["node"].visible = entry["visible"]
		_battle_hidden.clear()
	if _marker != null:
		_marker.visible = false


func _on_alley_battle_finished(result: String) -> void:
	_in_battle = false
	_battle.visible = false
	_switch_bgm(false)
	_set_field_hidden(false)
	if result != "win":
		_alley_clear_all_poses()
		_scripted = false
		_kaz_frozen = false
		_line("先撤出去再想办法。" if result == "flee" else "还不是对手……")
		return
	_flee_coats_then_join()


func _flee_coats_then_join() -> void:
	_alley_pose(_elan_node, "res://assets/elan-maid/anim-raise-sword-north")
	_say("金发女人", "告诉他，我是不会回去的。", func():
		_say("黑衣人", "小姐，那位大人不会就此罢手的。", func():
			if _coat_nodes.size() > 1:
				_alley_pose(_coat_nodes[1], "res://assets/blackcoat/anim-point-south")
				_emote3d(_coat_nodes[1], "anger", 1.1)
				_lunge3d(_coat_nodes[1], Vector2.DOWN, 6.0)
			_say("黑衣人", "佣兵，我记住你的脸了。", func():
				_emote3d(_elan_node, "sweat", 1.15)
				_say("伊兰", "（心想）连他也一起被盯上了……这下麻烦了", func():
					_alley_pose(player, "res://assets/kaz-green/anim-cross-arms-north")
					_nod3d(player, 2.5)
					_say("卡兹", "没办法，长这张帅脸，走到哪都容易被记住。", _run_coats_off)
				)
			)
		)
	)


func _run_coats_off() -> void:
	_alley_clear_all_poses()
	_face_elan_toward_kaz()
	for node in _coat_nodes:
		if node == null or not is_instance_valid(node):
			continue
		_animate_coat_flee(node)
	get_tree().create_timer(1.1).timeout.connect(_alley_join_talk, CONNECT_ONE_SHOT)


func _alley_join_talk() -> void:
	_alley_pose(_elan_node, "res://assets/elan-maid/anim-bow-east")
	_say("伊兰", "谢谢你，但是我从地道仓促溜出来，手上没有钱，也无处可去。", func():
		_alley_clear_pose(_elan_node)
		_say("伊兰", "看起来你是佣兵？我会些剑术，可以帮你干活。", func():
			_say("卡兹", "（心想）她虽然身无分文但身手不差，最近魔物灾害越来越频繁，正好想扩充些人手。而且穿着侍女服却有这身剑术，这背后肯定有隐情……", func():
				_say("卡兹", "没问题。那帮人记住了我的脸，我们已经是一条船上的人了。", func():
					_alley_pose(player, "res://assets/kaz-green/anim-cross-arms-west")
					_emote3d(player, "question", 1.1)
					_say("卡兹", "那么他们为什么抓你？", func():
						_emote3d(_elan_node, "ellipsis", 1.15)
						_say("伊兰", "对不起，这个我不能说。", func():
							_alley_clear_pose(player)
							_nod3d(player, 3.0)
							_say("卡兹", "没事，当佣兵谁还没几个秘密。我是卡兹，灰烬团团长，虽然团里目前只有我一个，哈哈。", func():
								_alley_pose(_elan_node, "res://assets/elan-maid/anim-bow-east")
								_say("伊兰", "我是伊兰。请多指教，卡兹团长。", func():
									_alley_clear_pose(_elan_node)
									_bounce3d(player, 6.0)
									_say("卡兹", "叫我卡兹就好。欢迎加入。", _finish_alley_event)
								)
							)
						)
					)
				)
			)
		)
	)


func _finish_alley_event() -> void:
	_alley_clear_all_poses()
	_alley_done = true
	_scripted = false
	_kaz_hold = false
	_kaz_frozen = false
	if _elan_node != null and is_instance_valid(_elan_node):
		_elan_node.visible = false
	PartyData.gain("elan", true)
	_grid = _build_city_grid()
	_kaz_snap()
	_refresh_quest()
	_line("带伊兰回家安顿一下。")


# ==============================================================================
# 6. 3D 动作与表情（与 forest / home 同款：Tween 作用在可视节点上）
# ==============================================================================

func _emote3d(actor: Node3D, kind: String, duration := 1.1) -> void:
	if actor == null or not is_instance_valid(actor):
		return
	var key: String = UiFeedback._resolve_emote_key(kind)
	var tex: Texture2D = UiFeedback._get_emote_texture(key)
	if tex == null:
			return
	var old := actor.get_node_or_null("_Emote3D")
	if old != null:
		old.queue_free()
	var spr := Sprite3D.new()
	spr.name = "_Emote3D"
	spr.texture = tex
	spr.pixel_size = PIXEL_SIZE * 1.15
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = false
	spr.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spr.no_depth_test = true
	spr.render_priority = 24
	spr.position = Vector3(0.32, 1.92, 0.0)
	spr.scale = Vector3.ONE * 0.45
	spr.modulate.a = 0.0
	actor.add_child(spr)
	var hold := maxf(duration - 0.36, 0.25)
	var tw := create_tween()
	tw.tween_property(spr, "modulate:a", 1.0, 0.08)
	tw.parallel().tween_property(spr, "scale", Vector3.ONE * 1.18, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(spr, "position:y", 2.08, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(spr, "scale", Vector3.ONE, 0.08)
	tw.tween_interval(hold)
	tw.tween_property(spr, "modulate:a", 0.0, 0.16)
	tw.tween_callback(func() -> void:
		if is_instance_valid(spr):
			spr.queue_free()
	)


func _bounce3d(node: Node3D, px_h := 8.0) -> void:
	if node == null or not is_instance_valid(node):
			return
	var vis := _visual(node)
	var y0 := vis.position.y
	var tw := create_tween()
	tw.tween_property(vis, "position:y", y0 + px_h * PIXEL_SIZE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(vis, "position:y", y0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _nod3d(node: Node3D, px_d := 3.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	var vis := _visual(node)
	var y0 := vis.position.y
	var tw := create_tween()
	tw.tween_property(vis, "position:y", y0 - px_d * PIXEL_SIZE, 0.08)
	tw.tween_property(vis, "position:y", y0, 0.10)


func _shake3d(node: Node3D, px_amp := 2.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	var vis := _visual(node)
	var x0 := vis.position.x
	var a := px_amp * PIXEL_SIZE
	var tw := create_tween()
	for dx in [a, -a, a * 0.7, -a * 0.7, 0.0]:
		tw.tween_property(vis, "position:x", x0 + dx, 0.045)


func _lunge3d(node: Node3D, dir_px: Vector2, dist_px := 7.0) -> void:
	if node == null or not is_instance_valid(node):
		return
	var vis := _visual(node)
	var base := vis.position
	var d := Vector3(dir_px.x, 0.0, dir_px.y).normalized() * dist_px * PIXEL_SIZE
	var tw := create_tween()
	tw.tween_property(vis, "position", base + d, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(vis, "position", base, 0.12)


# ==============================================================================
# 7. 格子碰撞、门口与地点触发
# ==============================================================================

func _build_city_grid() -> WalkGrid:
	var g := WalkGrid.new()
	g.setup(Vector2(0.0, 0.0), Vector2(MAP_W, WALL_Y), false)
	# 路缘外扩一格半，可贴着视觉路边走。
	for rect in WALKABLE:
		g.fill_rect(rect.grow(24.0), true)
	# 建筑/巷墙整块实心，避免墙点链留缝。
	for rect in [WEAPON, BLACK, GUILD, BASE]:
		g.fill_rect(rect, false)
	for house in HOUSES:
		g.fill_rect(house, false)
	g.fill_rect(Rect2(20.0, WALL_Y, MAP_W - 40.0, 40.0), false)
	for r in _alley_wall_rects():
		g.fill_rect(r, false)
	# 井盖本体不可踩；南侧门口放行。
	g.fill_rect(WELL.grow(-8.0), false)
	# 道具 / 巷内 NPC / 营火
	for spec in PROPS:
		var br: float = spec["br"]
		if br <= 0.0:
			continue
		var at: Vector2 = spec["at"]
		g.stamp_circle(at, br, false)
	if not PartyData.has_member("elan"):
		for at in ALLEY_COATS:
			g.stamp_circle(at, 14.0, false)
		g.stamp_circle(ALLEY_ELAN, 14.0, false)
	g.stamp_circle(CAMPFIRE, 18.0, false)
	# 广场设施（公告板、杂货摊、鱼摊、长椅、花坛）与常驻城镇 NPC 碰撞
	g.fill_rect(Rect2(96.0, 622.0, 176.0, 128.0), false)
	g.fill_rect(Rect2(436.0, 1184.0, 120.0, 48.0), false)
	g.fill_rect(Rect2(724.0, 1184.0, 120.0, 48.0), false)
	g.stamp_circle(Vector2(548.0, 995.0), 18.0, false)
	g.stamp_circle(Vector2(630.0, 898.0), 18.0, false)
	for spec in TOWN_NPC_SPECS:
		g.stamp_circle(spec["at"], 16.0, false)
	# 门口最后放行，盖过建筑实心与墙点。
	for door_kind in ["guild", "base", "sewer"]:
		var door := _door_for(_rect_for_kind(door_kind))
		g.stamp_circle(door, 36.0, true)
		g.fill_rect(Rect2(door.x - 40.0, door.y - 8.0, 80.0, 48.0), true)
	return g


func _building_at(point: Vector2) -> Dictionary:
	# 工会／家常开；井口交差后才可进；民居、武器店和黑市暂不接入口。
	for kind in ["guild", "base"]:
		var rect := _rect_for_kind(kind)
		if rect.grow(12.0).has_point(point):
			return {"rect": rect, "kind": kind}
	if PartyData.guild_briefed and WELL.grow(12.0).has_point(point):
		return {"rect": WELL, "kind": "sewer"}
	return {}


func _rect_for_kind(kind: String) -> Rect2:
	match kind:
		"guild": return GUILD
		"base": return BASE
		"weapon": return WEAPON
		"black": return BLACK
		"sewer": return WELL
		_:
			if kind.begins_with("house-") and kind.trim_prefix("house-").is_valid_int():
				var index := clampi(kind.trim_prefix("house-").to_int(), 0, HOUSES.size() - 1)
				return HOUSES[index]
	return Rect2()


func _door_for(rect: Rect2) -> Vector2:
	if rect == WELL:
		# 井口从南侧靠近，落在巷内可行走带。
		return Vector2(rect.position.x + rect.size.x * 0.5, mini(rect.end.y + 28.0, ALLEY_PATH.end.y - 12.0))
	return Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y + 38.0)


func _approach_building(rect: Rect2, kind: String) -> void:
	_pending_kind = kind
	_pending_door = _door_for(rect)
	_kaz_walk_to(_pending_door)
	_marker.position = _w(_pending_door) + Vector3(0.0, 0.02, 0.0)
	_marker.visible = true


func _enter_building() -> void:
	var kind := _pending_kind
	_pending_kind = ""
	get_tree().set_meta("city_return_at", _pending_door)
	if kind == "sewer":
		get_tree().change_scene_to_file("res://scenes/sewer.tscn")
		return
	if kind == "base":
		get_tree().change_scene_to_file("res://scenes/home.tscn")
		return
	get_tree().set_meta("interior_kind", kind)
	get_tree().change_scene_to_file("res://scenes/interior.tscn")


func _watch_spots() -> void:
	var at := _kaz_px
	if not _leaving and EXIT.has_point(at):
		_leaving = true
		get_tree().set_meta("stand_at_luo", true)
		get_tree().change_scene_to_file(MAP_SCENE)
		return
	if not _heard and not _alley_done and (ALLEY_MOUTH.has_point(at) or ALLEY.grow(40.0).has_point(at)):
		_heard = true
		_start_alley_event()
		return
	if not _guild_said and GUILD.grow(48.0).has_point(at):
		_guild_said = true
		_line("佣兵工会。任务在这儿交。")
	if not _base_said and BASE.grow(48.0).has_point(at):
		_base_said = true
		if PartyData.has_member("elan") and not PartyData.home_intro_done:
			_line("卡兹的家。先进去安顿伊兰。")
		else:
			_line("卡兹的家。")
	if not _sewer_said and WELL.grow(40.0).has_point(at):
		_sewer_said = true
		if PartyData.guild_briefed:
			_line("小巷尽头的井口。点一下就能下去探查。")
		else:
			_line("小巷尽头的井口。像是通往下水道。")


func _check_pending_door() -> void:
	if not _pending_interact.is_empty() and not _kaz_moving:
		var item := _pending_interact
		var stand: Vector2 = item["stand"]
		_pending_interact = {}
		if _kaz_px.distance_to(stand) < 38.0:
			_run_interactable(item)
		return
	if _pending_kind.is_empty() or _kaz_moving:
		return
	if _kaz_px.distance_to(_pending_door) < 20.0:
		_enter_building()
		return
	_pending_kind = ""
	_line("门口被挡住了，换个位置再试。")


func _update_walk_wait() -> void:
	if not _walk_wait or _kaz_moving:
		return
	var dest := _kaz_target
	if _kaz_px.distance_to(dest) > 20.0 and _walk_retries < 2:
		_walk_retries += 1
		_kaz_walk_to(dest)
		return
	_walk_wait = false
	var then := _walk_then
	_walk_then = Callable()
	if then.is_valid():
		then.call()


# ==============================================================================
# 8. 对话、输入与 HUD
# ==============================================================================

func _build_talk() -> void:
	_talk_bubble = UiFeedback.create_talk_bubble(self, 30, _advance_talk, _font)
	_talk = _talk_bubble.layer


func _speaker_world(who: String) -> Vector3:
	if (who == "伊兰" or who == "金发女人") and _elan_node != null and is_instance_valid(_elan_node):
		return _elan_node.global_position
	if who.begins_with("黑衣人") and not _coat_nodes.is_empty():
		var idx := 0 if who == "黑衣人小弟" else mini(1, _coat_nodes.size() - 1)
		var node: Node3D = _coat_nodes[idx]
		if is_instance_valid(node):
			return node.global_position
	if _speaker_pos_map.has(who):
		return _speaker_pos_map[who]
	return player.global_position


func _say(who: String, line: String, then: Callable) -> void:
	_talk_next = then
	var head := _speaker_world(who) + Vector3(0.0, 1.75, 0.0)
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
		if event is InputEventMouseButton:
			var mb0 := event as InputEventMouseButton
			if mb0.pressed and mb0.button_index == MOUSE_BUTTON_LEFT:
				_advance_talk()
				get_viewport().set_input_as_handled()
		elif event is InputEventKey:
			var k0 := event as InputEventKey
			if k0.pressed and not k0.echo and k0.keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_E]:
				_advance_talk()
				get_viewport().set_input_as_handled()
		return
	if _scripted or _in_battle:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_1:
					_post_on = not _post_on
					if _post_rect != null:
						_post_rect.visible = _post_on
				KEY_2:
					_godrays_on = not _godrays_on
					for r in _godrays:
						r.visible = _godrays_on
				KEY_3:
					_apply_mood(_mood_idx + 1)
				KEY_4, KEY_V:
					_far_cam = not _far_cam
				KEY_C:
					_cam_yaw_deg = 0.0
					_cam_zoom = 1.0
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_zoom = clampf(_cam_zoom - 0.08, 0.78, 1.35)
			get_viewport().set_input_as_handled()
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_zoom = clampf(_cam_zoom + 0.08, 0.78, 1.35)
			get_viewport().set_input_as_handled()
			return
		if not (mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT):
			return
		var p := _screen_to_px(mb.position)
		if not p.is_finite():
			return
		_pending_kind = ""
		_pending_interact = {}
		var building := _building_at(p)
		if not building.is_empty():
			_approach_building(building["rect"], building["kind"])
			get_viewport().set_input_as_handled()
			return
		var interact := _pick_interactable(p)
		if not interact.is_empty():
			_approach_interactable(interact)
			get_viewport().set_input_as_handled()
			return
		if p.y > WALL_Y:
			_line("上城区城门目前戒严，可以向城门金狮守卫打听情况。")
		_kaz_walk_to(p)
		_marker.position = _w(p) + Vector3(0.0, 0.02, 0.0)
		_marker.visible = true
		get_viewport().set_input_as_handled()


func _build_post_fx() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	_post_rect.material = _post_mat
	layer.add_child(_post_rect)


func _build_camera() -> void:
	_camera = Camera3D.new()
	# 27° 长焦微缩镜头 + 移轴景深，还原《八方旅人》手办沙盘纵深感
	_camera.fov = 27.0
	_camera.near = 0.5
	_camera.far = 90.0
	add_child(_camera)
	_camera.make_current()
	_apply_camera(1.0)


func _apply_camera(t: float) -> void:
	if _camera == null or player == null:
		return
	var focus: Vector3 = player.position
	var tx := clampf(focus.x, 0.0, MAP_W * PIXEL_SIZE)
	var tz := clampf(focus.z, 0.0, MAP_H * PIXEL_SIZE)
	# 游玩近景低斜微缩（约 -32°）；高俯视宽视野（约 -48°）。水平角锁死，只留滚轮缩放。
	var yaw_rad := deg_to_rad(_cam_yaw_deg)
	var dist := (12.4 if _far_cam else 10.6) * _cam_zoom
	var height := (14.8 if _far_cam else 7.4) * _cam_zoom
	var off := Vector3(sin(yaw_rad) * dist, height, cos(yaw_rad) * dist)
	var target := Vector3(tx, 0.85, tz)
	var goal := Vector3(tx, 0.0, tz) + off
	_camera.position = goal if t >= 0.99 else _camera.position.lerp(goal, t)
	_camera.look_at(target, Vector3.UP)


func _build_hud() -> void:
	var toast_layer := CanvasLayer.new()
	toast_layer.layer = 12
	add_child(toast_layer)
	_toast = Label.new()
	_toast.add_theme_font_override("font", _font)
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_toast.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.95))
	_toast.add_theme_constant_override("outline_size", 5)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.position = Vector2(40.0, 300.0)
	_toast.size = Vector2(560.0, 48.0)
	_toast.visible = false
	toast_layer.add_child(_toast)

	var quest_layer := CanvasLayer.new()
	quest_layer.layer = 11
	add_child(quest_layer)
	_quest = Label.new()
	_quest.add_theme_font_override("font", _font)
	_quest.add_theme_font_size_override("font_size", 11)
	_quest.add_theme_color_override("font_color", Color(0.96, 0.92, 0.80))
	_quest.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.09, 0.92))
	_quest.add_theme_constant_override("outline_size", 3)
	_quest.position = Vector2(10.0, 38.0)
	_quest.size = Vector2(280.0, 18.0)
	_quest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_quest.visible = false
	quest_layer.add_child(_quest)

	# 底部操作提示放在较低层级，对话与战斗期间自动隐藏，避免与对话框叠字
	_hint = Label.new()
	_hint.position = Vector2(10.0, 338.0)
	_hint.size = Vector2(620.0, 18.0)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_theme_font_override("font", _font)
	_hint.add_theme_font_size_override("font_size", 10)
	_hint.add_theme_color_override("font_color", Color(0.95, 0.90, 0.76, 0.88))
	_hint.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.92))
	_hint.add_theme_constant_override("outline_size", 3)
	_hint.text = "左键点地／点NPC与建筑互动 · WASD · [1]后期 [2]光柱 [3]昼夜 [4]视角 滚轮缩放 [C]复位"
	quest_layer.add_child(_hint)

	var hud := CanvasLayer.new()
	hud.layer = 30
	add_child(hud)
	# 调试：左上角菜单右侧实时显示鼠标落点的城区像素坐标，方便摆素材对位
	_coord = Label.new()
	_coord.position = Vector2(176.0, 8.0)
	_coord.size = Vector2(150.0, 20.0)
	_coord.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord.add_theme_font_size_override("font_size", 12)
	_coord.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_coord.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_coord.add_theme_constant_override("outline_size", 3)
	hud.add_child(_coord)


func _line(text: String) -> void:
	_toast.text = text
	_toast.visible = true
	_toast.modulate = Color(1, 1, 1, 1)
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.2)
	_toast_tw.tween_property(_toast, "modulate:a", 0.0, 0.35)


func _refresh_quest() -> void:
	if _quest == null:
		return
	var obj := PartyData.city_objective()
	_quest.text = obj
	_quest.visible = not obj.is_empty()


func _build_bgm() -> void:
	_city_bgm = _make_bgm(CITY_BGM, -12.0)
	_battle_bgm = _make_bgm(BATTLE_BGM, -10.0)
	_city_bgm.play()


func _switch_bgm(battle: bool) -> void:
	if _city_bgm == null or _battle_bgm == null:
		return
	if battle:
		_city_bgm.stream_paused = true
		_battle_bgm.play()
	else:
		_battle_bgm.stop()
		_city_bgm.stream_paused = false


func _make_bgm(path: String, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	var stream := load(path)
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	audio.stream = stream
	audio.volume_db = volume
	add_child(audio)
	return audio


# ==============================================================================
# 9. 每帧：移动、剧情触发、镜头与提示
# ==============================================================================

func _process(delta: float) -> void:
	_elapsed += delta
	if _shot and Engine.get_process_frames() >= 80:
		var out_name := "city_preview.png"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--shotout="):
				out_name = arg.trim_prefix("--shotout=")
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://" + out_name))
		get_tree().quit()
		return
	if _coord != null:
		_coord.visible = not _in_battle
		var mp := _screen_to_px(get_viewport().get_mouse_position())
		if mp.is_finite():
			_coord.text = "%d , %d" % [int(mp.x), int(mp.y)]
	if _hint != null:
		_hint.visible = not (_talk_open or _in_battle)
	_input_enabled = not (_scripted or _in_battle or _talk_open)
	_update_walk_wait()
	if not _talk_open and not _in_battle:
		_kaz_update(delta)
	if _marker != null and not _kaz_moving:
		_marker.visible = false
	_check_pending_door()
	if not _scripted and not _in_battle and not _shot:
		_watch_spots()
	if _campfire_light != null:
		_campfire_light.light_energy = _campfire_base_energy + sin(_elapsed * 9.0) * 0.22 + cos(_elapsed * 13.1) * 0.12
	if _dust_particles != null and player != null:
		_dust_particles.position = player.position + Vector3(0.0, 2.0, 0.0)
	if not _in_battle:
		_apply_camera(1.0)
		_update_occluders(delta)


## 屏幕坐标 → 城区像素坐标（射线与地面 y=0 求交）；失败返回 Vector2.INF
func _screen_to_px(screen: Vector2) -> Vector2:
	if _camera == null:
		return Vector2.INF
	var from := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	if absf(dir.y) < 0.0001:
		return Vector2.INF
	var t := -from.y / dir.y
	if t <= 0.0:
		return Vector2.INF
	var hit := from + dir * t
	return Vector2(hit.x * PPU, hit.z * PPU)


# ==============================================================================
# 10. 通用几何与材质工具
# ==============================================================================

## 城区像素 → 3D 米制（地面 y=0）
func _w(p: Vector2) -> Vector3:
	return Vector3(p.x * PIXEL_SIZE, 0.0, p.y * PIXEL_SIZE)


func _tex_mat(tex: Texture2D, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = rough
	m.metallic_specular = 0.2
	return m


func _triplanar_mat(tex: Texture2D, tile_m := 1.6, tint := Color.WHITE, rough := 0.93) -> StandardMaterial3D:
	# 世界空间三平面等比平铺：任意长宽高的砖墙/木墙都不会被拉伸变形
	var m := _tex_mat(tex, rough)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	var inv := 1.0 / maxf(tile_m, 0.2)
	m.uv1_scale = Vector3(inv, inv, inv)
	return m


func _color_mat(c: Color, rough := 0.92) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic_specular = 0.2
	return m


func _cylinder(radius: float, height: float, pos: Vector3, mat: Material, segs := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


## 平面（rot_x = 90 时为朝南的立面）
func _plane(size: Vector2, pos: Vector3, mat: Material, rot_x := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.x = rot_x
	add_child(mi)
	return mi


## 城区矩形（像素）→ 实心方块；y0 为底面高度
func _solid_box(rect: Rect2, height: float, mat: Material, y0 := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(rect.size.x * PIXEL_SIZE, height, rect.size.y * PIXEL_SIZE)
	mi.mesh = bm
	mi.material_override = mat
	var c := rect.get_center()
	mi.position = Vector3(c.x * PIXEL_SIZE, y0 + height * 0.5, c.y * PIXEL_SIZE)
	add_child(mi)
	return mi


func _add_light(pos: Vector3, col: Color, energy: float, rng: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.35
	l.shadow_enabled = false
	add_child(l)
	return l


func _tag3d(at: Vector2, text: String, dim: bool, height := 2.4) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = _font
	l.font_size = 16 if dim else 22
	l.pixel_size = 0.012
	l.outline_size = 8
	l.outline_modulate = Color(0.05, 0.04, 0.03, 0.92)
	l.modulate = Color(0.72, 0.70, 0.66) if dim else Color(0.96, 0.93, 0.84)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.position = _w(at) + Vector3(0.0, height, 0.0)
	add_child(l)
	_map_labels.append(l)
