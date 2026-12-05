extends Node3D

## 2.5D HD-2D「灰松林」野外样板场景（Node3D 立体台地地形 + 像素风 Splatting/水体 Shader + 真光影/斑驳树影/丁达尔光束/移轴景深）
## 严格沿用 2.5D 家园统一像素比例（1 米 = 48 像素），直接接入定稿版 20+ 背大剑卡兹与地狱犬资产。
## 操作：WASD/方向键/左键移动，E或右键交互；[1]后期 [2]阳光 [3]暖阳/暮林 [4]/[V]切换视角(近景/高俯视/全景) 滚轮缩放 [C]重置缩放。镜头水平角锁死，避免 2D 穿帮。

const PPU := 48.0
const PIXEL_SIZE := 1.0 / PPU
const WORLD_MIN := Vector2(-22.0, -17.0)
const WORLD_SIZE := Vector2(44.0, 34.0)
const PLAYER_SPEED := 4.45
const PLAYER_DIRS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

const FOREST_TEX_DIR := "res://assets/hd2d_forest/"
const ANCIENT_DIR := "res://assets/forest/ancient/"
const HOME_DIR := "res://assets/hd2d_home/"
const WORLD_SCENE := "res://scenes/prologue.tscn"
const FOREST_BGM := "res://assets/bgm/Sunlight_on_the_Forest_Floor.mp3"
const BATTLE_BGM := "res://assets/bgm/Sovereign_s_Last_Stand.mp3"
const WEST_EXIT_X := -17.0
# 按立绘实宽：卡兹约 1.11 米，暗影约 1.51 米，头目犬约 1.3 米。中心距要收到身体贴上才开战。
const ENCOUNTER_DIST := 1.15
const LEADER_TRIGGER_DIST := 1.22
const LEADER_RELEASE_DIST := 3.60
const LEADER_ROAR_DIST := 4.6
const LEADER_ROAR_RESET := 6.4

# 与旧版灰松林完全一致的剧情台词与提示常量
const ENTRANCE_LINE := "唉，为了讨伐几只[color=#7a3424]魔物[/color]，跑到这么远的灰松林，\n偏偏报酬还少得可怜。"
const LEADER_LINE := "啧，这林子里的魔物比情报里说的多。速战速决，解决完回去交任务。"
const EXIT_BLOCK_LINE := "得先完成任务才能回去。"
const DONE_LINE := "搞定，该回去交差了。"
const FIRST_KILL_TIP := "林间畸变魔物"
const EXIT_TEX := "res://assets/maps/arrow-exit.png"
const LOCK_RIGHT_TEX := "res://assets/maps/arrow-gray-right.png"
const POST_SHADER := preload("res://shaders/hd2d_post.gdshader")
const GODRAY_SHADER := preload("res://shaders/hd2d_godray.gdshader")
const TERRAIN_SHADER := preload("res://shaders/hd2d_forest_terrain.gdshader")
const WATER_SHADER := preload("res://shaders/hd2d_water.gdshader")

# 翡翠水潭中心与椭圆半径（南环核心地标）
const POND_CENTER := Vector2(-1.6, 5.4)
const POND_RADII := Vector2(4.6, 2.65)
# 钓鱼栈桥。木板大约从 x=-5.97 伸到 -3.57；西侧再留一段接到南环小路，否则水面阻挡会把桥口截断。
const DOCK_X0 := -7.6
const DOCK_PLANK_X0 := -5.97
const DOCK_X1 := -3.57
const DOCK_Z := 5.25
const DOCK_HALF_Z := 0.68
const DOCK_APPROACH_HALF_Z := 1.05
const DOCK_TOP_Y := 0.11
const WATER_LEVEL := -0.14

# 林间泥土小路：西入口、左侧弧线接到方框左上角、横路、南环碧潭、东崖支路。东北是直边方框。
const ROAD_POLYS: Array = [
	[Vector2(-19.5, 1.0), Vector2(-12.5, 0.8), Vector2(-5.4, 0.6)],
	[Vector2(-5.4, 0.6), Vector2(-6.8, -2.8), Vector2(-3.2, -3.9), Vector2(1.2, -3.6)],
	[Vector2(1.2, -3.6), Vector2(6.2, -3.6), Vector2(6.2, 0.55), Vector2(1.2, 0.55), Vector2(1.2, -3.6)],
	[Vector2(-5.4, 0.6), Vector2(1.8, 0.6)],
	[Vector2(-5.4, 0.6), Vector2(-7.6, 4.2), Vector2(-6.4, 8.2), Vector2(-1.6, 9.4), Vector2(3.8, 8.0), Vector2(5.0, 4.2), Vector2(1.8, 0.6)],
	[Vector2(1.8, 0.6), Vector2(5.6, 0.4), Vector2(8.4, 0.35)],
]

var _camera: Camera3D
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _sky_mat: ProceduralSkyMaterial
var _water_mat: ShaderMaterial
var _post_rect: ColorRect
var _post_mat: ShaderMaterial

var _lights: Array[Dictionary] = []
var _godrays: Array[Node3D] = []
var _fireflies: CPUParticles3D
var _leaf_particles: CPUParticles3D
var _sway_trees: Array[Dictionary] = []
var _occluder_trees: Array[Dictionary] = []
var _blocks: Array[Vector3] = [] # Vector3(x, z, radius)

var _post_on := true
var _rays_on := true
var _twilight_mode := false
var _cam_mode := 0 # 0=游玩近景  1=高俯视宽视野  2=林谷全景
var _cam_yaw_deg := 0.0
var _cam_zoom := 1.0
var _kaz: Node3D
var _kaz_spr: AnimatedSprite3D
var _kaz_facing := "south-east"
var _kaz_target := Vector3.ZERO
var _kaz_has_target := false

var _hounds: Array[Dictionary] = []
var _chest_node: Node3D
var _chest_opened := false
var _sign_pos := Vector3(-4.65, 0.0, -0.65)
var _save_pos := Vector3(0.2, 0.0, 1.05)
var _dock_tip := Vector3(-4.15, 0.0, 5.25)
var _shrine_pos := Vector3(-1.15, 0.0, -2.75)

var _talk_bubble: UiFeedback.TalkBubble
var _talk_open := false
var _talk_next: Callable = Callable()
var _hud_layer: CanvasLayer
## 调试：左上角实时显示鼠标世界坐标，方便摆素材对位
var _coord: Label
var _hud_label: Label
var _hint_label: Label
var _font: Font
var _shot := false
var _shot_spot := ""
var _elapsed := 0.0

# 2.5D 正式战斗 / 菜单 / 幕布 / 剧情演出与讨伐任务闭环
var _battle: CanvasLayer
var _menu: CanvasLayer
var _toast: CanvasLayer
var _toast_tween: Tween
var _in_battle := false
var _leaving_map := false
var _engaged: Dictionary = {}
var _kills := 0
var _tip_seen := false
var _battle_cooldown := 0.0
var _scripted := false
var _entering := false
var _enter_age := 0
var _from_link := false
var _quest_shown := false
var _leader_hold := false
var _leader_roar_played := false
var _leader_roar_t := -1.0
var _leader_roar_base_y := 0.0
var _leader_qi: Array = []
var _wave_tex: ImageTexture
var _exit_armed := false
var _exit_said := false
var _exit_backing := false
var _exit_back_target := Vector2.ZERO
var _exit_hold_facing := false
var _gate_sprites: Array[Sprite3D] = []
var _cam_shake_offset := Vector3.ZERO
var _forest_bgm: AudioStreamPlayer
var _battle_bgm: AudioStreamPlayer
var _veil_top: ColorRect
var _veil_bot: ColorRect
var _veil_tween: Tween


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	_shot = args.has("--screenshot")
	_from_link = get_tree().has_meta("forest_from_link") and bool(get_tree().get_meta("forest_from_link"))
	if _from_link:
		get_tree().set_meta("forest_from_link", false)
	for a in args:
		if a.begins_with("--spot="):
			_shot_spot = a.substr(7)
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])

	_build_environment()
	_build_terrain_and_water()
	_build_3d_cliffs()
	_build_landmarks_and_props()
	_build_forest_foliage()
	_build_canopy_shadow_casters()
	_build_godrays()
	_build_actors()
	_build_gate_markers_3d()
	_build_atmosphere_particles()
	_build_camera()
	_build_post_fx()
	_build_hud()
	_build_toast()
	_build_battle_and_menu()
	_talk_bubble = UiFeedback.create_talk_bubble(self, 30, _advance_talk, _font)

	if _shot:
		_quest_shown = true
		if args.has("--twilight"):
			_twilight_mode = true
		if args.has("--overview"):
			_cam_mode = 2
		elif args.has("--high-cam"):
			_cam_mode = 1
		if _shot_spot == "pond":
			_kaz.position = _snap_ground(-5.2, 4.9)
			_kaz_facing = "east"
		elif _shot_spot == "shrine":
			_kaz.position = _snap_ground(-2.5, -1.6)
			_kaz_facing = "north-east"
		elif _shot_spot == "roamer":
			_kaz.position = _snap_ground(2.4, 1.8)
			_kaz_facing = "south-east"
		else:
			_kaz.position = _snap_ground(-4.2, 1.35)
			_kaz_facing = "south-east"
		_set_kaz_idle()
	elif not _from_link and not args.has("--battle"):
		# 首次进图：忠实还原旧版西口入场走入 + 黑幕淡开 + 吐槽演出
		_kaz.position = _snap_ground(-15.6, 0.95)
		_kaz_facing = "east"
		_set_kaz_idle()
		_quest_shown = false
		_play_start_cover_then_entrance()
	else:
		_quest_shown = true
	if args.has("--battle") and not _hounds.is_empty():
		call_deferred("_enter_battle", _hounds[0])
	call_deferred("_drop_scene_cover")

	_apply_lighting_preset()
	_apply_camera_pose(1.0)


# ==============================================================================
# 1. 环境天空、森林斜阳与大气雾
# ==============================================================================

func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.24, 0.44, 0.68)
	_sky_mat.sky_horizon_color = Color(0.76, 0.80, 0.72)
	_sky_mat.ground_bottom_color = Color(0.08, 0.12, 0.10)
	_sky_mat.ground_horizon_color = Color(0.26, 0.36, 0.28)
	sky.sky_material = _sky_mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.18, 0.28, 0.34)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.98
	e.fog_enabled = true
	e.fog_light_color = Color(0.44, 0.56, 0.54)
	e.fog_density = 0.014
	_env.environment = e
	add_child(_env)

	# 森林斜射主阳光：深邃油画对比度，拉出清晰挺拔的松树与悬崖真 3D 阴影
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.84, 0.58)
	_sun.light_energy = 0.88
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.035
	_sun.shadow_normal_bias = 0.75
	_sun.directional_shadow_max_distance = 52.0
	_sun.rotation_degrees = Vector3(-36.0, 34.0, 0.0)
	add_child(_sun)


# ==============================================================================
# 2. 真 3D 地形高度场 + 像素阶梯混合贴图 + 翡翠溪潭水体
# ==============================================================================

func _north_cliff_z(x: float) -> float:
	return -7.35 + sin(x * 0.24) * 0.85 + cos(x * 0.11 + 0.5) * 0.45


func _east_cliff_x(z: float) -> float:
	return 9.35 + sin(z * 0.26 + 0.4) * 0.85 + cos(z * 0.14) * 0.35


func _boss_pad_outside(x: float, z: float) -> float:
	var ax := 0.0
	var az := 0.0
	if x < 1.2:
		ax = 1.2 - x
	elif x > 6.2:
		ax = x - 6.2
	if z < -3.6:
		az = -3.6 - z
	elif z > 0.55:
		az = z - 0.55
	if ax == 0.0 and az == 0.0:
		return -minf(minf(x - 1.2, 6.2 - x), minf(z + 3.6, 0.55 - z))
	return Vector2(ax, az).length()


func _dist_to_roads(p: Vector2) -> float:
	var best := 999.0
	for poly in ROAD_POLYS:
		var pts := poly as Array
		for i in range(pts.size() - 1):
			var a := pts[i] as Vector2
			var b := pts[i + 1] as Vector2
			var ab := b - a
			var len2 := ab.length_squared()
			var t := 0.0 if len2 < 0.0001 else clampf((p - a).dot(ab) / len2, 0.0, 1.0)
			var proj := a + ab * t
			best = minf(best, p.distance_to(proj))
	return best


func _pond_norm_dist(x: float, z: float) -> float:
	var rel := Vector2((x - POND_CENTER.x) / POND_RADII.x, (z - POND_CENTER.y) / POND_RADII.y)
	var ang := atan2(rel.y, rel.x)
	var wobble := sin(ang * 5.0 + 0.6) * 0.07 + cos(ang * 3.0) * 0.05
	return rel.length() + wobble


## 连续可采样的 3D 地形高度（地形网格、人物脚步、树木草丛全部严格共用此函数，零悬空穿模！）
func _height_at(x: float, z: float) -> float:
	# 柔和林地微起伏
	var h := sin(x * 0.19) * cos(z * 0.21) * 0.18 + sin((x - z) * 0.11) * 0.10

	# 北环中央神木土丘（让大古树微微居高临下）
	var d_shrine := Vector2(x + 1.15, z + 3.05).length()
	if d_shrine < 4.2:
		var st := clampf(1.0 - d_shrine / 4.2, 0.0, 1.0)
		h += st * st * (3.0 - 2.0 * st) * 0.46

	# 道路区域适度压平，行走更自然扎实
	var d_road := _dist_to_roads(Vector2(x, z))
	if d_road < 1.85:
		var rt := clampf(1.0 - d_road / 1.85, 0.0, 1.0)
		h = lerpf(h, maxf(h * 0.35, 0.04), rt * 0.72)

	# 南环翡翠水潭凹陷溪床
	var pd := _pond_norm_dist(x, z)
	if pd < 1.24:
		var pt := clampf((1.24 - pd) / 0.56, 0.0, 1.0)
		var smooth_p := pt * pt * (3.0 - 2.0 * pt)
		h = lerpf(h, -0.84, smooth_p)

	# 北侧立体悬崖高地（阶梯跃升 +2.65m）
	var ncz := _north_cliff_z(x)
	if z < ncz + 0.45:
		var nt := clampf((ncz + 0.45 - z) / 0.95, 0.0, 1.0)
		h += nt * nt * (3.0 - 2.0 * nt) * 2.65

	# 东侧立体悬崖高地（阶梯跃升 +2.45m，东北角自然叠加成双层绝壁！）
	var ecx := _east_cliff_x(z)
	if x > ecx - 0.45:
		var et := clampf((x - (ecx - 0.45)) / 0.95, 0.0, 1.0)
		h += et * et * (3.0 - 2.0 * et) * 2.45

	# 方框右缘土坎。横路仍向东穿过。
	if x > 6.45 and x < 8.2 and z < -0.15 and z > -4.0:
		var edge := clampf((x - 6.45) / 0.75, 0.0, 1.0)
		h += edge * edge * 1.35
	if x >= 1.2 and x <= 6.2 and z <= 0.55 and z >= -3.6:
		h = lerpf(h, 0.05, 0.8)

	return h


func _snap_ground(x: float, z: float, y_off := 0.0) -> Vector3:
	return Vector3(x, _height_at(x, z) + y_off, z)


func _build_splat_texture() -> ImageTexture:
	# 烘焙 256×200 高精度地形权重图：R=泥土小路，G=树荫松针落叶，B=溪岸湿泥鹅卵石，A=林间光影大环境AO
	var w := 256
	var h := 200
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for py in h:
		var wz := WORLD_MIN.y + (float(py) + 0.5) / float(h) * WORLD_SIZE.y
		for px in w:
			var wx := WORLD_MIN.x + (float(px) + 0.5) / float(w) * WORLD_SIZE.x
			var p := Vector2(wx, wz)

			# R: 泥土主路权重（路宽约 2.15m，带自然弯曲宽度微扰动）
			var d_road := _dist_to_roads(p)
			var road_wobble := sin(wx * 1.15 + wz * 0.92) * 0.18 + cos(wx * 0.63 - wz * 1.31) * 0.12
			var r_val := clampf(1.0 - (d_road + road_wobble - 0.85) / 0.95, 0.0, 1.0)
			var pad_out := _boss_pad_outside(wx, wz)
			if pad_out < 0.55:
				r_val = maxf(r_val, clampf(1.0 - maxf(pad_out, 0.0) / 0.55, 0.0, 1.0))
			# 悬崖高地与水潭里不画主泥路
			if wz < _north_cliff_z(wx) - 0.2 or wx > _east_cliff_x(wz) + 0.2:
				r_val = 0.0
			var pd := _pond_norm_dist(wx, wz)
			if pd < 1.08:
				r_val = 0.0

			# G: 密林松针落叶层（离路越远、神木周围、崖下密林越浓郁）
			var forest_n := sin(wx * 0.48) * cos(wz * 0.52) * 0.5 + 0.5
			var g_val := clampf((d_road - 1.15) * 0.34, 0.0, 1.0) * (0.45 + forest_n * 0.55)
			if pad_out < 0.0:
				g_val *= 0.2
			if pad_out >= 0.0 and Vector2(wx + 1.15, wz + 3.05).length() < 3.4:
				g_val = maxf(g_val, 0.82)

			# B: 水潭浅岸与水底鹅卵石
			var b_val := clampf((1.22 - pd) / 0.38, 0.0, 1.0)

			# A: 大环境树冠 AO（道路、神木空地与水潭阳光明朗；四周密林与崖脚深邃沉稳）
			var ao := 0.72
			if d_road < 2.2:
				ao = maxf(ao, lerpf(1.0, 0.78, d_road / 2.2))
			if pd < 1.35:
				ao = maxf(ao, 0.98)
			if Vector2(wx + 1.15, wz + 3.05).length() < 3.0:
				ao = maxf(ao, 0.95)
			# 靠近南北东西外围密林加深层次
			if wz < _north_cliff_z(wx) + 0.7 and wz > _north_cliff_z(wx) - 0.5:
				ao *= 0.74
			if wx > _east_cliff_x(wz) - 0.7 and wx < _east_cliff_x(wz) + 0.5:
				ao *= 0.76
			if wz > 10.6 or wx < -13.5:
				ao *= 0.74

			img.set_pixel(px, py, Color(r_val, g_val, b_val, clampf(ao, 0.25, 1.0)))
	return ImageTexture.create_from_image(img)


func _build_terrain_and_water() -> void:
	# 生成高密度 110×86 立体地形网格（每格 ~0.40m，完美承载缓坡、溪床与悬崖基座）
	var gx := 110
	var gz := 86
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var verts: Array[Vector3] = []
	verts.resize((gx + 1) * (gz + 1))
	for iz in range(gz + 1):
		var z := WORLD_MIN.y + float(iz) / float(gz) * WORLD_SIZE.y
		for ix in range(gx + 1):
			var x := WORLD_MIN.x + float(ix) / float(gx) * WORLD_SIZE.x
			verts[iz * (gx + 1) + ix] = Vector3(x, _height_at(x, z), z)

	var stride := gx + 1
	for iz in range(gz):
		for ix in range(gx):
			var v00 := verts[iz * stride + ix]
			var v10 := verts[iz * stride + ix + 1]
			var v01 := verts[(iz + 1) * stride + ix]
			var v11 := verts[(iz + 1) * stride + ix + 1]
			st.add_vertex(v00)
			st.add_vertex(v10)
			st.add_vertex(v11)
			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v01)

	st.generate_normals()
	var terrain_mi := MeshInstance3D.new()
	terrain_mi.mesh = st.commit()
	terrain_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := ShaderMaterial.new()
	mat.shader = TERRAIN_SHADER
	mat.set_shader_parameter("grass_tex", load(FOREST_TEX_DIR + "grass_moss.png") as Texture2D)
	mat.set_shader_parameter("dirt_tex", load(FOREST_TEX_DIR + "dirt_path.png") as Texture2D)
	mat.set_shader_parameter("litter_tex", load(FOREST_TEX_DIR + "leaf_litter.png") as Texture2D)
	mat.set_shader_parameter("pebble_tex", load(FOREST_TEX_DIR + "pebble_bed.png") as Texture2D)
	mat.set_shader_parameter("splat_tex", _build_splat_texture())
	mat.set_shader_parameter("world_min", WORLD_MIN)
	mat.set_shader_parameter("world_size", WORLD_SIZE)
	terrain_mi.material_override = mat
	add_child(terrain_mi)

	# 南环翡翠森林水潭（细分平面以支持顶点柔波，使用定制 HD-2D 水体 Shader）
	var water_mi := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(POND_RADII.x * 2.35, POND_RADII.y * 2.35)
	wm.subdivide_width = 24
	wm.subdivide_depth = 16
	water_mi.mesh = wm
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	_water_mat.set_shader_parameter("pond_center", POND_CENTER)
	_water_mat.set_shader_parameter("pond_radii", POND_RADII)
	water_mi.material_override = _water_mat
	water_mi.position = Vector3(POND_CENTER.x, WATER_LEVEL, POND_CENTER.y)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_mi)


# ==============================================================================
# 3. 真 3D 立体藤蔓悬崖立面（贴 ancient/cliff-face.png + cliff-lip.png）
# ==============================================================================

func _build_3d_cliffs() -> void:
	var cliff_tex := load(ANCIENT_DIR + "cliff-face.png") as Texture2D
	var lip_tex := load(ANCIENT_DIR + "cliff-lip.png") as Texture2D
	if cliff_tex == null:
		return

	var cliff_mat := StandardMaterial3D.new()
	cliff_mat.albedo_texture = cliff_tex
	cliff_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cliff_mat.roughness = 0.94
	cliff_mat.metallic_specular = 0.08
	cliff_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var lip_mat := StandardMaterial3D.new()
	if lip_tex != null:
		lip_mat.albedo_texture = lip_tex
	lip_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	lip_mat.roughness = 0.94
	lip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 沿北侧弯曲崖线铺设 18 段立体像素岩壁（朝向 +Z 面向镜头，真 3D 投射悬崖长影）
	var seg_count_n := 18
	var x_start := -20.5
	var x_end := 11.5
	for i in seg_count_n:
		var x0 := lerpf(x_start, x_end, float(i) / float(seg_count_n))
		var x1 := lerpf(x_start, x_end, float(i + 1) / float(seg_count_n))
		var z0 := _north_cliff_z(x0) + 0.12
		var z1 := _north_cliff_z(x1) + 0.12
		var base_y := minf(_height_at(x0, z0 + 0.6), _height_at(x1, z1 + 0.6)) - 0.15
		var top_y := maxf(_height_at(x0, z0 - 0.8), _height_at(x1, z1 - 0.8)) + 0.06
		_add_cliff_wall_strip(Vector3(x0, base_y, z0), Vector3(x1, base_y, z1), top_y - base_y, cliff_mat, lip_mat)

	# 沿东侧弯曲崖线铺设 14 段立体岩壁（朝向 -X 面向森林，中段留出石阶缺口）
	var seg_count_e := 14
	var z_start := -7.2
	var z_end := 15.5
	for i in seg_count_e:
		var z0 := lerpf(z_start, z_end, float(i) / float(seg_count_e))
		var z1 := lerpf(z_start, z_end, float(i + 1) / float(seg_count_e))
		var zm := (z0 + z1) * 0.5
		var x0 := _east_cliff_x(z0) - 0.12
		var x1 := _east_cliff_x(z1) - 0.12
		var base_y := minf(_height_at(x0 - 0.6, z0), _height_at(x1 - 0.6, z1)) - 0.15
		var top_y := maxf(_height_at(x0 + 0.8, z0), _height_at(x1 + 0.8, z1)) + 0.06
		if absf(zm - 0.35) < 0.95:
			# 东崖通道：砌成 6 级真 3D 石阶 + 暂封木栏杆
			_build_east_cliff_stairs(Vector3(x0 - 0.35, base_y + 0.18, 0.35), top_y - base_y)
			continue
		_add_cliff_wall_strip(Vector3(x1, base_y, z1), Vector3(x0, base_y, z0), top_y - base_y, cliff_mat, lip_mat)


func _add_cliff_wall_strip(p0: Vector3, p1: Vector3, height: float, wall_mat: StandardMaterial3D, lip_mat: StandardMaterial3D) -> void:
	var diff := p1 - p0
	var length := Vector2(diff.x, diff.z).length()
	if length < 0.05 or height < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(-diff.z, diff.x)

	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(length + 0.08, height)
	mi.mesh = qm
	var m := wall_mat.duplicate() as StandardMaterial3D
	m.uv1_scale = Vector3(maxf(length / 3.0, 0.5), maxf(height / 1.55, 0.65), 1.0)
	mi.material_override = m
	mi.position = Vector3(mid.x, mid.y + height * 0.5, mid.z)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	# 崖顶垂草碎石沿边（彻底消除生硬几何接缝）
	var lip := MeshInstance3D.new()
	var lq := QuadMesh.new()
	lq.size = Vector2(length + 0.10, 0.42)
	lip.mesh = lq
	var lm := lip_mat.duplicate() as StandardMaterial3D
	lm.uv1_scale = Vector3(maxf(length / 3.0, 0.5), 1.0, 1.0)
	lip.material_override = lm
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	lip.position = Vector3(mid.x, mid.y + height - 0.10, mid.z) + fwd * 0.05
	lip.rotation.y = yaw
	lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lip)


func _build_east_cliff_stairs(pos: Vector3, total_h: float) -> void:
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.46, 0.42, 0.36)
	stone_mat.roughness = 0.94
	var steps := 6
	for i in steps:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.48, 0.42, 1.85)
		mi.mesh = bm
		mi.material_override = stone_mat
		mi.position = pos + Vector3(float(i) * 0.34, float(i) * (total_h / float(steps)) * 0.72 + 0.18, 0.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mi)
	# 石阶口的古旧警戒木栏（标识东谷暂未开放）
	var wood_mat := _make_wood_mat(Color(0.56, 0.45, 0.34))
	for sz in [-0.72, 0.72]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 1.05, 0.14)
		post.mesh = pm
		post.material_override = wood_mat
		post.position = pos + Vector3(-0.35, 0.50, sz)
		post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(post)
	for ry in [0.46, 0.80]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.09, 0.11, 1.72)
		rail.mesh = rm
		rail.material_override = wood_mat
		rail.position = pos + Vector3(-0.35, ry, 0.0)
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(rail)
	_blocks.append(Vector3(pos.x - 0.35, pos.z, 1.05))


# ==============================================================================
# 4. 真 3D 野外地标：路口提灯路牌、钓鱼木栈台、溪畔营火、野外宝箱、荧光蘑菇
# ==============================================================================

func _make_wood_mat(tint := Color(0.68, 0.56, 0.44)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex_path := HOME_DIR + "wood_plank.png"
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	mat.roughness = 0.92
	mat.metallic_specular = 0.10
	return mat


func _build_landmarks_and_props() -> void:
	# ---- 地标 1：十字路口古木指路牌 + 暖橙提灯柱（画面视觉锚点 + 暖冷光源）----
	_sign_pos = _snap_ground(-4.65, -0.65)
	_build_lantern_signpost(_sign_pos)

	# 西入口处第二盏路边引路灯笼柱（把西入口小径照得温暖通透）
	_build_road_lantern_post(_snap_ground(-10.8, -0.35))

	# ---- 地标 2：南环碧潭原木钓鱼栈台（西岸伸入清澈水面，尽头挂小营灯）----
	_build_fishing_dock(Vector3(-5.85, 0.06, 5.25))

	# 水潭东北岸的露营篝火、木箱和面袋已按走查去掉。

	# ---- 地标 5：神木圣丘下的发光幽蓝森林菌菇（冷暖对比绝杀！）----
	for mpos in [
		Vector2(-2.15, -2.55), Vector2(-1.85, -2.25), Vector2(-0.15, -2.35),
		Vector2(0.25, -2.65), Vector2(-3.2, -4.2), Vector2(4.2, 6.2),
	]:
		_build_glow_mushroom_cluster(_snap_ground(mpos.x, mpos.y))

	# 头目前方的石碑存档点。林内不放火堆；火盆只在副本里回血。
	_build_save_stone(_snap_ground(0.2, 1.05))


func _build_lantern_signpost(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var wood := _make_wood_mat(Color(0.56, 0.44, 0.34))

	# 主立柱 + 顶部斜挑挂灯臂
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.18, 2.15, 0.18)
	post.mesh = pm
	post.material_override = wood
	post.position = Vector3(0.0, 1.05, 0.0)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(post)

	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.78, 0.11, 0.11)
	arm.mesh = am
	arm.material_override = wood
	arm.position = Vector3(0.32, 1.98, 0.0)
	arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(arm)

	# 两块错开指向神木与碧潭的木路牌
	for bspec in [[1.42, -14.0, 0.72], [1.14, 16.0, 0.64]]:
		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(float(bspec[2]), 0.21, 0.06)
		board.mesh = bm
		board.material_override = _make_wood_mat(Color(0.72, 0.58, 0.42))
		board.position = Vector3(-0.08, float(bspec[0]), 0.10)
		board.rotation_degrees = Vector3(0.0, float(bspec[1]), -3.0 if float(bspec[1]) < 0 else 4.0)
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(board)

	# 发光玻璃油灯笼 + 真实暖光池
	_add_hanging_lantern(root, Vector3(0.62, 1.72, 0.0), pos + Vector3(0.62, 1.72, 0.15), 2.15, 7.6)
	_blocks.append(Vector3(pos.x, pos.z, 0.42))


func _build_road_lantern_post(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var wood := _make_wood_mat(Color(0.52, 0.41, 0.32))
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.16, 1.95, 0.16)
	post.mesh = pm
	post.material_override = wood
	post.position = Vector3(0.0, 0.96, 0.0)
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(post)
	var arm := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.56, 0.09, 0.09)
	arm.mesh = am
	arm.material_override = wood
	arm.position = Vector3(0.22, 1.82, 0.0)
	root.add_child(arm)
	_add_hanging_lantern(root, Vector3(0.45, 1.58, 0.0), pos + Vector3(0.45, 1.58, 0.15), 1.85, 6.8)
	_blocks.append(Vector3(pos.x, pos.z, 0.38))


func _add_hanging_lantern(parent: Node3D, local_pos: Vector3, world_light_pos: Vector3, energy: float, rng: float) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.18, 0.17, 0.20)
	iron.roughness = 0.72
	iron.metallic = 0.35

	var cap := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.16
	cm.height = 0.11
	cm.radial_segments = 6
	cap.mesh = cm
	cap.material_override = iron
	cap.position = local_pos + Vector3(0.0, 0.16, 0.0)
	parent.add_child(cap)

	var core := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.10
	gm.bottom_radius = 0.085
	gm.height = 0.22
	gm.radial_segments = 6
	core.mesh = gm
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.88, 0.48)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.68, 0.22)
	glow.emission_energy_multiplier = 2.8
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core.material_override = glow
	core.position = local_pos
	parent.add_child(core)

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.11
	bm.bottom_radius = 0.07
	bm.height = 0.06
	bm.radial_segments = 6
	base.mesh = bm
	base.material_override = iron
	base.position = local_pos + Vector3(0.0, -0.13, 0.0)
	parent.add_child(base)

	_add_point_light(world_light_pos, Color(1.0, 0.72, 0.34), energy, rng, 0.14, "lantern")


func _build_fishing_dock(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var wood := _make_wood_mat(Color(0.64, 0.52, 0.40))
	var dark_wood := _make_wood_mat(Color(0.42, 0.33, 0.25))

	# 9 块错落像素木板拼成的实木栈桥（向 +X 伸入碧潭 2.35m）
	for i in 9:
		var plank := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.24, 0.09, 1.38 + (0.06 if i % 2 == 0 else -0.04))
		plank.mesh = pm
		plank.material_override = wood
		plank.position = Vector3(float(i) * 0.27, 0.0, (0.02 if i % 3 == 0 else -0.02))
		plank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(plank)

	# 4 根浸入水中的木桩立柱
	var pile_m := CylinderMesh.new()
	pile_m.top_radius = 0.09
	pile_m.bottom_radius = 0.10
	pile_m.height = 1.55
	pile_m.radial_segments = 8
	for px in [0.25, 2.05]:
		for pz in [-0.66, 0.66]:
			var pile := MeshInstance3D.new()
			pile.mesh = pile_m
			pile.material_override = dark_wood
			pile.position = Vector3(px, -0.35, pz)
			pile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(pile)

	# 栈桥北角加高挂一盏温柔照亮水面的渔灯
	var lamp_post := MeshInstance3D.new()
	var lpm := CylinderMesh.new()
	lpm.top_radius = 0.065
	lpm.bottom_radius = 0.08
	lpm.height = 1.35
	lpm.radial_segments = 8
	lamp_post.mesh = lpm
	lamp_post.material_override = dark_wood
	lamp_post.position = Vector3(2.05, 0.72, -0.66)
	root.add_child(lamp_post)
	_add_hanging_lantern(root, Vector3(2.05, 1.24, -0.52), pos + Vector3(2.05, 1.25, -0.45), 1.95, 6.8)
	_dock_tip = pos + Vector3(1.75, 0.08, 0.0)


func _build_save_stone(pos: Vector3) -> void:
	_save_pos = pos
	var tex := load("res://assets/forest/save-waystone.png") as Texture2D
	if tex == null:
		return
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = PIXEL_SIZE * 1.25
	spr.centered = false
	spr.offset = Vector2(-float(tex.get_width()) * 0.5, -2.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.position = pos
	spr.rotation_degrees.x = -7.0
	add_child(spr)
	_add_blob_shadow(spr, 0.62)
	_add_point_light(pos + Vector3(0.0, 0.85, 0.12), Color(0.72, 0.84, 1.0), 0.45, 2.4, 0.03, "save")
	_blocks.append(Vector3(pos.x, pos.z, 0.32))


func _build_glow_mushroom_cluster(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var stem_m := StandardMaterial3D.new()
	stem_m.albedo_color = Color(0.74, 0.82, 0.78)
	var cap_m := StandardMaterial3D.new()
	cap_m.albedo_color = Color(0.36, 0.88, 0.84)
	cap_m.emission_enabled = true
	cap_m.emission = Color(0.22, 0.86, 0.82)
	cap_m.emission_energy_multiplier = 1.9
	cap_m.roughness = 0.5

	for spec in [[Vector3(0.0, 0.0, 0.0), 1.0], [Vector3(0.18, 0.0, 0.10), 0.72], [Vector3(-0.14, 0.0, 0.14), 0.58]]:
		var off := spec[0] as Vector3
		var s := float(spec[1])
		var st := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.032 * s
		sm.bottom_radius = 0.044 * s
		sm.height = 0.18 * s
		sm.radial_segments = 6
		st.mesh = sm
		st.material_override = stem_m
		st.position = off + Vector3(0.0, 0.09 * s, 0.0)
		root.add_child(st)

		var cap := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = 0.115 * s
		cm.height = 0.11 * s
		cm.radial_segments = 8
		cm.rings = 4
		cap.mesh = cm
		cap.material_override = cap_m
		cap.position = off + Vector3(0.0, 0.19 * s, 0.0)
		root.add_child(cap)

	_add_point_light(pos + Vector3(0.0, 0.35, 0.15), Color(0.26, 0.88, 0.86), 0.65, 2.8, 0.05, "shroom")


# ==============================================================================
# 5. 三层立体森林植被造景（神木 + 灰松林 + 古树 + 蕨类花草 + 近景框景树）
# ==============================================================================

func _build_forest_foliage() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201

	var tex_ashpine := load("res://assets/trees/ashpine-preview.png") as Texture2D
	var anc_trees := _load_tex_list([ANCIENT_DIR + "tree1.png", ANCIENT_DIR + "tree2.png", ANCIENT_DIR + "tree3.png"])
	var anc_dead := _load_tex_list([ANCIENT_DIR + "old-tree1.png", ANCIENT_DIR + "old-tree2.png", ANCIENT_DIR + "old-tree3.png"])
	var anc_stumps := _load_tex_list([ANCIENT_DIR + "prop-008.png", ANCIENT_DIR + "prop-009.png"])
	var anc_bush := _load_tex_list([
		ANCIENT_DIR + "prop-015.png", ANCIENT_DIR + "prop-018.png",
		ANCIENT_DIR + "prop-021.png", ANCIENT_DIR + "prop-024.png",
		ANCIENT_DIR + "prop-027.png", ANCIENT_DIR + "prop-030.png",
	])
	var anc_ferns := _load_tex_list([
		ANCIENT_DIR + "prop-037.png", ANCIENT_DIR + "prop-039.png",
		ANCIENT_DIR + "prop-041.png", ANCIENT_DIR + "prop-061.png",
	])
	var anc_tuft := _load_tex_list([
		ANCIENT_DIR + "prop-042.png", ANCIENT_DIR + "prop-043.png",
		ANCIENT_DIR + "prop-045.png", ANCIENT_DIR + "prop-046.png",
		ANCIENT_DIR + "prop-052.png", ANCIENT_DIR + "prop-054.png",
	])
	var octo_bushes := _load_tex_list([
		"res://assets/forest/octo-bush-0.png", "res://assets/forest/octo-bush-1.png",
		"res://assets/forest/octo-bush-2.png", "res://assets/forest/octo-bush-3.png",
	])
	var rocks := _load_tex_list([
		"res://assets/forest/rock-0.png", "res://assets/forest/rock-1.png",
		"res://assets/forest/rock-2.png", "res://assets/forest/rock-3.png",
	])

	# ---- 1. 北环土丘改成和林子同一套松叶树，不再立一棵发白的古枯树 ----
	_shrine_pos = _snap_ground(-1.15, -3.05)
	if tex_ashpine != null:
		_add_foliage_sprite(tex_ashpine, _shrine_pos, 1.42, -13.0, 0.55, true, 1.7, Color(0.95, 0.98, 0.95), false, true, true)
		_add_point_light(_shrine_pos + Vector3(0.0, 2.1, 1.4), Color(0.55, 0.92, 0.95), 0.45, 4.2, 0.04, "shroom")

	# ---- 1.5 手工精选「英雄灰松群」：全数落在路北侧与林间背景，绝不横插道路或遮挡玩家南侧视野！----
	var hero_pines := [
		{"pos": Vector2(-8.4, -1.6), "sc": 1.24, "type": "pine"},
		{"pos": Vector2(-3.1, -4.3), "sc": 1.18, "type": "pine"},
		{"pos": Vector2(-2.6, -4.5), "sc": 1.18, "type": "pine"},
		{"pos": Vector2(8.1, -3.4), "sc": 1.22, "type": "pine"},
		{"pos": Vector2(6.6, 2.6), "sc": 1.18, "type": "pine"},
		{"pos": Vector2(-9.6, 5.8), "sc": 1.06, "type": "pine"},
		{"pos": Vector2(5.4, 7.6), "sc": 1.02, "type": "pine"},
		{"pos": Vector2(-3.8, -1.4), "sc": 0.76, "type": "anc"},
	]
	var placed_trees: Array[Vector2] = [Vector2(-1.15, -3.05)]
	for hp in hero_pines:
		var p2 := hp["pos"] as Vector2
		var use_anc := str(hp["type"]) == "anc" and not anc_trees.is_empty()
		var t_tex: Texture2D = anc_trees[0] if use_anc else tex_ashpine
		var sink := -8.0 if use_anc else -13.0
		_add_foliage_sprite(t_tex, _snap_ground(p2.x, p2.y), float(hp["sc"]), sink, 0.36, true, 1.55, Color(0.95, 0.98, 0.95), p2.x > 0.0, true, true)
		placed_trees.append(p2)

	# 故事点缀：西南路旁的巨树桩；南环路 3.45,5.75 的倒木按验收移除
	if not anc_stumps.is_empty():
		_add_foliage_sprite(anc_stumps[0], _snap_ground(-8.6, 2.55), 0.52, -4.0, 0.56, false, 1.4)
		_add_foliage_sprite(anc_stumps[mini(1, anc_stumps.size() - 1)], _snap_ground(8.3, 1.5), 0.50, -4.0, 0.54, false, 1.3)

	# ---- 2. 主林地（西侧与南北环间隙）：大幅拓宽道路净空、压低南侧遮挡树体量 ----
	for _i in 190:
		var tx := rng.randf_range(-19.5, 8.6)
		var tz := rng.randf_range(-6.6, 13.4)
		var p2 := Vector2(tx, tz)
		if tz < _north_cliff_z(tx) + 0.55 or tx > _east_cliff_x(tz) - 0.55:
			continue
		# 道路主通道宽敞避让（左右 2.55m），且道路南侧视角走廊额外避让，绝不挡路或盖住卡兹！
		if _dist_to_roads(p2) < 2.55:
			continue
		if _dist_to_roads(Vector2(tx, tz - 2.2)) < 1.85:
			continue
		# 避开水潭、篝火、路牌、神木正面镜头视线走廊
		if _pond_norm_dist(tx, tz) < 1.38:
			continue
		if p2.distance_to(Vector2(3.05, 3.05)) < 2.6 or p2.distance_to(Vector2(-4.65, -0.65)) < 2.4:
			continue
		# 东北方框内留空：左上角头目，框中一只小怪。
		if tx > 0.8 and tx < 6.6 and tz < 0.9 and tz > -4.0:
			continue
		if p2.distance_to(Vector2(-1.15, -3.05)) < 3.6:
			continue
		# 镜头南侧前景视野走廊完全清净（水潭与南环正下方不插高大树木）
		if tz > 7.8 and tx > -10.5 and tx < 6.2:
			continue
		if _too_close_2d(p2, placed_trees, 2.35):
			continue
		placed_trees.append(p2)

		var pick := rng.randf()
		var tex: Texture2D = tex_ashpine
		# 越靠近南侧镜头，树木体量越克制，既保有林地层次又绝不糊脸
		var south_shrink := clampf(1.0 - maxf(tz - 1.5, 0.0) * 0.038, 0.74, 1.0)
		var scale_m := rng.randf_range(1.00, 1.24) * south_shrink
		var y_sink := -13.0
		if pick > 0.70 and not anc_trees.is_empty():
			tex = anc_trees[rng.randi_range(0, anc_trees.size() - 1)]
			scale_m = rng.randf_range(0.72, 0.90) * south_shrink
			y_sink = -8.0
		elif pick > 0.58 and not anc_dead.is_empty():
			tex = anc_dead[rng.randi_range(0, anc_dead.size() - 1)]
			scale_m = rng.randf_range(0.70, 0.88) * south_shrink
			y_sink = -8.0

		var tint := Color(
			rng.randf_range(0.88, 1.04),
			rng.randf_range(0.90, 1.05),
			rng.randf_range(0.88, 1.04)
		)
		_add_foliage_sprite(tex, _snap_ground(tx, tz), scale_m, y_sink, 0.38, true, 1.60, tint, rng.randf() > 0.5, true, true)

	# ---- 3. 北侧与东侧悬崖高地密林（雄浑苍翠的远景森林天际线！）----
	for _i in 240:
		var tx := rng.randf_range(-21.0, 20.5)
		var tz := rng.randf_range(-16.2, 15.0)
		var on_north := tz < _north_cliff_z(tx) - 0.95
		var on_east := tx > _east_cliff_x(tz) + 0.95
		if not (on_north or on_east):
			continue
		var p2 := Vector2(tx, tz)
		if _too_close_2d(p2, placed_trees, 1.85):
			continue
		placed_trees.append(p2)
		var use_anc := rng.randf() > 0.52 and not anc_trees.is_empty()
		var tex: Texture2D = anc_trees[rng.randi_range(0, anc_trees.size() - 1)] if use_anc else tex_ashpine
		var sc := rng.randf_range(0.95, 1.24) if use_anc else rng.randf_range(1.28, 1.72)
		var sink := -8.0 if use_anc else -13.0
		var tint := Color(rng.randf_range(0.80, 0.96), rng.randf_range(0.86, 1.0), rng.randf_range(0.86, 1.02))
		_add_foliage_sprite(tex, _snap_ground(tx, tz), sc, sink, 0.0, true, 1.9, tint, rng.randf() > 0.5)

	# ---- 4. 轻量化前景边角框景树（仅留极左右边角并缩小体量，绝不遮挡主视野与水潭）----
	for fg_pt in [Vector2(-13.8, 11.8), Vector2(8.2, 11.4)]:
		var tint := Color(0.72, 0.78, 0.75)
		_add_foliage_sprite(tex_ashpine, _snap_ground(fg_pt.x, fg_pt.y), 0.92, -13.0, 0.0, true, 1.3, tint, false, true, true)

	# ---- 5. 路边/水岸/崖脚低矮地被细节（调矮灌木尺寸，保持通透呼吸感）----
	for _i in 300:
		var gx := rng.randf_range(-18.5, 9.2)
		var gz := rng.randf_range(-6.8, 11.5)
		if gz < _north_cliff_z(gx) + 0.15 or gx > _east_cliff_x(gz) - 0.15:
			continue
		if gx > 0.8 and gx < 6.6 and gz < 0.9 and gz > -4.0:
			continue
		var d_road := _dist_to_roads(Vector2(gx, gz))
		var pd := _pond_norm_dist(gx, gz)
		# 避开路面正中与深水区，保持路径完全干净
		if d_road < 1.35 or pd < 1.02:
			continue
		var near_edge := (d_road < 2.45) or (pd < 1.42)
		if not near_edge and rng.randf() > 0.35:
			continue

		var roll := rng.randf()
		var tex: Texture2D = null
		var sc := 0.72
		if roll < 0.38 and not anc_tuft.is_empty():
			tex = anc_tuft[rng.randi_range(0, anc_tuft.size() - 1)]
			sc = rng.randf_range(0.56, 0.78)
		elif roll < 0.64 and not anc_ferns.is_empty():
			tex = anc_ferns[rng.randi_range(0, anc_ferns.size() - 1)]
			sc = rng.randf_range(0.64, 0.88)
		elif roll < 0.80 and not anc_bush.is_empty():
			tex = anc_bush[rng.randi_range(0, anc_bush.size() - 1)]
			sc = rng.randf_range(0.60, 0.80)
		elif roll < 0.90 and not octo_bushes.is_empty():
			tex = octo_bushes[rng.randi_range(0, octo_bushes.size() - 1)]
			sc = rng.randf_range(0.76, 0.96)
		elif not rocks.is_empty():
			tex = rocks[rng.randi_range(0, rocks.size() - 1)]
			sc = rng.randf_range(1.05, 1.42)
		if tex != null:
			_add_foliage_sprite(tex, _snap_ground(gx, gz), sc, -2.0, 0.0, false, 0.0, Color.WHITE, rng.randf() > 0.5, false)

	# 沿崖脚补一圈低模 3D 苔藓巨石，让悬崖过渡更有重量感
	var boulder_mat := StandardMaterial3D.new()
	boulder_mat.albedo_color = Color(0.36, 0.38, 0.32)
	boulder_mat.roughness = 0.95
	for bx in [-13.5, -8.8, -4.4, 0.6, 5.2, 8.6]:
		var bz := _north_cliff_z(bx) + 0.45
		var b := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.45, 0.78)
		sm.height = sm.radius * 1.25
		sm.radial_segments = 8
		sm.rings = 5
		b.mesh = sm
		b.material_override = boulder_mat
		b.position = _snap_ground(bx, bz, sm.radius * 0.25)
		b.scale = Vector3(1.25, 0.85, 0.95)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(b)


func _add_foliage_sprite(
	tex: Texture2D,
	pos: Vector3,
	scale_mul: float,
	y_pad_px := 0.0,
	block_r := 0.0,
	sway := false,
	blob_d := 0.0,
	tint := Color.WHITE,
	flip_h := false,
	cast_sh := true,
	can_occlude := false
) -> Sprite3D:
	if tex == null:
		return null
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = PIXEL_SIZE * scale_mul
	spr.centered = false
	spr.offset = Vector2(-float(tex.get_width()) * 0.5, y_pad_px)
	spr.flip_h = flip_h
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.modulate = tint
	spr.position = pos
	spr.rotation_degrees.x = -7.0
	add_child(spr)

	if blob_d > 0.05:
		_add_blob_shadow(spr, blob_d)
	if block_r > 0.05:
		_blocks.append(Vector3(pos.x, pos.z, block_r))
	if sway:
		_sway_trees.append({
			"node": spr,
			"phase": pos.x * 0.73 + pos.z * 0.51,
			"amp": randf_range(0.55, 1.15),
		})
	if can_occlude:
		_occluder_trees.append({
			"node": spr,
			"base_color": tint,
			"alpha": 1.0,
		})
	return spr


func _too_close_2d(p: Vector2, arr: Array[Vector2], min_d: float) -> bool:
	var min2 := min_d * min_d
	for q in arr:
		if p.distance_squared_to(q) < min2:
			return true
	return false


func _load_tex_list(paths: Array[String]) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	for p in paths:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				out.append(t)
	return out


# ==============================================================================
# 6. 头顶隐形树冠遮光片（Dappled Sunlight 真实斑驳树影）+ 森林丁达尔斜射阳光
# ==============================================================================

func _build_canopy_shadow_casters() -> void:
	# 细碎针叶镂空松枝投影片：在道路外缘与草坪上投射自然斑驳的林间叶影，绝不在角色正背后形成生硬圆块！
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 8849
	for _i in 46:
		var cx := rng.randf_range(8.0, 56.0)
		var cy := rng.randf_range(8.0, 56.0)
		var rx := rng.randf_range(2.2, 5.2)
		var ry := rng.randf_range(1.2, 3.0)
		for y in range(maxi(0, int(cy - ry - 1)), mini(64, int(cy + ry + 2))):
			for x in range(maxi(0, int(cx - rx - 1)), mini(64, int(cx + rx + 2))):
				var dx := (float(x) - cx) / rx
				var dy := (float(y) - cy) / ry
				if dx * dx + dy * dy <= 1.0:
					img.set_pixel(x, y, Color(1, 1, 1, 1))

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# 布置在林缘、外圈草地与远方林道上方，留出十字路口与卡兹主位一片通透暖阳
	var spots := [
		Vector3(-11.0, 8.2, -1.5), Vector3(-7.8, 8.6, 3.2), Vector3(-3.2, 8.8, -5.2),
		Vector3(3.8, 8.4, -2.8), Vector3(5.6, 8.2, 4.2), Vector3(-7.5, 8.5, 7.6),
		Vector3(1.2, 8.6, 8.6), Vector3(-13.0, 8.2, 3.5),
	]
	for sp in spots:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(5.0, 5.0)
		mi.mesh = pm
		mi.material_override = mat
		mi.position = sp
		mi.rotation_degrees.y = rng.randf_range(0.0, 360.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(mi)


func _build_godrays() -> void:
	# 森林林隙洒下的 4 束金色斜射丁达尔阳光柱（柔润克制，绝不把神木和草地漂白！）
	var ray_specs := [
		{"pos": Vector3(-6.2, 3.8, -0.2), "size": Vector2(2.8, 9.2), "alpha": 0.14},
		{"pos": Vector3(-0.6, 4.4, -2.5), "size": Vector2(3.2, 9.8), "alpha": 0.16},
		{"pos": Vector3(-1.4, 3.5, 4.8), "size": Vector2(3.0, 9.0), "alpha": 0.13},
		{"pos": Vector3(3.8, 4.0, -0.8), "size": Vector2(2.6, 8.8), "alpha": 0.12},
	]
	for spec in ray_specs:
		var root := Node3D.new()
		root.position = spec["pos"] as Vector3
		root.rotation_degrees = Vector3(-16.0, 12.0, -24.0)
		var sz := spec["size"] as Vector2
		var base_a := float(spec["alpha"])
		for ry in [0.0, 32.0]:
			var quad := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = sz
			quad.mesh = qm
			var sm := ShaderMaterial.new()
			sm.shader = GODRAY_SHADER
			sm.set_shader_parameter("ray_color", Color(1.0, 0.90, 0.60, base_a if ry == 0.0 else base_a * 0.55))
			quad.material_override = sm
			quad.rotation_degrees.y = ry
			root.add_child(quad)
		add_child(root)
		_godrays.append(root)


# ==============================================================================
# 7. 新版 20+ 背大剑卡兹 & 3 只真 3D 巡逻地狱犬
# ==============================================================================

func _build_actors() -> void:
	# 20+ 背大剑狼尾卡兹（直接读最新替换的 res://assets/kaz-green/，自动锚定脚底零跳动，身高严格 ~1.72m）
	_kaz = Node3D.new()
	_kaz.position = _snap_ground(-4.2, 1.35)
	add_child(_kaz)

	_kaz_spr = AnimatedSprite3D.new()
	_kaz_spr.sprite_frames = _build_kaz_armed_frames()
	_kaz_spr.pixel_size = PIXEL_SIZE * 1.33
	_kaz_spr.centered = false
	# 112x112 帧中脚底统一在 y=83（距画布底 29px），offset.y = -29 让脚底严丝合缝踩在 3D 地面 y=0！
	_kaz_spr.offset = Vector2(-56.0, -29.0)
	_kaz_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_kaz_spr.shaded = true
	_kaz_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_kaz_spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_kaz_spr.rotation_degrees.x = -7.0
	_kaz.add_child(_kaz_spr)
	_add_blob_shadow(_kaz, 0.68)
	_set_kaz_idle()

	# 3 只林间明雷：北环神木红眼头目犬（精英原地镇守不动）+ 2 只普通遭遇明雷（复用通用暗影明雷 4 向巡逻，进战仍为野狗）
	var hound_specs := [
		{
			"name": "灰松林头目犬",
			"leader": true,
			"pts": [Vector2(1.7, -3.15)],
			"speed": 0.0,
			"scale": 1.38,
		},
		{
			"name": "林间暗影",
			"leader": false,
			"pts": [Vector2(3.2, -1.2), Vector2(4.8, -1.2), Vector2(4.8, -2.3), Vector2(3.2, -2.3)],
			"speed": 1.65,
			"scale": 1.42,
		},
		{
			"name": "林间暗影",
			"leader": false,
			"pts": [Vector2(3.3, 1.45), Vector2(4.7, 1.45), Vector2(4.7, 2.5), Vector2(3.3, 2.5)],
			"speed": 1.55,
			"scale": 1.42,
		},
	]
	var hound_sf := _build_hellhound_frames()
	var roamer_sf := _build_roamer_frames()
	for spec in hound_specs:
		var is_leader := bool(spec["leader"])
		var pts := spec["pts"] as Array
		var p0 := pts[0] as Vector2
		var host := Node3D.new()
		host.position = _snap_ground(p0.x, p0.y)
		add_child(host)

		var spr := AnimatedSprite3D.new()
		spr.sprite_frames = hound_sf if is_leader else roamer_sf
		spr.pixel_size = PIXEL_SIZE * float(spec["scale"])
		spr.centered = false
		spr.offset = Vector2(-32.0, -4.0) if is_leader else Vector2(-48.0, -11.0)
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = true
		spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
		spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		spr.rotation_degrees.x = -7.0
		if is_leader:
			spr.modulate = Color(1.06, 0.92, 1.04)
			_add_point_light(host.position + Vector3(0.0, 0.55, 0.2), Color(0.62, 0.28, 0.95), 0.42, 2.4, 0.08, "boss")
			# 精英原地镇守，停在正南站立帧
			spr.animation = "south"
			spr.stop()
			spr.frame = 0
			_attach_leader_qi(host)
		else:
			spr.play("south")
			# 通用暗影明雷脚底微弱暗紫魔息光环
			var aura := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(1.35, 1.05)
			aura.mesh = pm
			var amat := StandardMaterial3D.new()
			amat.albedo_texture = _make_soft_dot_tex()
			amat.albedo_color = Color(0.56, 0.22, 0.86, 0.32)
			amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			amat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			amat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			aura.material_override = amat
			aura.position = Vector3(0.0, 0.025, 0.0)
			host.add_child(aura)
		host.add_child(spr)
		_add_blob_shadow(host, 0.78 if is_leader else 0.72)

		_hounds.append({
			"node": host,
			"spr": spr,
			"pts": pts,
			"idx": 1 if pts.size() > 1 else 0,
			"speed": float(spec["speed"]),
			"name": str(spec["name"]),
			"leader": is_leader,
		})


## 把 64×64 背大剑站姿居中贴入 112×112（foot_y=83）画布，与 walk/ 帧完全同锚点、零跳动！
func _pad_64_to_112(tex: Texture2D) -> Texture2D:
	if tex == null:
		return null
	var src := tex.get_image()
	if src == null:
		return tex
	if src.get_width() == 112 and src.get_height() == 112:
		return tex
	var dst := Image.create(112, 112, false, Image.FORMAT_RGBA8)
	dst.fill(Color(0, 0, 0, 0))
	# 64×64 站姿脚底在 y=63，目标脚底在 y=83，因此垂直起点 y = 83 - 63 = 20，水平居中 x = (112-64)/2 = 24
	dst.blit_rect(src, Rect2i(0, 0, src.get_width(), src.get_height()), Vector2i(24, 20))
	return ImageTexture.create_from_image(dst)


func _build_kaz_armed_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	for d in PLAYER_DIRS:
		var ds := str(d)
		var idle_name := "idle-" + ds
		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 1.0)
		sf.set_animation_loop(idle_name, false)
		var idle_p := "res://assets/kaz-green/%s.png" % ds
		if ResourceLoader.exists(idle_p):
			sf.add_frame(idle_name, _pad_64_to_112(load(idle_p) as Texture2D))

		sf.add_animation(ds)
		sf.set_animation_speed(ds, 9.5)
		sf.set_animation_loop(ds, true)
		for i in 8:
			var wp := "res://assets/kaz-green/walk/walk-%s-%d.png" % [ds, i]
			if ResourceLoader.exists(wp):
				sf.add_frame(ds, load(wp) as Texture2D)
	return sf


func _build_hellhound_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	for d in PLAYER_DIRS:
		var ds := str(d)
		sf.add_animation(ds)
		sf.set_animation_speed(ds, 8.5)
		sf.set_animation_loop(ds, true)
		for i in 6:
			var p := "res://assets/hellhound/walk-%s-%d.png" % [ds, i]
			if ResourceLoader.exists(p):
				sf.add_frame(ds, load(p) as Texture2D)
	return sf


func _build_roamer_frames() -> SpriteFrames:
	# 复用全局通用探索明雷（魔息暗影 4 向×6 帧）
	var sf := SpriteFrames.new()
	for ds in ["south", "west", "north", "east"]:
		sf.add_animation(ds)
		sf.set_animation_speed(ds, 7.5)
		sf.set_animation_loop(ds, true)
		for i in 6:
			var p := "res://assets/enemies/shadow_roamer/walk/walk-%s-%d.png" % [ds, i]
			if ResourceLoader.exists(p):
				sf.add_frame(ds, load(p) as Texture2D)
	return sf


func _set_kaz_idle() -> void:
	if _kaz_spr == null:
		return
	var idle_anim := "idle-" + _kaz_facing
	if _kaz_spr.sprite_frames.has_animation(idle_anim):
		_kaz_spr.animation = idle_anim
	else:
		_kaz_spr.animation = _kaz_facing
	_kaz_spr.stop()
	_kaz_spr.frame = 0


# ==============================================================================
# 8. 空气感粒子（林间微风飘叶 + 阳光微尘/暮林萤火虫）
# ==============================================================================

func _make_soft_dot_tex() -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var nx := (float(x) - 7.5) / 7.5
			var ny := (float(y) - 7.5) / 7.5
			var r := sqrt(nx * nx + ny * ny)
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


func _make_pixel_leaf_tex() -> ImageTexture:
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var pts := [
		Vector2i(2, 8), Vector2i(3, 7), Vector2i(3, 8), Vector2i(4, 6), Vector2i(4, 7),
		Vector2i(5, 5), Vector2i(5, 6), Vector2i(5, 7), Vector2i(6, 4), Vector2i(6, 5),
		Vector2i(6, 6), Vector2i(7, 3), Vector2i(7, 4), Vector2i(7, 5), Vector2i(8, 3),
		Vector2i(8, 4), Vector2i(9, 2),
	]
	for p in pts:
		var hi := 1.0 if (p.x + p.y) % 2 == 0 else 0.82
		img.set_pixel(p.x, p.y, Color(hi, hi, hi * 0.85, 1.0))
	return ImageTexture.create_from_image(img)


func _build_atmosphere_particles() -> void:
	# 1. 林间缓缓飘落的像素小树叶（带真实叶形轮廓，避开镜头脸前防大贴片穿帮）
	_leaf_particles = CPUParticles3D.new()
	_leaf_particles.position = Vector3(-1.0, 4.4, -0.5)
	_leaf_particles.amount = 30
	_leaf_particles.lifetime = 8.0
	_leaf_particles.preprocess = 5.0
	_leaf_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_leaf_particles.emission_box_extents = Vector3(11.5, 1.1, 6.2)
	_leaf_particles.gravity = Vector3(0.24, -0.28, 0.06)
	_leaf_particles.initial_velocity_min = 0.08
	_leaf_particles.initial_velocity_max = 0.18
	_leaf_particles.angular_velocity_min = -45.0
	_leaf_particles.angular_velocity_max = 45.0
	var lq := QuadMesh.new()
	lq.size = Vector2(0.14, 0.14)
	var lm := StandardMaterial3D.new()
	lm.albedo_texture = _make_pixel_leaf_tex()
	lm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	lm.albedo_color = Color(0.68, 0.80, 0.36, 0.92)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lq.material = lm
	_leaf_particles.mesh = lq
	add_child(_leaf_particles)

	# 2. 林间浮游柔光圆点微尘（暮林模式下化为璀璨柔晕森林萤火虫，彻底告别白色小方块！）
	_fireflies = CPUParticles3D.new()
	_fireflies.position = Vector3(-1.5, 1.35, 1.2)
	_fireflies.amount = 48
	_fireflies.lifetime = 5.2
	_fireflies.preprocess = 3.2
	_fireflies.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_fireflies.emission_box_extents = Vector3(10.5, 0.95, 6.8)
	_fireflies.gravity = Vector3(0.03, 0.05, -0.02)
	_fireflies.initial_velocity_min = 0.04
	_fireflies.initial_velocity_max = 0.11
	var fq := QuadMesh.new()
	fq.size = Vector2(0.14, 0.14)
	var fm := StandardMaterial3D.new()
	fm.albedo_texture = _make_soft_dot_tex()
	fm.albedo_color = Color(1.0, 0.92, 0.56, 0.72)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fq.material = fm
	_fireflies.mesh = fq
	add_child(_fireflies)


# ==============================================================================
# 9. HD-2D 镜头、后期调色、光源切换与通用辅助
# ==============================================================================

func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.fov = 30.0
	_camera.near = 0.4
	_camera.far = 90.0
	add_child(_camera)
	_camera.make_current()


func _build_post_fx() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post_mat = ShaderMaterial.new()
	_post_mat.shader = POST_SHADER
	# 野外森林专属景深与 Bloom 参数：中段角色清脆，前景树冠与远崖柔美散焦
	_post_mat.set_shader_parameter("focus_center", 0.54)
	_post_mat.set_shader_parameter("focus_band", 0.22)
	_post_mat.set_shader_parameter("top_blur", 1.35)
	_post_mat.set_shader_parameter("bottom_blur", 2.05)
	_post_mat.set_shader_parameter("bloom_threshold", 0.76)
	_post_mat.set_shader_parameter("bloom_strength", 0.28)
	_post_mat.set_shader_parameter("vignette_strength", 0.26)
	_post_mat.set_shader_parameter("warmth", 0.06)
	_post_rect.material = _post_mat
	layer.add_child(_post_rect)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 20
	add_child(_hud_layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 38)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.05, 0.08, 0.11, 0.84), Color(0.84, 0.76, 0.52, 0.86), 3, 1
	))
	var mg := MarginContainer.new()
	mg.add_theme_constant_override("margin_left", 9)
	mg.add_theme_constant_override("margin_right", 9)
	mg.add_theme_constant_override("margin_top", 4)
	mg.add_theme_constant_override("margin_bottom", 4)
	panel.add_child(mg)
	_hud_label = Label.new()
	_hud_label.add_theme_font_override("font", _font)
	_hud_label.add_theme_font_size_override("font_size", 10)
	_hud_label.add_theme_color_override("font_color", Color(0.96, 0.92, 0.78))
	mg.add_child(_hud_label)
	UiFeedback.add_gold_corners(panel, Color(0.95, 0.85, 0.58, 0.85), 4.0, 2.0)
	_hud_layer.add_child(panel)
	# 调试：左上角实时显示鼠标世界坐标；独立于 HUD，避免被菜单层盖住
	var coord_layer := CanvasLayer.new()
	coord_layer.layer = 30
	add_child(coord_layer)
	_coord = Label.new()
	_coord.position = Vector2(176.0, 8.0)
	_coord.size = Vector2(150.0, 20.0)
	_coord.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coord.add_theme_font_override("font", _font)
	_coord.add_theme_font_size_override("font_size", 12)
	_coord.add_theme_color_override("font_color", Color(1.0, 0.92, 0.35))
	_coord.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_coord.add_theme_constant_override("outline_size", 3)
	_coord.text = "-- , --"
	coord_layer.add_child(_coord)

	_hint_label = Label.new()
	_hint_label.position = Vector2(10, 338)
	_hint_label.size = Vector2(620, 18)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_override("font", _font)
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.92, 0.80, 0.92))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.04, 0.94))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.text = "WASD/左键走路 · 贴上魔物开战 · 右键交互 · [4]/[V]切视角 · 滚轮缩放 · [M]大地图"
	_hud_layer.add_child(_hint_label)
	_refresh_hud()


func _refresh_hud() -> void:
	if _hud_label == null:
		return
	var time_str := "薄雾暮林" if _twilight_mode else "林间暖阳"
	var cam_names := ["游玩近景", "高俯视宽视野", "林谷全景"]
	var cam_str := str(cam_names[_cam_mode % cam_names.size()])
	if _quest_shown:
		var quest_str := "讨伐魔物 %d/3" % _kills if _kills < 3 else "讨伐完成（西口返城）"
		_hud_label.text = "灰松林 · %s · %s · %s" % [quest_str, time_str, cam_str]
	else:
		_hud_label.text = "灰松林 · %s · %s" % [time_str, cam_str]


func _build_gate_markers_3d() -> void:
	# 3D 贴地路标箭头：西口回城绿箭、东崖石阶暂封灰箭（进战自动隐藏）
	for spec in [
		{"tex": EXIT_TEX, "pos": Vector2(-17.8, 1.0), "scale": 1.35},
		{"tex": LOCK_RIGHT_TEX, "pos": Vector2(8.3, 0.35), "scale": 1.20},
	]:
		var p := str(spec["tex"])
		if not ResourceLoader.exists(p):
			continue
		var spr := Sprite3D.new()
		spr.texture = load(p) as Texture2D
		spr.pixel_size = PIXEL_SIZE * float(spec["scale"])
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = false
		spr.no_depth_test = false
		spr.rotation_degrees.x = -55.0
		var pt := spec["pos"] as Vector2
		spr.position = _snap_ground(pt.x, pt.y, 0.14)
		add_child(spr)
		_gate_sprites.append(spr)


func _build_toast() -> void:
	# 与旧版一致的顶部镶金短提示横幅（首杀弹出「林间畸变魔物」）
	_toast = CanvasLayer.new()
	_toast.layer = 22
	_toast.visible = false
	add_child(_toast)
	var bar := Panel.new()
	bar.position = Vector2(210, 10)
	bar.size = Vector2(220, 24)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.07, 0.09, 0.14, 0.88),
		Color(0.88, 0.78, 0.54, 0.84),
		3, 1
	))
	UiFeedback.add_gold_corners(bar, Color(0.95, 0.85, 0.58, 0.85), 4.0, 2.0)
	_toast.add_child(bar)
	var label := Label.new()
	label.position = Vector2.ZERO
	label.size = bar.size
	label.text = FIRST_KILL_TIP
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 11)
	label.add_theme_color_override("font_color", Color(0.96, 0.91, 0.78))
	bar.add_child(label)


func _show_tip() -> void:
	if _toast == null or _toast.get_child_count() == 0:
		return
	var panel := _toast.get_child(0) as Control
	if panel == null:
		return
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	panel.modulate = Color.WHITE
	_toast.visible = true
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.8)
	_toast_tween.tween_property(panel, "modulate:a", 0.0, 0.3)
	_toast_tween.finished.connect(func() -> void:
		if _toast != null:
			_toast.visible = false
		if is_instance_valid(panel):
			panel.modulate = Color.WHITE
	)


func _drop_scene_cover() -> void:
	var held := get_tree().root.get_node_or_null("SceneCover")
	if held != null:
		held.queue_free()


func _play_start_cover_then_entrance() -> void:
	_scripted = true
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0.04, 0.05, 0.07, 1.0)
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	var tw := create_tween()
	tw.tween_interval(0.10)
	tw.tween_property(rect, "color:a", 0.0, 0.32)
	tw.finished.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
		_begin_entrance()
	)


func _begin_entrance() -> void:
	_scripted = true
	_entering = true
	_enter_age = 0
	_kaz_target = _snap_ground(-11.4, 0.85)
	_kaz_has_target = true


func _finish_entrance() -> void:
	_scripted = false
	_quest_shown = true
	_refresh_hud()


func _show_emote_3d(actor: Node3D, kind: String, duration := 1.1) -> void:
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


func _bounce_3d(node: Node3D, height := 0.22) -> void:
	if node == null or not is_instance_valid(node):
		return
	var y0 := node.position.y
	var tw := create_tween()
	tw.tween_property(node, "position:y", y0 + height, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node, "position:y", y0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func _nod_3d(node: Node3D) -> void:
	if node == null or not is_instance_valid(node):
		return
	var y0 := node.position.y
	var tw := create_tween()
	tw.tween_property(node, "position:y", y0 - 0.07, 0.08)
	tw.tween_property(node, "position:y", y0, 0.10)


func _shake_3d(node: Node3D, amp := 0.14) -> void:
	if node == null or not is_instance_valid(node):
		return
	var p0 := node.position
	var tw := create_tween()
	for dx in [amp, -amp, amp * 0.7, -amp * 0.7, 0.0]:
		tw.tween_property(node, "position:x", p0.x + dx, 0.045)


func _camera_shake_3d(amp := 0.16, duration := 0.28) -> void:
	var steps := 6
	var step_t := duration / float(steps)
	var tw := create_tween()
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		var off := Vector3((amp if i % 2 == 0 else -amp) * k, amp * 0.55 * k * (-1.0 if i % 2 == 0 else 1.0), 0.0)
		tw.tween_property(self, "_cam_shake_offset", off, step_t)
	tw.tween_property(self, "_cam_shake_offset", Vector3.ZERO, 0.04)


func _build_battle_and_menu() -> void:
	_battle = preload("res://scripts/battle.gd").new() as CanvasLayer
	_battle.connect("finished", _on_battle_finished)
	add_child(_battle)
	_menu = preload("res://scripts/game_menu.gd").new() as CanvasLayer
	add_child(_menu)
	_menu.call("bind_battle", _battle)

	# 进战上下合幕（先闭幕待战斗 UI 渲染好再拉开，丝滑过渡）
	var veil_layer := CanvasLayer.new()
	veil_layer.layer = 40
	add_child(veil_layer)
	_veil_top = _make_veil_bar(veil_layer)
	_veil_bot = _make_veil_bar(veil_layer)
	_veil_top.position = Vector2(0, -180)
	_veil_bot.position = Vector2(0, 360)

	if not _shot:
		_forest_bgm = _make_bgm(FOREST_BGM, -12.0)
		_battle_bgm = _make_bgm(BATTLE_BGM, -10.0)
		if _forest_bgm.stream != null:
			_forest_bgm.play()


func _make_veil_bar(layer: CanvasLayer) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color(0.05, 0.04, 0.03)
	bar.size = Vector2(640, 180)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	return bar


func _make_bgm(path: String, volume: float) -> AudioStreamPlayer:
	var audio := AudioStreamPlayer.new()
	if ResourceLoader.exists(path):
		var stream := load(path)
		if stream is AudioStreamMP3:
			(stream as AudioStreamMP3).loop = true
		audio.stream = stream
	audio.volume_db = volume
	add_child(audio)
	return audio


func _switch_bgm(to_battle: bool) -> void:
	if _forest_bgm == null or _battle_bgm == null:
		return
	if to_battle:
		_forest_bgm.stop()
		if _battle_bgm.stream != null:
			_battle_bgm.play()
	else:
		_battle_bgm.stop()
		if _forest_bgm.stream != null:
			_forest_bgm.play()


func _enter_battle(hound_entry: Dictionary) -> void:
	if _in_battle or _leaving_map or hound_entry.is_empty():
		return
	# 进战时终止入场脚本并关闭任何未点完的对白气泡，防止盖在战斗界面上
	_entering = false
	if _talk_open:
		_talk_open = false
		_talk_next = Callable()
		if _talk_bubble != null:
			_talk_bubble.hide_bubble()
	_in_battle = true
	_engaged = hound_entry
	_kaz_has_target = false
	_set_kaz_idle()
	_close_veil(_reveal_battle)


func _reveal_battle() -> void:
	_switch_bgm(true)
	if _kaz != null:
		_kaz.visible = false
	if _hud_layer != null:
		_hud_layer.visible = false
	if _toast != null:
		_toast.visible = false
	for gs in _gate_sprites:
		if is_instance_valid(gs):
			gs.visible = false
	for h in _hounds:
		var node := h["node"] as Node3D
		if is_instance_valid(node):
			node.visible = false
	if not _battle.is_connected("shown", _open_veil):
		_battle.connect("shown", _open_veil, CONNECT_ONE_SHOT)
	_battle.call("open_fight", bool(_engaged.get("leader", false)))


func _close_veil(then: Callable) -> void:
	if _veil_tween != null and _veil_tween.is_valid():
		_veil_tween.kill()
	_veil_top.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil_bot.mouse_filter = Control.MOUSE_FILTER_STOP
	_veil_tween = create_tween().set_parallel(true)
	_veil_tween.tween_property(_veil_top, "position", Vector2(0, 0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_veil_tween.tween_property(_veil_bot, "position", Vector2(0, 180), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_veil_tween.chain().tween_callback(then)


func _open_veil() -> void:
	if _veil_tween != null and _veil_tween.is_valid():
		_veil_tween.kill()
	_veil_tween = create_tween().set_parallel(true)
	_veil_tween.tween_property(_veil_top, "position", Vector2(0, -180), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_veil_tween.tween_property(_veil_bot, "position", Vector2(0, 360), 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_veil_tween.chain().tween_callback(func() -> void:
		_veil_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_veil_bot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


func _on_battle_finished(result: String) -> void:
	_switch_bgm(false)
	_in_battle = false
	if _hud_layer != null:
		_hud_layer.visible = true
	for gs in _gate_sprites:
		if is_instance_valid(gs):
			gs.visible = true
	if _kaz != null:
		_kaz.visible = true
	var first_kill := false
	var quota_done := false
	if not _engaged.is_empty():
		var hnode := _engaged["node"] as Node3D
		if result == "win":
			_hounds.erase(_engaged)
			if is_instance_valid(hnode):
				hnode.queue_free()
			_kills += 1
			_quest_shown = true
			_refresh_hud()
			first_kill = _kills == 1 and not _tip_seen
			if first_kill:
				_tip_seen = true
			quota_done = _kills == 3
		elif result == "lose" and PartyData.checkpoint_scene == "res://scenes/forest.tscn":
			var cp := PartyData.checkpoint_pos + Vector2(0.0, 0.75)
			if PartyData.party_hp <= 0:
				PartyData.set_party_hp(1)
			_kaz.position = Vector3(cp.x, _foot_y(cp.x, cp.y), cp.y)
			_battle_cooldown = 1.6
		else:
			# 撤退：把卡兹拉离敌方一段距离并给 1.6s 遇敌保护，避免原地再次触发
			if is_instance_valid(hnode):
				var away := Vector2(_kaz.position.x - hnode.position.x, _kaz.position.z - hnode.position.z)
				if away.length_squared() < 0.01:
					away = Vector2(-1.0, 0.5)
				away = away.normalized()
				for dist in [2.4, 1.8, 1.2]:
					var nx := clampf(_kaz.position.x + away.x * dist, -18.5, 8.6)
					var nz := clampf(_kaz.position.z + away.y * dist, -6.5, 10.6)
					if _can_walk_to(nx, nz):
						_kaz.position = Vector3(nx, _foot_y(nx, nz), nz)
						break
			_battle_cooldown = 1.6
	_engaged = {}
	_scripted = false
	_leader_hold = true
	for h in _hounds:
		var node := h["node"] as Node3D
		if is_instance_valid(node):
			node.visible = true
	if first_kill:
		_show_tip()
	elif quota_done:
		_show_done()


func _show_done() -> void:
	# 三只都解决了，卡兹收一句，再让人走回西口返城
	_scripted = true
	_kaz_has_target = false
	_set_kaz_idle()
	_nod_3d(_kaz)
	_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", DONE_LINE, _close_done)


func _close_done() -> void:
	_scripted = false


func _make_pixel_wave_tex() -> ImageTexture:
	if _wave_tex != null:
		return _wave_tex
	var n := 48
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := float(n - 1) * 0.5
	for y in n:
		for x in n:
			var dx := float(x) - c
			var dy := float(y) - c
			var r := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx)
			var gap := sin(ang * 4.0) > 0.55
			if r >= 16.0 and r <= 18.4 and not gap:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif r >= 19.6 and r <= 21.0 and sin(ang * 8.0) > 0.7:
				img.set_pixel(x, y, Color(1, 1, 1, 0.85))
	_wave_tex = ImageTexture.create_from_image(img)
	return _wave_tex


func _add_roar_ring(root: Node3D, local_pos: Vector3, rot: Vector3, col: Color) -> StandardMaterial3D:
	var ring := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.0, 1.0)
	ring.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_pixel_wave_tex()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring.material_override = mat
	ring.position = local_pos
	ring.rotation_degrees = rot
	root.add_child(ring)
	return mat


func _spawn_roar_sphere(at: Vector3, delay: float, end_scale: float, col: Color) -> void:
	# 以胸口为球心，横圈叠竖圈一起胀开，镜头里能看见高度，不是贴地的一圈。
	var root := Node3D.new()
	root.position = at + Vector3(0.0, 0.78, 0.0)
	root.scale = Vector3.ONE * 0.34
	root.visible = delay <= 0.0
	add_child(root)
	var mats: Array[StandardMaterial3D] = [
		_add_roar_ring(root, Vector3(0.0, -0.42, 0.0), Vector3.ZERO, col),
		_add_roar_ring(root, Vector3.ZERO, Vector3.ZERO, col),
		_add_roar_ring(root, Vector3(0.0, 0.42, 0.0), Vector3.ZERO, col),
		_add_roar_ring(root, Vector3.ZERO, Vector3(-90.0, 0.0, 0.0), col),
		_add_roar_ring(root, Vector3.ZERO, Vector3(-90.0, 72.0, 0.0), col),
	]
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void:
			if is_instance_valid(root):
				root.visible = true
		)
	tw.tween_property(root, "scale", Vector3.ONE * end_scale, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for mat in mats:
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(func() -> void:
		if is_instance_valid(root):
			root.queue_free()
	)


func _attach_leader_qi(host: Node3D) -> void:
	# 复用下水道火盆的像素火焰，染紫后贴在身子两侧，让狗的轮廓留在前面。
	_leader_qi.clear()
	var frames := SpriteFrames.new()
	frames.add_animation("burn")
	frames.set_animation_speed("burn", 8.5)
	frames.set_animation_loop("burn", true)
	for i in 4:
		var path := "res://assets/sewer/brazier-flame-%d.png" % i
		if ResourceLoader.exists(path):
			frames.add_frame("burn", load(path))
	if frames.get_frame_count("burn") == 0:
		return
	var spots := [
		Vector3(-0.42, 0.38, -0.08),
		Vector3(0.4, 0.32, -0.06),
	]
	for i in spots.size():
		var w := AnimatedSprite3D.new()
		w.sprite_frames = frames
		w.play("burn")
		w.frame = i
		w.pixel_size = PIXEL_SIZE * 0.42
		w.centered = false
		w.offset = Vector2(-32.0, 0.0)
		w.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		w.shaded = false
		w.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
		w.modulate = Color(0.55, 0.22, 1.15, 0.82)
		w.position = spots[i]
		w.set_meta("base", spots[i])
		w.set_meta("phase", float(i) * 1.4)
		host.add_child(w)
		_leader_qi.append(w)


func _tick_leader_qi() -> void:
	if _leader_qi.is_empty():
		return
	var lift := 0.1 if _leader_roar_t >= 0.0 else 0.0
	for w in _leader_qi:
		var spr := w as Sprite3D
		if not is_instance_valid(spr):
			continue
		var base: Vector3 = spr.get_meta("base")
		var phase := float(spr.get_meta("phase"))
		spr.position = base + Vector3(0.0, sin(_elapsed * 2.4 + phase) * 0.04 + lift, 0.0)
		spr.modulate.a = 0.9 if _leader_roar_t >= 0.0 else 0.78


func _begin_leader_roar(entry: Dictionary) -> void:
	# 八方旅人式遇敌：身子一蹲再扬起，脚边扩出两圈像素音波，随后身上浮紫气。不播吼声。
	var node := entry["node"] as Node3D
	var spr := entry["spr"] as AnimatedSprite3D
	if not is_instance_valid(node) or not is_instance_valid(spr) or _kaz == null:
		return
	var to_kaz := Vector2(_kaz.position.x - node.position.x, _kaz.position.z - node.position.z)
	if to_kaz.length_squared() > 0.01:
		spr.animation = _vec_to_dir(to_kaz.normalized())
		spr.stop()
		spr.frame = 0
	_leader_roar_base_y = node.position.y
	_leader_roar_t = 0.0
	var at := node.position
	_spawn_roar_sphere(at, 0.0, 3.7, Color(0.94, 0.90, 1.0, 0.9))
	_spawn_roar_sphere(at, 0.1, 4.6, Color(0.55, 0.24, 0.98, 0.72))
	_camera_shake_3d(0.05, 0.16)


func _tick_leader_roar(delta: float) -> void:
	if _leader_roar_t < 0.0:
		return
	_leader_roar_t += delta
	var node: Node3D = null
	var spr: AnimatedSprite3D = null
	for h in _hounds:
		if bool(h.get("leader", false)):
			node = h["node"] as Node3D
			spr = h["spr"] as AnimatedSprite3D
			break
	if not is_instance_valid(node) or not is_instance_valid(spr):
		_leader_roar_t = -1.0
		return
	var t := _leader_roar_t
	if t < 0.07:
		spr.scale = Vector3(1.1, 0.82, 1.0)
		node.position.y = _leader_roar_base_y
	elif t < 0.22:
		var k := (t - 0.07) / 0.15
		spr.scale = Vector3(lerpf(1.1, 0.88, k), lerpf(0.82, 1.26, k), 1.0)
		node.position.y = _leader_roar_base_y + sin(k * PI) * 0.1
		spr.modulate = Color(1.4, 0.92, 1.28)
	elif t < 0.5:
		var k2 := (t - 0.22) / 0.28
		spr.scale = Vector3(lerpf(0.88, 1.0, k2), lerpf(1.26, 1.0, k2), 1.0)
		node.position.y = _leader_roar_base_y
		spr.modulate = Color(1.12, 0.86, 0.88).lerp(Color(1.08, 0.78, 1.16), k2)
	else:
		spr.scale = Vector3.ONE
		node.position.y = _leader_roar_base_y
		spr.modulate = Color(1.08, 0.78, 1.16)
		_leader_roar_t = -1.0


func _begin_leader(leader_entry: Dictionary) -> void:
	# 忠实还原旧版头目遇敌演出：冻结巡逻 → 头目面向卡兹 → 卡兹惊叹跳跃 + 台词 → 头目愤怒震屏咆哮 → 开战
	_scripted = true
	_leader_roar_t = -1.0
	_kaz_has_target = false
	_set_kaz_idle()
	var lnode := leader_entry["node"] as Node3D
	var lspr := leader_entry["spr"] as AnimatedSprite3D
	if is_instance_valid(lnode):
		lnode.position.y = _leader_roar_base_y if _leader_roar_base_y != 0.0 else lnode.position.y
	if is_instance_valid(lspr):
		lspr.scale = Vector3.ONE
	if is_instance_valid(lnode) and is_instance_valid(lspr):
		var to_kaz := Vector2(_kaz.position.x - lnode.position.x, _kaz.position.z - lnode.position.z)
		if to_kaz.length_squared() > 0.01:
			var face := _vec_to_dir(to_kaz.normalized())
			lspr.play(face)
			lspr.stop()
			lspr.frame = 0
		var to_leader := Vector2(lnode.position.x - _kaz.position.x, lnode.position.z - _kaz.position.z)
		if to_leader.length_squared() > 0.01:
			_kaz_facing = _vec_to_dir(to_leader.normalized())
			_set_kaz_idle()
	_show_emote_3d(_kaz, "alert", 1.0)
	_bounce_3d(_kaz, 0.24)
	_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", LEADER_LINE, _roar_then_fight.bind(leader_entry))


func _roar_then_fight(leader_entry: Dictionary) -> void:
	var lnode := leader_entry.get("node", null) as Node3D
	if lnode == null or not is_instance_valid(lnode):
		_scripted = false
		return
	_show_emote_3d(lnode, "anger", 0.85)
	_shake_3d(lnode, 0.16)
	_camera_shake_3d(0.18, 0.28)
	get_tree().create_timer(0.32).timeout.connect(func() -> void:
		if not _in_battle and is_instance_valid(lnode):
			_enter_battle(leader_entry)
	, CONNECT_ONE_SHOT)


func _begin_exit_block() -> void:
	# 忠实还原旧版西口拦路演出：保持朝向倒退三步 → 省略号 → 「得先完成任务才能回去。」
	_scripted = true
	_exit_backing = true
	_exit_hold_facing = true
	_exit_back_target = Vector2(-14.6, clampf(_kaz.position.z, 0.2, 1.8))
	_kaz_target = _snap_ground(_exit_back_target.x, _exit_back_target.y)
	_kaz_has_target = true


func _watch_exit_back() -> void:
	if _kaz_has_target:
		return
	_exit_backing = false
	_exit_hold_facing = false
	_set_kaz_idle()
	_show_emote_3d(_kaz, "ellipsis", 1.1)
	_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", EXIT_BLOCK_LINE, _close_exit_block)


func _close_exit_block() -> void:
	_scripted = false


func _go_world() -> void:
	get_tree().set_meta("land_on_map", true)
	get_tree().set_meta("forest_map", 0)
	get_tree().set_meta("forest_from_link", false)
	_fade_to_scene(WORLD_SCENE)


func _fade_to_scene(scene_path: String) -> void:
	if _leaving_map or not ResourceLoader.exists(scene_path):
		return
	_leaving_map = true
	_kaz_has_target = false
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	var rect := ColorRect.new()
	rect.color = Color(0.04, 0.05, 0.07, 0.0)
	rect.size = Vector2(640, 360)
	rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(rect)
	var tw := create_tween()
	tw.tween_property(rect, "color:a", 1.0, 0.26)
	tw.finished.connect(func() -> void:
		get_tree().change_scene_to_file(scene_path)
	)


func _apply_lighting_preset() -> void:
	if _env == null or _sun == null:
		return
	var e := _env.environment
	if _twilight_mode:
		_sky_mat.sky_top_color = Color(0.07, 0.11, 0.24)
		_sky_mat.sky_horizon_color = Color(0.24, 0.26, 0.42)
		_sky_mat.ground_horizon_color = Color(0.10, 0.14, 0.22)
		e.ambient_light_color = Color(0.16, 0.22, 0.38)
		e.ambient_light_energy = 0.42
		e.fog_light_color = Color(0.16, 0.20, 0.34)
		e.fog_density = 0.024
		_sun.light_color = Color(0.50, 0.66, 1.0)
		_sun.light_energy = 0.48
		_sun.rotation_degrees = Vector3(-42.0, -24.0, 0.0)
		if _water_mat != null:
			_water_mat.set_shader_parameter("night_factor", 0.85)
		if _post_mat != null:
			_post_mat.set_shader_parameter("warmth", 0.02)
			_post_mat.set_shader_parameter("bloom_strength", 0.34)
	else:
		_sky_mat.sky_top_color = Color(0.22, 0.42, 0.64)
		_sky_mat.sky_horizon_color = Color(0.74, 0.78, 0.68)
		_sky_mat.ground_horizon_color = Color(0.22, 0.32, 0.24)
		e.ambient_light_color = Color(0.18, 0.28, 0.34)
		e.ambient_light_energy = 0.42
		e.fog_light_color = Color(0.44, 0.56, 0.52)
		e.fog_density = 0.014
		_sun.light_color = Color(1.0, 0.84, 0.58)
		_sun.light_energy = 0.88
		_sun.rotation_degrees = Vector3(-36.0, 34.0, 0.0)
		if _water_mat != null:
			_water_mat.set_shader_parameter("night_factor", 0.0)
		if _post_mat != null:
			_post_mat.set_shader_parameter("warmth", 0.07)
			_post_mat.set_shader_parameter("bloom_threshold", 0.80)
			_post_mat.set_shader_parameter("bloom_strength", 0.20)

	for r in _godrays:
		r.visible = _rays_on
		for child in r.get_children():
			if child is MeshInstance3D:
				var sm := (child as MeshInstance3D).material_override as ShaderMaterial
				if sm != null:
					var col := Color(0.42, 0.64, 1.0, 0.13) if _twilight_mode else Color(1.0, 0.88, 0.54, 0.15)
					sm.set_shader_parameter("ray_color", col)

	for l in _lights:
		var node := l["node"] as OmniLight3D
		var tag := str(l["tag"])
		var base := float(l["base"])
		if tag == "shroom":
			node.light_energy = base * (2.35 if _twilight_mode else 0.75)
		elif tag == "fire" or tag == "lantern":
			node.light_energy = base * (1.42 if _twilight_mode else 0.88)
		else:
			node.light_energy = base * (1.35 if _twilight_mode else 0.80)

	if _fireflies != null and _fireflies.mesh is QuadMesh:
		var fm := (_fireflies.mesh as QuadMesh).material as StandardMaterial3D
		if fm != null:
			fm.albedo_color = Color(0.66, 1.0, 0.58, 0.96) if _twilight_mode else Color(1.0, 0.92, 0.56, 0.68)
			(_fireflies.mesh as QuadMesh).size = Vector2(0.18, 0.18) if _twilight_mode else Vector2(0.12, 0.12)

	if _post_rect != null:
		_post_rect.visible = _post_on
	_refresh_hud()


func _add_point_light(pos: Vector3, col: Color, energy: float, rng: float, flicker_amp: float, tag: String) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = rng
	light.omni_attenuation = 1.35
	light.shadow_enabled = false
	add_child(light)
	_lights.append({
		"node": light,
		"base": energy,
		"amp": flicker_amp,
		"phase": randf() * TAU,
		"tag": tag,
	})
	return light


func _add_blob_shadow(host: Node3D, diameter: float) -> void:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 32:
		for x in 32:
			var nx := (float(x) - 15.5) / 15.5
			var ny := (float(y) - 15.5) / 15.5
			var r2 := nx * nx + ny * ny
			if r2 < 1.0:
				var a := pow(1.0 - r2, 1.65) * 0.40
				img.set_pixel(x, y, Color(0.02, 0.04, 0.03, a))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter * 1.12, diameter * 0.72)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.material_override = mat
	mi.position = Vector3(0.0, 0.02, 0.0)
	host.add_child(mi)


func _place_glb_prop(glb_file: String, pos: Vector3, target_h: float, yaw_deg := 0.0, block_r := 0.0, min_rough := 0.85, tint := Color.WHITE) -> Node3D:
	var path := HOME_DIR + "glb/" + glb_file
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)
	var inst := scene.instantiate()
	root.add_child(inst)
	var aabb := _calc_local_aabb(inst, Transform3D.IDENTITY)
	if aabb.size.y > 0.0001:
		var s := target_h / aabb.size.y
		inst.scale = Vector3.ONE * s
		var center_xz := Vector3(aabb.position.x + aabb.size.x * 0.5, aabb.position.y, aabb.position.z + aabb.size.z * 0.5)
		inst.position = -center_xz * s
	_apply_pixel_3d_style(inst, min_rough, tint)
	if block_r > 0.05:
		_blocks.append(Vector3(pos.x, pos.z, block_r))
	return root


func _calc_local_aabb(node: Node, parent_xf: Transform3D) -> AABB:
	var cur_xf := parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	var merged := AABB()
	var has_any := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			merged = cur_xf * mi.mesh.get_aabb()
			has_any = true
	for child in node.get_children():
		var cb := _calc_local_aabb(child, cur_xf)
		if cb.size != Vector3.ZERO:
			merged = merged.merge(cb) if has_any else cb
			has_any = true
	return merged if has_any else AABB()


func _apply_pixel_3d_style(node: Node, min_rough: float, tint: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var orig := mi.get_active_material(si)
				if orig is StandardMaterial3D:
					var m := (orig as StandardMaterial3D).duplicate() as StandardMaterial3D
					m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					m.roughness = maxf(m.roughness, min_rough)
					m.metallic_specular = minf(m.metallic_specular, 0.22)
					if tint != Color.WHITE:
						m.albedo_color = m.albedo_color * tint
					mi.set_surface_override_material(si, m)
	for child in node.get_children():
		_apply_pixel_3d_style(child, min_rough, tint)


# ==============================================================================
# 10. 玩家操控、3D 地形贴地移动、地狱犬巡逻与互动
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if _in_battle or _leaving_map:
		return
	if _talk_open:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_advance_talk()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			if (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_E]:
				_advance_talk()
				get_viewport().set_input_as_handled()
		return
	if _scripted:
		return

	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo:
			match k.keycode:
				KEY_1:
					_post_on = not _post_on
					_apply_lighting_preset()
				KEY_2:
					_rays_on = not _rays_on
					_apply_lighting_preset()
				KEY_3:
					_twilight_mode = not _twilight_mode
					_apply_lighting_preset()
				KEY_4, KEY_V:
					_cam_mode = (_cam_mode + 1) % 3
					_refresh_hud()
				KEY_C:
					_cam_yaw_deg = 0.0
					_cam_zoom = 1.0
				KEY_M:
					_go_world()
				KEY_E, KEY_SPACE:
					_try_interact_nearest()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			if not mb.pressed:
				_interact_at_screen(mb.position)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_zoom = clampf(_cam_zoom - 0.08, 0.78, 1.38)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_zoom = clampf(_cam_zoom + 0.08, 0.78, 1.38)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _camera != null:
			var hit := _ground_hit(mb.position)
			if hit != Vector3.INF:
				_kaz_target = Vector3(clampf(hit.x, -18.5, 8.6), 0.0, clampf(hit.z, -6.4, 10.5))
				_kaz_has_target = true


func _ground_hit(screen: Vector2) -> Vector3:
	if _camera == null or _kaz == null:
		return Vector3.INF
	var from := _camera.project_ray_origin(screen)
	var dir := _camera.project_ray_normal(screen)
	if absf(dir.y) <= 0.001:
		return Vector3.INF
	var t := (_kaz.position.y - from.y) / dir.y
	if t <= 0.0:
		return Vector3.INF
	return from + dir * t


func _interact_at_screen(screen: Vector2) -> void:
	var hit := _ground_hit(screen)
	if hit == Vector3.INF:
		return
	_try_interact_at(hit)


func _try_interact_at(pt: Vector3) -> bool:
	# 点在魔物身上只是走过去，开战只看身体是否贴上，不在这里提前触发。
	if Vector2(pt.x - _sign_pos.x, pt.z - _sign_pos.z).length() < 1.1:
		_interact_sign()
		return true
	if _chest_node != null and Vector2(pt.x - _chest_node.position.x, pt.z - _chest_node.position.z).length() < 1.1:
		_interact_chest()
		return true
	if Vector2(pt.x - _dock_tip.x, pt.z - _dock_tip.z).length() < 1.35:
		_interact_dock()
		return true
	if Vector2(pt.x - _save_pos.x, pt.z - _save_pos.z).length() < 1.25:
		_interact_save()
		return true
	return false


func _try_interact_nearest() -> void:
	var p := Vector2(_kaz.position.x, _kaz.position.z)
	if p.distance_to(Vector2(_sign_pos.x, _sign_pos.z)) < 2.0:
		_interact_sign()
	elif _chest_node != null and p.distance_to(Vector2(_chest_node.position.x, _chest_node.position.z)) < 2.0:
		_interact_chest()
	elif p.distance_to(Vector2(_dock_tip.x, _dock_tip.z)) < 2.4:
		_interact_dock()
	elif p.distance_to(Vector2(_save_pos.x, _save_pos.z)) < 1.8:
		_interact_save()
	elif p.distance_to(Vector2(_shrine_pos.x, _shrine_pos.z)) < 3.0:
		_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", "灰松林最老的枯神木……树根里的幽蓝菌菇一到傍晚就会发光。")


func _interact_sign() -> void:
	_say_3d(_sign_pos + Vector3(0, 2.15, 0), "林间旧路牌", "「北行：灰松古神木 ／ 南行：翡翠钓鱼潭 ／ 东崖石阶：魔物出没慎入」")


func _interact_chest() -> void:
	if _chest_opened:
		_say_3d(_chest_node.position + Vector3(0, 1.0, 0), "卡兹", "箱子已经空了，里面原本藏着两瓶应急止血草药。")
		return
	_chest_opened = true
	var tw := create_tween()
	tw.tween_property(_chest_node, "scale", Vector3(1.14, 0.86, 1.14), 0.08)
	tw.tween_property(_chest_node, "scale", Vector3.ONE, 0.14)
	_say_3d(_chest_node.position + Vector3(0, 1.05, 0), "卡兹", "意外收获！在旧补给箱里找到了【灰松止血草 ×2】与 35 枚银币。")


func _interact_save() -> void:
	PartyData.set_checkpoint("res://scenes/forest.tscn", Vector2(_save_pos.x, _save_pos.z))
	_say_3d(_save_pos + Vector3(0, 1.7, 0), "存档石碑", "位置记下了。战败会回到这块碑前。回血要去火盆。")


func _interact_dock() -> void:
	_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", "潭水清得能看见卵石底……等解决完魔物，顺手钓两条河鱼带回家给艾莉娜炖汤吧。")


func _say_3d(world_head: Vector3, who: String, text: String, then := Callable()) -> void:
	var screen := _camera.unproject_position(world_head)
	_talk_next = then
	_talk_bubble.show_line(who, text, screen)
	_talk_open = true


func _advance_talk() -> void:
	if not _talk_open:
		return
	_talk_open = false
	_talk_bubble.hide_bubble()
	var n := _talk_next
	_talk_next = Callable()
	if n.is_valid():
		n.call()


func _process(delta: float) -> void:
	_elapsed += delta
	if _coord != null and _camera != null:
		var mp := get_viewport().get_mouse_position()
		var from := _camera.project_ray_origin(mp)
		var dir := _camera.project_ray_normal(mp)
		if absf(dir.y) > 0.001:
			var t := -from.y / dir.y
			if t > 0.0:
				var hit := from + dir * t
				_coord.text = "%d , %d" % [roundi(hit.x), roundi(hit.z)]
	# 1. 灯火、营火摇曳
	for l in _lights:
		var amp := float(l["amp"])
		if amp > 0.001:
			var node := l["node"] as OmniLight3D
			var tag := str(l["tag"])
			var mult := 1.42 if (_twilight_mode and (tag == "fire" or tag == "lantern")) else (2.35 if (_twilight_mode and tag == "shroom") else 0.90)
			node.light_energy = float(l["base"]) * mult + sin(_elapsed * 5.6 + float(l["phase"])) * amp + cos(_elapsed * 10.7 + float(l["phase"])) * amp * 0.35

	# 2. 松林微风轻摆（极轻量 Z 轴微倾）
	for tr in _sway_trees:
		var spr := tr["node"] as Sprite3D
		spr.rotation_degrees.z = sin(_elapsed * 1.45 + float(tr["phase"])) * float(tr["amp"])

	# 3. 战斗或切图期间保持背景灯光与微风摇曳，但定格镜头、玩家与魔物巡逻
	if _in_battle or _leaving_map:
		return
	if _battle_cooldown > 0.0:
		_battle_cooldown = maxf(0.0, _battle_cooldown - delta)

	# 4. 地狱犬巡逻移动（脚本演出期间冻结巡逻）
	if not _in_battle:
		_tick_leader_roar(delta)
		_tick_leader_qi()
	if not _scripted:
		_update_hounds(delta)

	if _shot:
		if Engine.get_process_frames() >= 36:
			var suffix := "sun"
			if _twilight_mode:
				suffix = "twilight"
			if _cam_mode == 2:
				suffix += "_overview"
			elif _cam_mode == 1:
				suffix += "_highcam"
			if _shot_spot != "":
				suffix += "_" + _shot_spot
			var out_p := ProjectSettings.globalize_path("res://hd2d_forest_v2_%s.png" % suffix)
			get_viewport().get_texture().get_image().save_png(out_p)
			get_tree().quit()
		return

	if not _talk_open:
		_update_kaz_move(delta)
		if _exit_backing:
			_watch_exit_back()
		elif _entering:
			_watch_entrance()
		else:
			_check_encounter_and_exit()

	_apply_camera_pose(1.0)
	_update_tree_occlusion(delta)


func _watch_entrance() -> void:
	_enter_age += 1
	if _enter_age > 3 and not _kaz_has_target:
		_entering = false
		_set_kaz_idle()
		_show_emote_3d(_kaz, "sweat", 1.2)
		_nod_3d(_kaz)
		_say_3d(_kaz.position + Vector3(0, 1.85, 0), "卡兹", ENTRANCE_LINE, _finish_entrance)


func _check_encounter_and_exit() -> void:
	if _in_battle or _leaving_map or _talk_open or _scripted or _kaz == null:
		return
	var kp := Vector2(_kaz.position.x, _kaz.position.z)
	# 1. 头目遇敌演出 & 普通巡逻怪碰撞触发战斗
	if _battle_cooldown <= 0.0:
		for h in _hounds:
			var node := h["node"] as Node3D
			if not is_instance_valid(node):
				continue
			var dist := kp.distance_to(Vector2(node.position.x, node.position.z))
			if bool(h.get("leader", false)):
				if dist < LEADER_ROAR_DIST and not _leader_roar_played:
					_leader_roar_played = true
					_begin_leader_roar(h)
				elif dist > LEADER_ROAR_RESET:
					_leader_roar_played = false
				if _leader_hold:
					if dist > LEADER_RELEASE_DIST:
						_leader_hold = false
				elif dist < LEADER_TRIGGER_DIST:
					_begin_leader(h)
					return
			elif dist < ENCOUNTER_DIST:
				_enter_battle(h)
				return
	# 2. 西口出口检查：讨伐满 3 只返回大地图；未满则倒退三步并说出拦截对白
	var at_exit := _kaz.position.x <= WEST_EXIT_X
	if not at_exit:
		_exit_armed = true
		_exit_said = false
		return
	if _kills >= 3:
		if _exit_armed:
			_exit_armed = false
			_go_world()
		return
	if _exit_said:
		return
	_exit_said = true
	_begin_exit_block()


func _update_tree_occlusion(delta: float) -> void:
	# 2.5D 智能遮挡淡隐：当树处在相机与卡兹视线走廊之间时自动半透明，绝不挡视野
	if _camera == null or _kaz == null or _occluder_trees.is_empty():
		return
	var kaz_local := _camera.to_local(_kaz.position + Vector3(0.0, 0.85, 0.0))
	var step := minf(delta * 9.0, 1.0)
	for entry in _occluder_trees:
		var spr := entry["node"] as Sprite3D
		if spr == null:
			continue
		var target_a := 1.0
		if _cam_mode != 2:
			var tr_local := _camera.to_local(spr.position + Vector3(0.0, 1.45, 0.0))
			# 相机局部坐标系中 -Z 是前向：树比卡兹更靠近相机（z 更大）且在屏幕横向/纵向投影附近
			if tr_local.z > kaz_local.z + 0.35 and tr_local.z < -1.2:
				var dx := absf(tr_local.x - kaz_local.x)
				var dy := tr_local.y - kaz_local.y
				if dx < 2.25 and dy > -1.35 and dy < 2.65:
					target_a = 0.28
		var cur_a := lerpf(float(entry["alpha"]), target_a, step)
		entry["alpha"] = cur_a
		var base_c := entry["base_color"] as Color
		if cur_a < 0.96:
			if spr.alpha_cut != SpriteBase3D.ALPHA_CUT_DISABLED:
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
			spr.modulate = Color(base_c.r, base_c.g, base_c.b, cur_a)
		else:
			if spr.alpha_cut != SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS:
				spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
			spr.modulate = Color(base_c.r, base_c.g, base_c.b, 1.0)


func _apply_camera_pose(t: float) -> void:
	if _camera == null or _kaz == null:
		return
	if _cam_mode == 2:
		# 林谷全景沙盘视角：完整呈现南北双环泥土路、神木圣地、翡翠水潭与东北双层高崖
		var goal := Vector3(-1.4, 15.8 * _cam_zoom, 19.6 * _cam_zoom)
		_camera.position = _camera.position.lerp(goal, t)
		_camera.rotation_degrees = _camera.rotation_degrees.lerp(Vector3(-38.5, 0.0, 0.0), t)
		return

	var focus := Vector3(
		clampf(_kaz.position.x * 0.88 + 0.35, -13.0, 4.8),
		_kaz.position.y + 0.55,
		clampf(_kaz.position.z, -6.0, 9.2)
	)
	var dist_h: float
	var height_y: float
	if _cam_mode == 1:
		# 高俯视宽视野跟随视角（-48°）：极大幅度减少一切纵向遮挡，森林通道一览无余
		dist_h = 10.2 * _cam_zoom
		height_y = 11.4 * _cam_zoom
	else:
		# 默认游玩近景：较旧版略抬高视角（-35°），通透又保留 HD-2D 电影纵深
		dist_h = 10.4 * _cam_zoom
		height_y = 7.8 * _cam_zoom
	var yaw_rad := deg_to_rad(_cam_yaw_deg)
	var offset := Vector3(sin(yaw_rad) * dist_h, height_y, cos(yaw_rad) * dist_h)
	var goal_pos := focus + offset + _cam_shake_offset
	_camera.position = _camera.position.lerp(goal_pos, t)
	_camera.look_at(focus + _cam_shake_offset * 0.4, Vector3.UP)
	# 旋转视角时让角色像素纸片朝向相机水平偏航，保证永远饱满清晰不压扁
	if _kaz_spr != null:
		_kaz_spr.rotation_degrees.y = _cam_yaw_deg
	for h in _hounds:
		var hspr := h["spr"] as AnimatedSprite3D
		if hspr != null:
			hspr.rotation_degrees.y = _cam_yaw_deg


func _update_kaz_move(delta: float) -> void:
	var dir := Vector2.ZERO
	if not _scripted:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
			dir.x += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
			dir.y -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
			dir.y += 1.0

	if dir.length_squared() > 0.01:
		_kaz_has_target = false
		# 键盘移动方向跟随当前镜头偏航角对齐，旋转视角后手感依然丝滑自然
		dir = dir.normalized().rotated(-deg_to_rad(_cam_yaw_deg))
	elif _kaz_has_target:
		var diff := Vector2(_kaz_target.x - _kaz.position.x, _kaz_target.z - _kaz.position.z)
		if diff.length() < 0.16:
			_kaz_has_target = false
		else:
			dir = diff.normalized()

	if dir.length_squared() > 0.01:
		if not _exit_hold_facing:
			_kaz_facing = _vec_to_dir(dir)
		var step := dir * PLAYER_SPEED * delta
		var nx := clampf(_kaz.position.x + step.x, -18.5, 8.6)
		var nz := clampf(_kaz.position.z + step.y, -6.5, 10.6)
		if _can_walk_to(nx, _kaz.position.z):
			_kaz.position.x = nx
		if _can_walk_to(_kaz.position.x, nz):
			_kaz.position.z = nz
		_kaz.position.y = _foot_y(_kaz.position.x, _kaz.position.z)
		if _kaz_spr.animation != _kaz_facing or not _kaz_spr.is_playing():
			_kaz_spr.play(_kaz_facing)
	else:
		_set_kaz_idle()


func _on_planks(x: float, z: float) -> bool:
	return x >= DOCK_PLANK_X0 and x <= DOCK_X1 and absf(z - DOCK_Z) <= DOCK_HALF_Z


func _on_dock(x: float, z: float) -> bool:
	if _on_planks(x, z):
		return true
	# 岸边引道：接到南环小路，人才能走上第一块木板。
	return x >= DOCK_X0 and x < DOCK_PLANK_X0 and absf(z - DOCK_Z) <= DOCK_APPROACH_HALF_Z


func _foot_y(x: float, z: float) -> float:
	if _on_planks(x, z):
		return DOCK_TOP_Y
	return _height_at(x, z)


func _can_walk_to(x: float, z: float) -> bool:
	# 木板可以走；看得见的水面（着色器约在 1.02 处淡出）不能走。
	if _on_dock(x, z):
		return true
	if _pond_norm_dist(x, z) < 1.02:
		return false
	if z < _north_cliff_z(x) + 0.45 or x > _east_cliff_x(z) - 0.45:
		return false
	if x > 6.9 and x < 8.3 and z < -0.15 and z > -4.0:
		return false
	var p := Vector2(x, z)
	for b in _blocks:
		if p.distance_to(Vector2(b.x, b.y)) < b.z + 0.25:
			return false
	return true


func _update_hounds(delta: float) -> void:
	for h in _hounds:
		var node := h["node"] as Node3D
		var spr := h["spr"] as AnimatedSprite3D
		if bool(h.get("leader", false)):
			# 吼姿演出期间由 _tick_leader_roar 接管缩放，这里只留待机呼吸
			if _leader_roar_t < 0.0:
				spr.scale = Vector3(1.0, 1.0 + sin(_elapsed * 2.2) * 0.015, 1.0)
			continue
		var pts := h["pts"] as Array
		if pts.size() <= 1:
			continue
		var idx := int(h["idx"])
		var target := pts[idx] as Vector2
		var cur := Vector2(node.position.x, node.position.z)
		var diff := target - cur
		if diff.length() < 0.16:
			h["idx"] = (idx + 1) % pts.size()
			continue
		var d := diff.normalized()
		var step := d * float(h["speed"]) * delta
		var np := cur + step
		node.position = _snap_ground(np.x, np.y)
		# 通用暗影明雷为 4 向动画
		var anim := ("east" if d.x > 0.0 else "west") if absf(d.x) > absf(d.y) else ("south" if d.y > 0.0 else "north")
		if spr.animation != anim:
			spr.play(anim)


func _vec_to_dir(v: Vector2) -> String:
	var a := atan2(v.y, v.x)
	var idx := int(round(a / (TAU / 8.0))) % 8
	if idx < 0:
		idx += 8
	return PLAYER_DIRS[idx]
