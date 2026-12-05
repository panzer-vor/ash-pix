extends Node3D

## 2.5D HD-2D「卡兹的家」室内样板间（Node3D 立体空间 + 像素 Sprite3D/AnimatedSprite3D + 真光影/体积光/移轴景深）
## 目的：验证长线 HD-2D 管线视觉标准（1 米 = 48 像素，pixel_size 严格统一；同时兼容 gl_compatibility 与 Forward+）。
## 操作：WASD / 方向键 / 鼠标左键点地面移动，点击或靠近角色/道具按 E 交互；1=后期开关，2=窗光束开关，3=黄昏/暖夜切换。

const PPU := 48.0
const PIXEL_SIZE := 1.0 / PPU
const ROOM_W := 14.4
const ROOM_D := 9.6
const WALL_H := 3.0
const BED_Z := -1.25
const PLAYER_SPEED := 3.65
const HOME_DIR := "res://assets/hd2d_home/"
const POST_SHADER := preload("res://shaders/hd2d_post.gdshader")
const GODRAY_SHADER := preload("res://shaders/hd2d_godray.gdshader")
const PLAYER_DIRS := ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]

var _camera: Camera3D
var _env: WorldEnvironment
var _sun: DirectionalLight3D
var _lights: Array[Dictionary] = []
var _godrays: Array[Node3D] = []
var _window_sprs: Array[Sprite3D] = []
var _post_rect: ColorRect
var _post_on := true
var _rays_on := true
var _night_mode := false
var _closeup_cam := false

var _kaz: Node3D
var _kaz_spr: AnimatedSprite3D
var _kaz_facing := "south"
var _kaz_target := Vector3.ZERO
var _kaz_has_target := false
var _kaz_walk_t := 0.0

var _alina: Node3D
var _elan: Node3D
var _teddy: Sprite3D
var _stove_spr: AnimatedSprite3D
var _lantern_sprs: Array[AnimatedSprite3D] = []

var _blocks: Array[Rect2] = []
var _talk_bubble: UiFeedback.TalkBubble
var _talk_open := false
var _talk_next: Callable = Callable()
var _hud_label: Label
var _hint_label: Label
var _font: Font
## 调试：左上角实时显示鼠标世界坐标
var _coord: Label
var _shot := false
var _elapsed := 0.0


func _ready() -> void:
	_shot = OS.get_cmdline_user_args().has("--screenshot")
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Microsoft YaHei", "SimHei", "SimSun"])
	_build_environment()
	_build_room_shell()
	_build_windows_and_rays()
	_build_furniture()
	_build_actors()
	_build_dust_particles()
	_build_camera()
	_build_post_fx()
	_build_hud()
	if not _shot:
		var menu := preload("res://scripts/game_menu.gd").new() as CanvasLayer
		add_child(menu)
	_talk_bubble = UiFeedback.create_talk_bubble(self, 30, _advance_talk, _font)
	_apply_lighting_preset()
	if _shot and OS.get_cmdline_user_args().has("--night"):
		_night_mode = true
		_apply_lighting_preset()
	if _shot and OS.get_cmdline_user_args().has("--closeup"):
		_closeup_cam = true
		_apply_camera_pose(1.0)
		_refresh_hud()


# ==============================================================================
# 1. 环境、光照与 3D 娃娃屋建筑壳
# ==============================================================================

func _build_environment() -> void:
	_env = WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.04, 0.06)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.24, 0.26, 0.36)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.fog_enabled = true
	e.fog_light_color = Color(0.16, 0.14, 0.18)
	e.fog_density = 0.012
	_env.environment = e
	add_child(_env)

	# 夕阳斜射主光：全房间 + 角色 + 家具统一方向真实投射阴影
	_sun = DirectionalLight3D.new()
	_sun.light_color = Color(1.0, 0.84, 0.62)
	_sun.light_energy = 1.15
	_sun.shadow_enabled = true
	_sun.shadow_bias = 0.03
	_sun.shadow_normal_bias = 0.6
	_sun.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
	add_child(_sun)


func _make_pixel_mat(tex_path: String, uv_scale := Vector3.ONE, double_sided := false, rough := 0.90) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.uv1_scale = uv_scale
	mat.roughness = rough
	mat.metallic = 0.0
	if double_sided:
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _build_room_shell() -> void:
	var half_w := ROOM_W * 0.5
	var half_d := ROOM_D * 0.5

	# 木地板（真实 3D 平面，按 1m=48px 严格等比平铺）
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(ROOM_W, ROOM_D)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = floor_mesh
	floor_mi.material_override = _make_pixel_mat(HOME_DIR + "floor_wood.png", Vector3(ROOM_W, ROOM_D, 1.0), false, 0.88)
	add_child(floor_mi)

	# 地板底层木座（增加娃娃屋微缩模型厚度）
	var base_box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ROOM_W + 0.55, 0.45, ROOM_D + 0.55)
	base_box.mesh = bm
	var dark_wood := StandardMaterial3D.new()
	dark_wood.albedo_color = Color(0.11, 0.08, 0.06)
	dark_wood.roughness = 0.95
	base_box.material_override = dark_wood
	base_box.position = Vector3(0.0, -0.23, 0.0)
	add_child(base_box)

	var walnut_mat := StandardMaterial3D.new()
	walnut_mat.albedo_color = Color(0.24, 0.15, 0.09)
	walnut_mat.roughness = 0.92
	walnut_mat.metallic_specular = 0.14

	# 北墙（全宽木屋背墙）
	var north_mesh := BoxMesh.new()
	north_mesh.size = Vector3(ROOM_W + 0.44, WALL_H, 0.28)
	var north := MeshInstance3D.new()
	north.mesh = north_mesh
	north.material_override = _make_pixel_mat(HOME_DIR + "wall_wood.png", Vector3(ROOM_W, 1.0, 1.0))
	north.position = Vector3(0.0, WALL_H * 0.5, -half_d - 0.14)
	add_child(north)

	# 西侧与东侧立体围墙（略做娃娃屋剖面高度，既围合又不遮挡房间角落）
	var side_h := 2.35
	var side_mesh := BoxMesh.new()
	side_mesh.size = Vector3(0.28, side_h, ROOM_D + 0.28)
	var side_mat := _make_pixel_mat(HOME_DIR + "wall_wood.png", Vector3(ROOM_D, 0.78, 1.0))
	for sx in [-half_w - 0.14, half_w + 0.14]:
		var wall := MeshInstance3D.new()
		wall.mesh = side_mesh
		wall.material_override = side_mat
		wall.position = Vector3(sx, side_h * 0.5, 0.0)
		add_child(wall)
		# 侧墙顶部胡桃木压条
		var cap := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.32, 0.10, ROOM_D + 0.34)
		cap.mesh = cm
		cap.material_override = walnut_mat
		cap.position = Vector3(sx, side_h + 0.04, 0.0)
		add_child(cap)

	# 北墙顶部木横梁 + 4 根立柱（清晰分割三间卧室背墙）
	var top_beam := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(ROOM_W + 0.6, 0.20, 0.34)
	top_beam.mesh = tbm
	top_beam.material_override = walnut_mat
	top_beam.position = Vector3(0.0, WALL_H + 0.06, -half_d - 0.08)
	add_child(top_beam)

	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.22, WALL_H, 0.22)
	for px in [-half_w + 0.06, -2.4, 2.4, half_w - 0.06]:
		var p := MeshInstance3D.new()
		p.mesh = pillar_mesh
		p.material_override = walnut_mat
		p.position = Vector3(px, WALL_H * 0.5, -half_d + 0.04)
		add_child(p)

	# ---- 三间卧室内部矮剖面木隔墙（x = -2.4 与 x = +2.4，z ∈ [-4.8, BED_Z]）----
	var div_d := BED_Z - (-half_d)
	var div_z := (-half_d + BED_Z) * 0.5
	var div_h := 1.18
	for dx in [-2.4, 2.4]:
		_add_partition_wall(Vector3(dx, 0.0, div_z), Vector3(0.18, div_h, div_d), walnut_mat, true)

	# ---- 卧室区与大客厅之间的横向矮剖面隔墙（z = BED_Z），门框回归 1.88m 真实尺度（纤细门楣不挡视线）----
	var hwall_h := 0.96
	var door_w := 1.40
	var segments := [
		[-half_w, -4.8 - door_w * 0.5],
		[-4.8 + door_w * 0.5, -door_w * 0.5],
		[door_w * 0.5, 4.55 - door_w * 0.5],
		[4.55 + door_w * 0.5, half_w],
	]
	for seg in segments:
		var x0 := float(seg[0])
		var x1 := float(seg[1])
		var w := x1 - x0
		_add_partition_wall(Vector3((x0 + x1) * 0.5, 0.0, BED_Z), Vector3(w, hwall_h, 0.20), walnut_mat, true)

	# 三扇卧室真实比例纤细木门框（2.12m 标准门高，1.72m 卡兹稳稳低于门楣 40cm！）
	for door_x in [-4.8, 0.0, 4.55]:
		_add_door_frame(Vector3(door_x, 0.0, BED_Z), door_w, 2.12, walnut_mat)

	# ---- 前景南侧极矮剖面围边 + 正中进出大门框（宽敞真实动线，不压画面）----
	var south_door_x := 0.55
	var south_door_w := 1.52
	for sseg in [[-half_w - 0.14, south_door_x - south_door_w * 0.5], [south_door_x + south_door_w * 0.5, half_w + 0.14]]:
		var sx0 := float(sseg[0])
		var sx1 := float(sseg[1])
		var sw := sx1 - sx0
		var fg := MeshInstance3D.new()
		var fgm := BoxMesh.new()
		fgm.size = Vector3(sw, 0.24, 0.22)
		fg.mesh = fgm
		fg.material_override = dark_wood
		fg.position = Vector3((sx0 + sx1) * 0.5, 0.12, half_d + 0.14)
		add_child(fg)
	_add_door_frame(Vector3(south_door_x, 0.0, half_d + 0.14), south_door_w, 1.32, walnut_mat)

	# 屋顶遮光顶板（阻止顶部强漏光）
	var roof_strip := MeshInstance3D.new()
	var rsm := BoxMesh.new()
	rsm.size = Vector3(ROOM_W + 0.6, 0.12, 1.2)
	roof_strip.mesh = rsm
	roof_strip.material_override = dark_wood
	roof_strip.position = Vector3(0.0, WALL_H + 0.18, -half_d + 0.45)
	roof_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(roof_strip)

	# ---- 地毯区：客厅餐桌古典红圆毯 + 妹妹少女房温柔粉花边椭圆地毯 ----
	var rug_living := _make_floor_decal(HOME_DIR + "rug_round.png", Vector3(-2.75, 0.012, 2.05), 3.15)
	add_child(rug_living)
	var rug_pink := _make_pink_oval_rug(Vector3(0.0, 0.014, -2.25), Vector2(1.75, 1.18))
	add_child(rug_pink)


func _add_partition_wall(pos: Vector3, size: Vector3, cap_mat: StandardMaterial3D, add_block := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var rep_u := maxf(size.x, size.z)
	mi.material_override = _make_pixel_mat(HOME_DIR + "wall_wood.png", Vector3(rep_u * 0.9, size.y / WALL_H, 1.0))
	mi.position = Vector3(pos.x, size.y * 0.5, pos.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

	# 隔墙顶面胡桃木收边条（清晰勾勒娃娃屋户型平面线条）
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(size.x + 0.04, 0.09, size.z + 0.04)
	cap.mesh = cm
	cap.material_override = cap_mat
	cap.position = Vector3(pos.x, size.y + 0.04, pos.z)
	add_child(cap)

	if add_block:
		_blocks.append(Rect2(Vector2(pos.x - size.x * 0.5 - 0.08, pos.z - size.z * 0.5 - 0.08), Vector2(size.x + 0.16, size.z + 0.16)))


func _add_door_frame(pos: Vector3, width: float, height: float, wood_mat: StandardMaterial3D) -> void:
	# 纤细精致的实木门框（0.11m 门柱 + 0.11m 门楣，既保持真实门高又不显得笨重挡床）
	var post_m := BoxMesh.new()
	post_m.size = Vector3(0.11, height, 0.24)
	for sx in [-width * 0.5 - 0.04, width * 0.5 + 0.04]:
		var p := MeshInstance3D.new()
		p.mesh = post_m
		p.material_override = wood_mat
		p.position = Vector3(pos.x + sx, height * 0.5, pos.z)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(p)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(width + 0.24, 0.11, 0.26)
	lintel.mesh = lm
	lintel.material_override = wood_mat
	lintel.position = Vector3(pos.x, height + 0.02, pos.z)
	lintel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(lintel)


func _make_pink_oval_rug(pos: Vector3, size_xz: Vector2) -> MeshInstance3D:
	# 为艾莉娜小女生房间程序生成细腻像素粉白花边椭圆地毯
	var img := Image.create(64, 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 48:
		for x in 64:
			var nx := (float(x) - 31.5) / 29.0
			var ny := (float(y) - 23.5) / 21.0
			var d := sqrt(nx * nx + ny * ny)
			if d <= 1.0:
				if d > 0.88:
					# 浅奶油白蕾丝花边
					var lace := ((x + y) % 2 == 0)
					img.set_pixel(x, y, Color(0.97, 0.90, 0.92, 0.96) if lace else Color(0.90, 0.72, 0.78, 0.95))
				elif d > 0.76:
					img.set_pixel(x, y, Color(0.84, 0.52, 0.62, 0.98))
				else:
					var grain := 0.03 if ((x * 3 + y * 5) % 4 == 0) else 0.0
					img.set_pixel(x, y, Color(0.92 - grain, 0.68 - grain, 0.75 - grain, 0.98))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.95
	mat.metallic_specular = 0.08
	mi.material_override = mat
	mi.position = pos
	return mi


func _make_floor_decal(path: String, pos: Vector3, scale_m: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(scale_m, scale_m)
	mi.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = load(path) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness = 0.94
	mi.material_override = mat
	mi.position = pos
	return mi


# ==============================================================================
# 2. 北墙发光木窗 + 斜射体积光束 + 暖色点光源池
# ==============================================================================

func _build_windows_and_rays() -> void:
	var half_d := ROOM_D * 0.5
	# 三间独立卧室各一扇北墙发光拱形窗（左：仓库房，中：妹妹房，右：卡兹房）
	var win_specs := [
		{"pos": Vector3(-4.8, 1.62, -half_d + 0.03), "curtains": false},
		{"pos": Vector3(0.0, 1.62, -half_d + 0.03), "curtains": true},
		{"pos": Vector3(4.8, 1.62, -half_d + 0.03), "curtains": false},
	]
	var win_tex := load(HOME_DIR + "window_arch.png") as Texture2D

	for spec in win_specs:
		var pos := spec["pos"] as Vector3
		var spr := Sprite3D.new()
		spr.texture = win_tex
		spr.pixel_size = PIXEL_SIZE * 1.05
		spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		spr.shaded = false
		spr.modulate = Color(1.22, 1.08, 0.86)
		spr.position = pos
		add_child(spr)
		_window_sprs.append(spr)

		if bool(spec["curtains"]):
			# 妹妹的小女生房间窗户拉上柔美酒红/玫瑰粉束带窗帘
			var cl := _add_prop("curtain_red_l", Vector3(pos.x - 0.60, 0.0, pos.z + 0.03), 0.70, Vector2.ZERO, 0.94, false, true)
			var cr := _add_prop("curtain_red_r", Vector3(pos.x + 0.60, 0.0, pos.z + 0.03), 0.70, Vector2.ZERO, 0.94, false, true)
			if cl != null:
				cl.modulate = Color(1.0, 0.84, 0.88)
			if cr != null:
				cr.modulate = Color(1.0, 0.84, 0.88)

		# 窗口补光
		_add_point_light(pos + Vector3(0.10, -0.30, 1.15), Color(1.0, 0.84, 0.54), 0.88, 4.8, 0.0, "window")

		# 窗户斜射入室内的丁达尔体积光束
		var ray_root := Node3D.new()
		ray_root.position = pos + Vector3(0.45, -0.78, 1.45)
		ray_root.rotation_degrees = Vector3(-36.0, 14.0, -16.0)
		for rot_y in [0.0, 26.0]:
			var quad := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(1.48, 3.65)
			quad.mesh = qm
			var sm := ShaderMaterial.new()
			sm.shader = GODRAY_SHADER
			sm.set_shader_parameter("ray_color", Color(1.0, 0.86, 0.54, 0.28 if rot_y == 0.0 else 0.16))
			quad.material_override = sm
			quad.rotation_degrees.y = rot_y
			ray_root.add_child(quad)
		add_child(ray_root)
		_godrays.append(ray_root)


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


# ==============================================================================
# 3. 房间家具（HD-2D 三分法：带顶面的体块用真 3D 盒子分面贴图，竖立细件用 Sprite3D）
# ==============================================================================

func _make_face_mat(tex_path: String, rough := 0.90, uv_scale := Vector3.ONE) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	if tex_path != "" and ResourceLoader.exists(tex_path):
		mat.albedo_texture = load(tex_path) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = rough
	mat.metallic = 0.0
	mat.metallic_specular = 0.12
	mat.uv1_scale = uv_scale
	return mat


## 真 3D 立体分面像素家具工厂：
## 解决 2D 俯视家具竖成 Sprite3D 纸片变形的问题，让顶面/正面/侧面拥有真实 3D 透视与阴影。
func _build_3d_box_furniture(
	pos: Vector3,
	size: Vector3,
	top_tex: String,
	front_tex: String,
	side_tex := "",
	block_pad := 0.05
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	# 主体盒（负责投射完整立体阴影 + 两侧与背面木纹）
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	body.mesh = bm
	var s_tex := side_tex if side_tex != "" else (HOME_DIR + "wood_plank.png")
	var side_mat := _make_face_mat(s_tex, 0.92)
	side_mat.albedo_color = Color(0.82, 0.78, 0.75)
	body.material_override = side_mat
	body.position = Vector3(0.0, size.y * 0.5, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	# 顶面独立像素贴片（微抬 0.004m 防 Z-fighting，水平承接 3D 光照与阴影）
	if top_tex != "":
		var top_mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(size.x, size.z)
		top_mi.mesh = pm
		top_mi.material_override = _make_face_mat(top_tex, 0.88)
		top_mi.position = Vector3(0.0, size.y + 0.004, 0.0)
		top_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(top_mi)

	# 前立面独立像素贴片（朝 +Z 面对相机）
	if front_tex != "":
		var front_mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(size.x, size.y)
		front_mi.mesh = qm
		front_mi.material_override = _make_face_mat(front_tex, 0.90)
		front_mi.position = Vector3(0.0, size.y * 0.5, size.z * 0.5 + 0.004)
		front_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(front_mi)

	if block_pad >= 0.0:
		_blocks.append(Rect2(
			Vector2(pos.x - size.x * 0.5 - block_pad, pos.z - size.z * 0.5 - block_pad),
			Vector2(size.x + block_pad * 2.0, size.z + block_pad * 2.0)
		))
	return root


func _build_3d_table(pos: Vector3) -> void:
	# 真 3D 大木桌：水平厚木桌面 + 4 根立体木桌腿 + 下横梁（完全不变形，桌面可真实摆放道具！）
	var tw := 2.48
	var td := 1.08
	var th := 0.72
	var slab_h := 0.14
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	# 桌面厚木板
	var slab := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(tw, slab_h, td)
	slab.mesh = sm
	var edge_mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.90)
	edge_mat.albedo_color = Color(0.75, 0.68, 0.64)
	slab.material_override = edge_mat
	slab.position = Vector3(0.0, th - slab_h * 0.5, 0.0)
	slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(slab)

	# 桌面像素木纹顶面
	var top_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(tw, td)
	top_mi.mesh = pm
	top_mi.material_override = _make_face_mat(HOME_DIR + "table_top.png", 0.86)
	top_mi.position = Vector3(0.0, th + 0.004, 0.0)
	root.add_child(top_mi)

	# 四根真 3D 立体桌腿 + 横档
	var leg_h := th - slab_h
	var leg_mat := StandardMaterial3D.new()
	leg_mat.albedo_color = Color(0.24, 0.17, 0.13)
	leg_mat.roughness = 0.94
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.14, leg_h, 0.14)
	for lx in [-tw * 0.5 + 0.22, tw * 0.5 - 0.22]:
		for lz in [-td * 0.5 + 0.16, td * 0.5 - 0.16]:
			var leg := MeshInstance3D.new()
			leg.mesh = leg_mesh
			leg.material_override = leg_mat
			leg.position = Vector3(lx, leg_h * 0.5, lz)
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(leg)
	var bar := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(tw - 0.44, 0.11, 0.09)
	bar.mesh = bmesh
	bar.material_override = leg_mat
	bar.position = Vector3(0.0, leg_h * 0.52, 0.0)
	root.add_child(bar)

	# 桌面上的真 3D 小木果碗（告别扁纸片果盘！）
	var bowl_root := Node3D.new()
	bowl_root.position = Vector3(-0.58, th, -0.05)
	root.add_child(bowl_root)
	var bowl := MeshInstance3D.new()
	var bow_m := CylinderMesh.new()
	bow_m.top_radius = 0.24
	bow_m.bottom_radius = 0.14
	bow_m.height = 0.12
	bow_m.radial_segments = 10
	bowl.mesh = bow_m
	var bowl_mat := StandardMaterial3D.new()
	bowl_mat.albedo_color = Color(0.42, 0.27, 0.17)
	bowl_mat.roughness = 0.88
	bowl.material_override = bowl_mat
	bowl.position = Vector3(0.0, 0.06, 0.0)
	bowl_root.add_child(bowl)
	for fspec in [
		[Vector3(-0.07, 0.12, 0.04), 0.072, Color(0.84, 0.22, 0.20)],
		[Vector3(0.07, 0.12, 0.02), 0.068, Color(0.54, 0.76, 0.26)],
		[Vector3(0.0, 0.14, -0.05), 0.070, Color(0.92, 0.66, 0.22)],
		[Vector3(-0.02, 0.16, 0.02), 0.058, Color(0.76, 0.18, 0.22)],
	]:
		var fr := MeshInstance3D.new()
		var sm_f := SphereMesh.new()
		sm_f.radius = float(fspec[1])
		sm_f.height = float(fspec[1]) * 1.85
		sm_f.radial_segments = 8
		sm_f.rings = 5
		fr.mesh = sm_f
		var fm := StandardMaterial3D.new()
		fm.albedo_color = fspec[2] as Color
		fm.roughness = 0.72
		fr.material_override = fm
		fr.position = fspec[0] as Vector3
		bowl_root.add_child(fr)

	# 桌面中央偏右真 3D 黄铜烛台（完整露在桌面上，温柔照亮围在桌旁的卡兹、伊兰、艾莉娜！）
	var candle_pos := Vector3(0.48, th, -0.04)
	var holder := MeshInstance3D.new()
	var hm_c := CylinderMesh.new()
	hm_c.top_radius = 0.06
	hm_c.bottom_radius = 0.11
	hm_c.height = 0.07
	hm_c.radial_segments = 8
	holder.mesh = hm_c
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.58, 0.28)
	brass_mat.roughness = 0.55
	holder.material_override = brass_mat
	holder.position = candle_pos + Vector3(0.0, 0.035, 0.0)
	root.add_child(holder)

	var wax := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 0.030
	wm.bottom_radius = 0.034
	wm.height = 0.14
	wm.radial_segments = 8
	wax.mesh = wm
	var wax_mat := StandardMaterial3D.new()
	wax_mat.albedo_color = Color(0.95, 0.89, 0.74)
	wax_mat.roughness = 0.88
	wax.material_override = wax_mat
	wax.position = candle_pos + Vector3(0.0, 0.13, 0.0)
	root.add_child(wax)

	var flame := MeshInstance3D.new()
	var flm := SphereMesh.new()
	flm.radius = 0.030
	flm.height = 0.095
	flm.radial_segments = 6
	flm.rings = 4
	flame.mesh = flm
	var fl_mat := StandardMaterial3D.new()
	fl_mat.albedo_color = Color(1.0, 0.86, 0.36)
	fl_mat.emission_enabled = true
	fl_mat.emission = Color(1.0, 0.68, 0.20)
	fl_mat.emission_energy_multiplier = 2.6
	fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame.material_override = fl_mat
	flame.position = candle_pos + Vector3(0.0, 0.245, 0.0)
	root.add_child(flame)

	# 桌面暖烛光 + 前侧柔和室光漫反射（位于角色 +Z 侧，让法线朝向镜头的 Sprite3D 正面柔和吃满暖色炉火与烛光）
	_add_point_light(pos + Vector3(0.35, th + 0.52, 0.25), Color(1.0, 0.76, 0.44), 1.35, 4.8, 0.10, "candle")
	_add_point_light(Vector3(0.85, 1.35, 2.85), Color(1.0, 0.78, 0.48), 0.72, 6.8, 0.0, "bounce")

	_blocks.append(Rect2(Vector2(pos.x - tw * 0.5 - 0.06, pos.z - td * 0.5 - 0.06), Vector2(tw + 0.12, td + 0.12)))


## 真 3D 像素木桶（12 边低模圆柱 + 像素木板铁箍贴图 + 顶盖圆盘，任意视角 100% 完整绝不缺块）
func _build_3d_barrel(pos: Vector3, radius := 0.36, height := 0.78) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.92
	cm.bottom_radius = radius * 0.90
	cm.height = height
	cm.radial_segments = 12
	cm.rings = 1
	body.mesh = cm
	body.material_override = _make_face_mat(HOME_DIR + "barrel_side_px.png", 0.90, Vector3(2.0, 1.0, 1.0))
	body.position = Vector3(0.0, height * 0.5, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	var lid := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = radius * 0.91
	lm.bottom_radius = radius * 0.91
	lm.height = 0.02
	lm.radial_segments = 12
	lid.mesh = lm
	lid.material_override = _make_face_mat(HOME_DIR + "barrel_top_px.png", 0.90)
	lid.position = Vector3(0.0, height + 0.005, 0.0)
	root.add_child(lid)

	_blocks.append(Rect2(Vector2(pos.x - radius - 0.05, pos.z - radius - 0.05), Vector2((radius + 0.05) * 2.0, (radius + 0.05) * 2.0)))


## 真 3D 红绒木椅（可自由旋转朝向，面向餐桌坐落）
func _build_3d_chair(pos: Vector3, yaw_deg := 0.0) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	add_child(root)

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.28, 0.19, 0.14)
	wood_mat.roughness = 0.92
	var seat_w := 0.52
	var seat_d := 0.48
	var seat_y := 0.42

	# 4 根木腿
	var leg_m := BoxMesh.new()
	leg_m.size = Vector3(0.075, seat_y, 0.075)
	for lx in [-seat_w * 0.5 + 0.05, seat_w * 0.5 - 0.05]:
		for lz in [-seat_d * 0.5 + 0.05, seat_d * 0.5 - 0.05]:
			var leg := MeshInstance3D.new()
			leg.mesh = leg_m
			leg.material_override = wood_mat
			leg.position = Vector3(lx, seat_y * 0.5, lz)
			leg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			root.add_child(leg)

	# 坐垫木座 + 像素红绒布面
	var seat := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(seat_w, 0.08, seat_d)
	seat.mesh = sm
	seat.material_override = wood_mat
	seat.position = Vector3(0.0, seat_y, 0.0)
	seat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(seat)

	var cush := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(seat_w - 0.08, seat_d - 0.08)
	cush.mesh = pm
	cush.material_override = _make_face_mat(HOME_DIR + "chair_cushion_px.png", 0.92)
	cush.position = Vector3(0.0, seat_y + 0.044, 0.0)
	root.add_child(cush)

	# 竖直靠背（位于 -Z 侧，即椅子正面向 +Z）
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(seat_w, 0.56, 0.075)
	back.mesh = bm
	back.material_override = wood_mat
	back.position = Vector3(0.0, seat_y + 0.30, -seat_d * 0.5 + 0.04)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(back)

	var back_cush := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(seat_w - 0.14, 0.36)
	back_cush.mesh = qm
	back_cush.material_override = _make_face_mat(HOME_DIR + "chair_cushion_px.png", 0.92)
	back_cush.position = Vector3(0.0, seat_y + 0.31, -seat_d * 0.5 + 0.082)
	root.add_child(back_cush)

	_blocks.append(Rect2(Vector2(pos.x - 0.30, pos.z - 0.30), Vector2(0.60, 0.60)))


## 真 3D 石砌炖菜炉灶：标准家用尺度（台面 0.58m，站在旁边刚好齐人腰腹）
func _build_3d_stove(pos: Vector3) -> void:
	var sw := 0.96
	var sh := 0.56
	var sd := 0.78
	_build_3d_box_furniture(
		pos, Vector3(sw, sh, sd),
		HOME_DIR + "hearth_top_px.png",
		HOME_DIR + "stove_front.png",
		HOME_DIR + "stove_front.png",
		0.06
	)
	var root := Node3D.new()
	root.position = pos + Vector3(0.0, sh, 0.0)
	add_child(root)

	# 炉台正面添柴火膛口（深灰石框 + 内嵌暖橙炽热炭火，暖夜下炉火氛围一目了然）
	var f_frame := MeshInstance3D.new()
	var ffm := BoxMesh.new()
	ffm.size = Vector3(0.46, 0.30, 0.04)
	f_frame.mesh = ffm
	var stone_dark := StandardMaterial3D.new()
	stone_dark.albedo_color = Color(0.14, 0.13, 0.15)
	stone_dark.roughness = 0.96
	f_frame.material_override = stone_dark
	f_frame.position = Vector3(0.0, -sh + 0.17, sd * 0.5 + 0.012)
	root.add_child(f_frame)

	var f_glow := MeshInstance3D.new()
	var fgm := BoxMesh.new()
	fgm.size = Vector3(0.34, 0.21, 0.03)
	f_glow.mesh = fgm
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.55, 0.16)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.44, 0.10)
	glow_mat.emission_energy_multiplier = 2.4
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	f_glow.material_override = glow_mat
	f_glow.position = Vector3(0.0, -sh + 0.16, sd * 0.5 + 0.022)
	root.add_child(f_glow)

	# 铸铁炖菜锅本体（真 3D 圆柱，彻底告别旧版竖立灰白纸板！）
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.20, 0.21, 0.23)
	iron_mat.roughness = 0.72
	iron_mat.metallic = 0.35

	var pot := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.28
	pm.bottom_radius = 0.24
	pm.height = 0.34
	pm.radial_segments = 12
	pot.mesh = pm
	pot.material_override = iron_mat
	pot.position = Vector3(0.0, 0.22, 0.0)
	pot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(pot)

	# 锅沿环
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.30
	rm.bottom_radius = 0.29
	rm.height = 0.04
	rm.radial_segments = 12
	rim.mesh = rm
	rim.material_override = iron_mat
	rim.position = Vector3(0.0, 0.38, 0.0)
	root.add_child(rim)

	# 锅里热腾腾金黄炖菜汤面
	var soup := MeshInstance3D.new()
	var sm_s := CylinderMesh.new()
	sm_s.top_radius = 0.255
	sm_s.bottom_radius = 0.255
	sm_s.height = 0.02
	sm_s.radial_segments = 12
	soup.mesh = sm_s
	var soup_mat := StandardMaterial3D.new()
	soup_mat.albedo_color = Color(0.86, 0.56, 0.20)
	soup_mat.emission_enabled = true
	soup_mat.emission = Color(0.65, 0.34, 0.08)
	soup_mat.emission_energy_multiplier = 0.45
	soup.material_override = soup_mat
	soup.position = Vector3(0.0, 0.365, 0.0)
	root.add_child(soup)

	# 斜插在锅里的木勺
	var ladle := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.045, 0.36, 0.025)
	ladle.mesh = lm
	var wood_m := StandardMaterial3D.new()
	wood_m.albedo_color = Color(0.62, 0.44, 0.26)
	ladle.material_override = wood_m
	ladle.position = Vector3(-0.10, 0.46, -0.02)
	ladle.rotation_degrees = Vector3(0.0, 0.0, 26.0)
	root.add_child(ladle)

	# 锅底跃动橙红火焰粒子
	var fire_p := CPUParticles3D.new()
	fire_p.position = Vector3(0.0, 0.05, 0.0)
	fire_p.amount = 18
	fire_p.lifetime = 0.55
	fire_p.preprocess = 0.5
	fire_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	fire_p.emission_ring_radius = 0.26
	fire_p.emission_ring_inner_radius = 0.14
	fire_p.emission_ring_height = 0.04
	fire_p.gravity = Vector3(0.0, 0.75, 0.0)
	fire_p.initial_velocity_min = 0.08
	fire_p.initial_velocity_max = 0.22
	var fq := QuadMesh.new()
	fq.size = Vector2(0.11, 0.14)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.62, 0.18, 0.85)
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fq.material = fm
	fire_p.mesh = fq
	root.add_child(fire_p)

	# 锅口缓缓飘起的暖白炖菜蒸汽粒子
	var steam := CPUParticles3D.new()
	steam.position = Vector3(0.0, 0.42, 0.0)
	steam.amount = 10
	steam.lifetime = 1.6
	steam.preprocess = 1.2
	steam.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	steam.emission_sphere_radius = 0.14
	steam.gravity = Vector3(0.03, 0.26, 0.0)
	steam.initial_velocity_min = 0.04
	steam.initial_velocity_max = 0.10
	var sq := QuadMesh.new()
	sq.size = Vector2(0.16, 0.16)
	var stm := StandardMaterial3D.new()
	stm.albedo_color = Color(0.95, 0.90, 0.80, 0.22)
	stm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sq.material = stm
	steam.mesh = sq
	root.add_child(steam)


## 真 3D 实木兵器架（替代压扁白点纸片，卡兹大剑稳稳立靠其上）
func _build_3d_weapon_rack(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)
	var mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.92)
	mat.albedo_color = Color(0.76, 0.66, 0.58)
	var rw := 1.72
	# 左右与中段三根立柱
	var post_m := BoxMesh.new()
	post_m.size = Vector3(0.11, 1.12, 0.11)
	for px in [-rw * 0.5, 0.0, rw * 0.5]:
		var p := MeshInstance3D.new()
		p.mesh = post_m
		p.material_override = mat
		p.position = Vector3(px, 0.56, 0.0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(p)
	# 上下横木条 + 底座
	var rail_m := BoxMesh.new()
	rail_m.size = Vector3(rw + 0.12, 0.09, 0.14)
	for ry in [0.10, 0.52, 0.96]:
		var r := MeshInstance3D.new()
		r.mesh = rail_m
		r.material_override = mat
		r.position = Vector3(0.0, ry, 0.0)
		r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(r)
	# 卡兹大剑干净立靠在兵器架前侧
	var sw := _add_prop("res://assets/kaz-green/home-sword.png", pos + Vector3(-0.36, 0.0, 0.12), 0.78, Vector2.ZERO, 0.08)
	if sw != null:
		sw.rotation_degrees.z = -38.0
	_blocks.append(Rect2(Vector2(pos.x - rw * 0.5 - 0.08, pos.z - 0.18), Vector2(rw + 0.16, 0.36)))


func _build_3d_bed(pos: Vector3) -> void:
	# 真 3D 立体单人红床：平躺被褥床垫盒 + 北侧竖立木床头板
	var bw := 1.18
	var bh := 0.42
	var bd := 1.96
	_build_3d_box_furniture(
		pos, Vector3(bw, bh, bd),
		HOME_DIR + "bed_top.png",
		HOME_DIR + "bed_front.png",
		HOME_DIR + "wood_plank.png",
		0.06
	)
	# 床头木栏板（竖立在床北端）
	var head_mi := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(bw + 0.06, 0.88, 0.12)
	head_mi.mesh = hm
	var head_mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.92)
	head_mat.albedo_color = Color(0.72, 0.62, 0.55)
	head_mi.material_override = head_mat
	head_mi.position = Vector3(pos.x, 0.44, pos.z - bd * 0.5 - 0.04)
	head_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(head_mi)
	var head_face := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(bw, 0.48)
	head_face.mesh = hq
	head_face.material_override = _make_face_mat(HOME_DIR + "bed_head.png", 0.90)
	head_face.position = Vector3(pos.x, 0.66, pos.z - bd * 0.5 + 0.025)
	add_child(head_face)


func _add_prop(tex_name: String, pos: Vector3, scale_mul := 1.0, block_half := Vector2.ZERO, y_off := 0.0, cast_sh := true, shaded := true) -> Sprite3D:
	var path := tex_name if tex_name.begins_with("res://") else (HOME_DIR + tex_name + ".png")
	if not ResourceLoader.exists(path):
		return null
	var tex := load(path) as Texture2D
	if tex == null:
		return null
	var spr := Sprite3D.new()
	spr.texture = tex
	spr.pixel_size = PIXEL_SIZE * scale_mul
	spr.centered = false
	spr.offset = Vector2(-float(tex.get_width()) * 0.5, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = shaded
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.position = Vector3(pos.x, y_off, pos.z)
	add_child(spr)
	if block_half != Vector2.ZERO:
		_blocks.append(Rect2(Vector2(pos.x - block_half.x, pos.z - block_half.y), block_half * 2.0))
	return spr


func _add_anim_prop(frames_paths: Array[String], fps: float, pos: Vector3, scale_mul := 1.0, y_off := 0.0, shaded := false) -> AnimatedSprite3D:
	var sf := SpriteFrames.new()
	sf.add_animation("loop")
	sf.set_animation_speed("loop", fps)
	sf.set_animation_loop("loop", true)
	var w := 48
	for p in frames_paths:
		if ResourceLoader.exists(p):
			var tex := load(p) as Texture2D
			if tex != null:
				w = tex.get_width()
				sf.add_frame("loop", tex)
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = sf
	spr.pixel_size = PIXEL_SIZE * scale_mul
	spr.centered = false
	spr.offset = Vector2(-float(w) * 0.5, 0.0)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = shaded
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.position = Vector3(pos.x, y_off, pos.z)
	spr.play("loop")
	add_child(spr)
	return spr


## 通用外部 .glb 3D 低模像素适配加载器：
## 自动按目标高度等比归一化、精准对齐脚底 y=0 与水平中心、强制 Nearest 像素采样与亚光木石质感，
## 后续任何 CC0 / itch.io / Blockbench 导出的 .glb 家具小部件都可一行直接接入。
func _place_glb_prop(
	glb_file: String,
	pos: Vector3,
	target_h: float,
	yaw_deg := 0.0,
	block_half := Vector2.ZERO,
	extra_rough := 0.82,
	tint := Color.WHITE
) -> Node3D:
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
	_apply_pixel_3d_style(inst, extra_rough, tint)

	if block_half != Vector2.ZERO:
		_blocks.append(Rect2(Vector2(pos.x - block_half.x, pos.z - block_half.y), block_half * 2.0))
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
			var b := cur_xf * mi.mesh.get_aabb()
			merged = b
			has_any = true
	for child in node.get_children():
		var cb := _calc_local_aabb(child, cur_xf)
		if cb.size != Vector3.ZERO:
			if has_any:
				merged = merged.merge(cb)
			else:
				merged = cb
				has_any = true
	return merged if has_any else AABB()


func _apply_pixel_3d_style(node: Node, min_rough: float, tint := Color.WHITE) -> void:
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


## 风格化四柱实木单人床：1.14m x 1.94m 标准单人床尺度，与 1.72m 卡兹身高 1:1 匹配
func _build_3d_styled_bed(pos: Vector3, quilt_tex: String, sheet_col: Color, wood_tint := Color(0.76, 0.64, 0.56)) -> void:
	var bw := 1.14
	var bd := 1.94
	var bh := 0.40
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var wood_mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.90)
	wood_mat.albedo_color = wood_tint

	# 实木床箱底座
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(bw, 0.24, bd)
	base.mesh = bm
	base.material_override = wood_mat
	base.position = Vector3(0.0, 0.20, 0.0)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(base)

	# 4 根床柱 + 顶部木球雕饰（北侧高床头柱，南侧矮床尾柱）
	var post_h_head := 1.02
	var post_h_foot := 0.60
	var post_m_h := BoxMesh.new()
	post_m_h.size = Vector3(0.11, post_h_head, 0.11)
	var post_m_f := BoxMesh.new()
	post_m_f.size = Vector3(0.11, post_h_foot, 0.11)
	var knob_m := SphereMesh.new()
	knob_m.radius = 0.070
	knob_m.height = 0.14
	knob_m.radial_segments = 8
	knob_m.rings = 5
	for sx in [-bw * 0.5, bw * 0.5]:
		var ph := MeshInstance3D.new()
		ph.mesh = post_m_h
		ph.material_override = wood_mat
		ph.position = Vector3(sx, post_h_head * 0.5, -bd * 0.5)
		ph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(ph)
		var kh := MeshInstance3D.new()
		kh.mesh = knob_m
		kh.material_override = wood_mat
		kh.position = Vector3(sx, post_h_head + 0.05, -bd * 0.5)
		root.add_child(kh)

		var pf := MeshInstance3D.new()
		pf.mesh = post_m_f
		pf.material_override = wood_mat
		pf.position = Vector3(sx, post_h_foot * 0.5, bd * 0.5)
		pf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(pf)
		var kf := MeshInstance3D.new()
		kf.mesh = knob_m
		kf.material_override = wood_mat
		kf.position = Vector3(sx, post_h_foot + 0.05, bd * 0.5)
		root.add_child(kf)

	# 北侧床头横木栏板
	var hb := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(bw, 0.50, 0.09)
	hb.mesh = hbm
	hb.material_override = wood_mat
	hb.position = Vector3(0.0, 0.66, -bd * 0.5)
	hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(hb)

	# 浅色床单底垫
	var sheet_mat := StandardMaterial3D.new()
	sheet_mat.albedo_color = sheet_col
	sheet_mat.roughness = 0.95
	sheet_mat.metallic_specular = 0.06
	var matt := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(bw - 0.12, 0.18, bd - 0.14)
	matt.mesh = mm
	matt.material_override = sheet_mat
	matt.position = Vector3(0.0, bh - 0.06, 0.0)
	root.add_child(matt)

	# 像素织纹厚被褥（对齐 Winlu 手绘颗粒与深边描边）
	var quilt_mat := _make_face_mat(quilt_tex, 0.94, Vector3(1.0, 1.0, 1.0))
	var quilt := MeshInstance3D.new()
	var qm := BoxMesh.new()
	qm.size = Vector3(bw - 0.06, 0.15, bd * 0.64)
	quilt.mesh = qm
	quilt.material_override = quilt_mat
	quilt.position = Vector3(0.0, bh + 0.015, bd * 0.16)
	quilt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(quilt)

	# 鼓鼓白枕头
	var pillow := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(bw - 0.34, 0.14, 0.38)
	pillow.mesh = pm
	var pil_mat := StandardMaterial3D.new()
	pil_mat.albedo_color = Color(0.88, 0.85, 0.80)
	pil_mat.roughness = 0.95
	pil_mat.metallic_specular = 0.05
	pillow.material_override = pil_mat
	pillow.position = Vector3(0.0, bh + 0.06, -bd * 0.5 + 0.32)
	root.add_child(pillow)

	_blocks.append(Rect2(Vector2(pos.x - bw * 0.5 - 0.08, pos.z - bd * 0.5 - 0.08), Vector2(bw + 0.16, bd + 0.16)))


## 妹妹艾莉娜小女生房间专属：Winlu 像素木纹抽屉柜 + 椭圆雕框梳妆镜 + 小花瓶
func _build_3d_vanity(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var wood_mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.90)
	wood_mat.albedo_color = Color(0.82, 0.68, 0.58)

	# 实木梳妆台桌身与抽屉拉手
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.16, 0.72, 0.56)
	body.mesh = bm
	body.material_override = wood_mat
	body.position = Vector3(0.0, 0.36, 0.0)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(body)

	var top_p := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.24, 0.07, 0.62)
	top_p.mesh = tm
	top_p.material_override = wood_mat
	top_p.position = Vector3(0.0, 0.74, 0.0)
	root.add_child(top_p)

	# 两颗黄铜小抽屉拉手
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.76, 0.58, 0.30)
	brass.roughness = 0.55
	var km := SphereMesh.new()
	km.radius = 0.032
	km.height = 0.064
	for kx in [-0.28, 0.28]:
		var knob := MeshInstance3D.new()
		knob.mesh = km
		knob.material_override = brass
		knob.position = Vector3(kx, 0.52, 0.29)
		root.add_child(knob)

	# 椭圆形雕木梳妆镜（外框 + 柔亮银镜面）
	var frame := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.40
	fm.bottom_radius = 0.40
	fm.height = 0.07
	fm.radial_segments = 16
	frame.mesh = fm
	frame.material_override = wood_mat
	frame.position = Vector3(0.0, 1.24, -0.14)
	frame.rotation_degrees.x = 90.0
	frame.scale = Vector3(0.88, 1.0, 1.18)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(frame)

	var glass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.33
	gm.bottom_radius = 0.33
	gm.height = 0.08
	gm.radial_segments = 16
	glass.mesh = gm
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.68, 0.72, 0.78)
	glass_mat.roughness = 0.35
	glass_mat.metallic = 0.35
	glass.material_override = glass_mat
	glass.position = Vector3(0.0, 1.24, -0.13)
	glass.rotation_degrees.x = 90.0
	glass.scale = Vector3(0.86, 1.0, 1.16)
	root.add_child(glass)

	# 桌上小陶瓷粉花瓶
	var vase := MeshInstance3D.new()
	var vm := CylinderMesh.new()
	vm.top_radius = 0.045
	vm.bottom_radius = 0.065
	vm.height = 0.16
	vm.radial_segments = 8
	vase.mesh = vm
	var vase_mat := StandardMaterial3D.new()
	vase_mat.albedo_color = Color(0.84, 0.62, 0.68)
	vase_mat.roughness = 0.75
	vase.material_override = vase_mat
	vase.position = Vector3(0.38, 0.85, 0.04)
	root.add_child(vase)

	_blocks.append(Rect2(Vector2(pos.x - 0.64, pos.z - 0.34), Vector2(1.28, 0.68)))


## 卡兹佣兵卧室专属：实木盔甲人偶立架（使用像素钢甲贴图，铆钉板甲与 Winlu 画风完全一致）
func _build_3d_armor_stand(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var wood_mat := _make_face_mat(HOME_DIR + "wood_plank.png", 0.90)
	wood_mat.albedo_color = Color(0.66, 0.56, 0.48)
	var steel_mat := _make_face_mat(HOME_DIR + "armor_steel_px.png", 0.65)
	steel_mat.metallic = 0.35
	var leather_mat := StandardMaterial3D.new()
	leather_mat.albedo_color = Color(0.24, 0.16, 0.11)
	leather_mat.roughness = 0.90

	# 十字木底座 + 立杆
	for sz in [Vector3(0.56, 0.08, 0.12), Vector3(0.12, 0.08, 0.56)]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		b.mesh = bm
		b.material_override = wood_mat
		b.position = Vector3(0.0, 0.04, 0.0)
		root.add_child(b)
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.04
	pm.bottom_radius = 0.045
	pm.height = 1.26
	pm.radial_segments = 8
	pole.mesh = pm
	pole.material_override = wood_mat
	pole.position = Vector3(0.0, 0.64, 0.0)
	pole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(pole)

	# 像素板甲胸甲 + 皮革腰带
	var chest := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.24
	cm.bottom_radius = 0.19
	cm.height = 0.50
	cm.radial_segments = 10
	chest.mesh = cm
	chest.material_override = steel_mat
	chest.position = Vector3(0.0, 0.86, 0.0)
	chest.scale = Vector3(1.15, 1.0, 0.78)
	chest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(chest)

	var belt := MeshInstance3D.new()
	var blm := CylinderMesh.new()
	blm.top_radius = 0.21
	blm.bottom_radius = 0.21
	blm.height = 0.09
	blm.radial_segments = 10
	belt.mesh = blm
	belt.material_override = leather_mat
	belt.position = Vector3(0.0, 0.65, 0.0)
	belt.scale = Vector3(1.16, 1.0, 0.80)
	root.add_child(belt)

	# 双侧钢制肩甲
	var pauldron_m := SphereMesh.new()
	pauldron_m.radius = 0.145
	pauldron_m.height = 0.24
	pauldron_m.radial_segments = 8
	pauldron_m.rings = 5
	for sx in [-0.30, 0.30]:
		var pd := MeshInstance3D.new()
		pd.mesh = pauldron_m
		pd.material_override = steel_mat
		pd.position = Vector3(sx, 1.02, 0.0)
		pd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(pd)

	# 顶上佣兵圆铁盔
	var helm := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.155
	hm.height = 0.32
	hm.radial_segments = 10
	hm.rings = 6
	helm.mesh = hm
	helm.material_override = steel_mat
	helm.position = Vector3(0.0, 1.32, 0.0)
	helm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(helm)

	_blocks.append(Rect2(Vector2(pos.x - 0.36, pos.z - 0.32), Vector2(0.72, 0.64)))


## 贴西墙一字型整体实木料理案板 & 洗菜石槽（参考图厨房格局 + Winlu 木纹统一画风）
func _build_3d_kitchen_counter(pos: Vector3) -> void:
	var cw := 0.82
	var ch := 0.76
	var cd := 1.72
	_build_3d_box_furniture(
		pos, Vector3(cw, ch, cd),
		HOME_DIR + "wood_plank.png",
		HOME_DIR + "wood_plank.png",
		HOME_DIR + "kitchen_front.png",
		0.05
	)
	# 嵌入式深石洗菜槽（位于台面南侧）
	var basin := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.06, 0.54)
	basin.mesh = bm
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.16, 0.18, 0.20)
	stone_mat.roughness = 0.92
	basin.material_override = stone_mat
	basin.position = pos + Vector3(0.02, ch + 0.015, 0.42)
	add_child(basin)

	# 槽内清水微光面
	var water := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(0.42, 0.44)
	water.mesh = wm
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.24, 0.38, 0.48)
	wmat.roughness = 0.28
	water.material_override = wmat
	water.position = pos + Vector3(0.02, ch + 0.05, 0.42)
	add_child(water)

	# 料理案板北端小陶罐与面包
	_place_glb_prop("serving_bowl.glb", pos + Vector3(0.04, ch, -0.45), 0.10, 15.0, Vector2.ZERO, 0.88, Color(0.76, 0.68, 0.60))
	_place_glb_prop("wine_bottle.glb", pos + Vector3(-0.14, ch, -0.18), 0.24, 0.0, Vector2.ZERO, 0.65, Color(0.82, 0.80, 0.76))


func _build_furniture() -> void:
	var half_d := ROOM_D * 0.5
	var north_wall_z := -half_d
	# 统一 Winlu 深暖复古色域（彻底压掉外部 GLB 的亮橘色与塑料感，和 Winlu 墙/地/人融为同一画师作品）
	var winlu_wood := Color(0.72, 0.62, 0.54)

	# ==========================================================================
	# 1 号房（左，x ∈ [-7.2, -2.4]，z ∈ [-4.8, -1.25]）：仓库摆了张床（减法提纯，舒展自然）
	# ==========================================================================
	_build_3d_styled_bed(
		Vector3(-6.20, 0.0, -3.45),
		HOME_DIR + "quilt_cream_px.png",
		Color(0.88, 0.84, 0.76),
		Color(0.74, 0.64, 0.56)
	)
	# 靠右错落堆叠的 3 只复古深木货箱 + 1 只靠墙橡木酒桶 + 1 只面粉麻袋（去掉门柱夹缝里硬塞的宝箱）
	var crate_tint := Color(0.58, 0.48, 0.38)
	_place_glb_prop("wooden_crate.glb", Vector3(-3.86, 0.0, -3.88), 0.64, 6.0, Vector2(0.36, 0.36), 0.90, crate_tint)
	_place_glb_prop("wooden_crate.glb", Vector3(-3.08, 0.0, -3.55), 0.64, -14.0, Vector2(0.36, 0.36), 0.90, crate_tint)
	_place_glb_prop("wooden_crate.glb", Vector3(-3.68, 0.64, -3.76), 0.58, 22.0, Vector2.ZERO, 0.90, crate_tint)
	_place_glb_prop("keg_on_stand.glb", Vector3(-3.20, 0.0, -2.28), 0.82, -75.0, Vector2(0.40, 0.40), 0.88, winlu_wood)
	_place_glb_prop("flour_sack.glb", Vector3(-4.04, 0.0, -2.46), 0.52, 18.0, Vector2(0.28, 0.28), 0.94, Color(0.80, 0.76, 0.70))
	var lt1 := _add_anim_prop(
		[HOME_DIR + "lantern_0.png", HOME_DIR + "lantern_1.png", HOME_DIR + "lantern_2.png"],
		4.5, Vector3(-3.45, 0.0, north_wall_z + 0.14), 0.70, 1.38, false
	)
	_lantern_sprs.append(lt1)
	_add_point_light(Vector3(-4.8, 1.95, -3.0), Color(1.0, 0.76, 0.42), 1.35, 5.4, 0.08, "lantern")

	# ==========================================================================
	# 2 号房（中，x ∈ [-2.4, +2.4]，z ∈ [-4.8, -1.25]）：妹妹艾莉娜的小女生房间
	# ==========================================================================
	_build_3d_styled_bed(
		Vector3(-1.42, 0.0, -3.45),
		HOME_DIR + "quilt_pink_px.png",
		Color(0.94, 0.90, 0.91),
		Color(0.82, 0.68, 0.58)
	)
	_teddy = _add_prop("teddy_clean", Vector3(-1.42, 0.0, -3.35), 0.98, Vector2.ZERO, 0.50, true, true)
	if _teddy != null:
		_teddy.rotation_degrees.x = -12.0

	_build_3d_vanity(Vector3(1.18, 0.0, -4.10))
	_place_glb_prop("stool_tavern.glb", Vector3(1.18, 0.0, -3.18), 0.44, 0.0, Vector2(0.24, 0.24), 0.88, winlu_wood)
	var pink_pad := MeshInstance3D.new()
	var ppm := CylinderMesh.new()
	ppm.top_radius = 0.21
	ppm.bottom_radius = 0.22
	ppm.height = 0.07
	ppm.radial_segments = 12
	pink_pad.mesh = ppm
	pink_pad.material_override = _make_face_mat(HOME_DIR + "quilt_pink_px.png", 0.94)
	pink_pad.position = Vector3(1.18, 0.45, -3.18)
	add_child(pink_pad)

	_add_prop("painting_cottage", Vector3(1.38, 0.0, north_wall_z + 0.05), 0.70, Vector2.ZERO, 1.56, false, true)
	_add_point_light(Vector3(0.0, 1.95, -2.9), Color(1.0, 0.80, 0.66), 1.55, 5.4, 0.05, "lamp")

	# ==========================================================================
	# 3 号房（右，x ∈ [+2.4, +7.2]，z ∈ [-4.8, -1.25]）：卡兹的佣兵卧室（清爽3件核心装备绝不堆叠）
	# ==========================================================================
	_build_3d_styled_bed(
		Vector3(3.36, 0.0, -3.45),
		HOME_DIR + "quilt_merc_px.png",
		Color(0.80, 0.82, 0.80),
		Color(0.62, 0.52, 0.46)
	)
	_add_prop("wall_shield", Vector3(3.52, 0.0, north_wall_z + 0.05), 0.68, Vector2.ZERO, 1.56, false, true)
	# 靠北右：清爽大兵器架插卡兹大剑；靠东中段：像素钢甲人偶架；靠南东角：铁皮加固佣兵装备箱
	_build_3d_weapon_rack(Vector3(5.65, 0.0, -4.18))
	_build_3d_armor_stand(Vector3(6.28, 0.0, -2.85))
	_place_glb_prop("guild_strongbox.glb", Vector3(6.22, 0.0, -1.85), 0.50, -82.0, Vector2(0.36, 0.28), 0.82, Color(0.76, 0.72, 0.68))
	var lt3 := _add_anim_prop(
		[HOME_DIR + "lantern_0.png", HOME_DIR + "lantern_1.png", HOME_DIR + "lantern_2.png"],
		4.5, Vector3(6.45, 0.0, north_wall_z + 0.14), 0.70, 1.38, false
	)
	_lantern_sprs.append(lt3)
	_add_point_light(Vector3(5.1, 1.95, -2.8), Color(1.0, 0.78, 0.48), 1.60, 5.6, 0.08, "lantern")

	# ==========================================================================
	# 南侧超大客厅 + 贴西墙一字型厨房（横平竖直、宽敞透气、绝不挡任何门洞！）
	# ==========================================================================
	# ---- 左侧一字型厨房工作线（紧贴西墙整齐排布，零斜杵大柜！）----
	_build_3d_stove(Vector3(-6.45, 0.0, -0.35))
	_add_point_light(Vector3(-6.20, 1.30, 0.15), Color(1.0, 0.56, 0.24), 2.35, 5.8, 0.22, "fire")
	_add_prop("water_bucket", Vector3(-5.52, 0.0, -0.84), 0.58, Vector2(0.22, 0.22), 0.0, true, true)
	# 连贯的实木料理案板 & 洗菜石槽（紧贴西墙正放）
	_build_3d_kitchen_counter(Vector3(-6.55, 0.0, 1.15))
	# 西墙上方挂晾厨房熏肉/咸鱼/香草/大蒜
	var kh := _add_prop("kitchen_hangings", Vector3(-ROOM_W * 0.5 + 0.06, 0.0, 0.95), 0.50, Vector2.ZERO, 1.48, false, true)
	if kh != null:
		kh.rotation_degrees.y = 90.0
	# 南西角紧贴西墙整齐码放：蔬菜筐 + 32px 像素双木桶架
	_place_glb_prop("vegetable_crate.glb", Vector3(-6.48, 0.0, 2.52), 0.38, 90.0, Vector2(0.32, 0.30), 0.90, winlu_wood)
	_place_glb_prop("barrel_rack_px.glb", Vector3(-6.42, 0.0, 3.55), 0.76, 90.0, Vector2(0.40, 0.48), 0.90, Color(0.82, 0.76, 0.70))

	# ---- 客厅中左餐桌区（x = -2.75, z = 2.05，完全避开 1/2 号房门洞与正南大门洞！）----
	var tbl_pos := Vector3(-2.75, 0.0, 2.05)
	var tbl_h := 0.70
	_place_glb_prop("long_trestle_table.glb", tbl_pos, tbl_h, 0.0, Vector2(1.22, 0.54), 0.90, winlu_wood)
	_place_glb_prop("captains_chair.glb", tbl_pos + Vector3(-1.52, 0.0, 0.0), 0.90, 90.0, Vector2(0.36, 0.36), 0.90, winlu_wood)
	_place_glb_prop("captains_chair.glb", tbl_pos + Vector3(1.52, 0.0, 0.0), 0.90, -90.0, Vector2(0.36, 0.36), 0.90, winlu_wood)

	# 餐桌表面生活美食（全统一复古低饱和色调，彻底告别惨白与亮橘塑料感）
	_place_glb_prop("serving_bowl.glb", tbl_pos + Vector3(-0.82, tbl_h, -0.04), 0.095, 12.0, Vector2.ZERO, 0.88, Color(0.76, 0.68, 0.58))
	_place_glb_prop("bread_loaf.glb", tbl_pos + Vector3(-0.50, tbl_h, 0.10), 0.13, -18.0, Vector2.ZERO, 0.90, Color(0.84, 0.76, 0.64))
	_place_glb_prop("wine_bottle.glb", tbl_pos + Vector3(-0.38, tbl_h, -0.20), 0.27, 15.0, Vector2.ZERO, 0.65, Color(0.80, 0.78, 0.74))
	_place_glb_prop("tankard_set.glb", tbl_pos + Vector3(-0.18, tbl_h, -0.10), 0.15, -18.0, Vector2.ZERO, 0.86, winlu_wood)
	_place_glb_prop("candelabra.glb", tbl_pos + Vector3(0.42, tbl_h, -0.06), 0.42, 0.0, Vector2.ZERO, 0.65, Color(0.84, 0.74, 0.54))
	for fx in [-0.13, 0.0, 0.13]:
		var fl := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.022
		fm.height = 0.070
		fm.radial_segments = 6
		fm.rings = 4
		fl.mesh = fm
		var fmat := StandardMaterial3D.new()
		fmat.albedo_color = Color(1.0, 0.88, 0.42)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.70, 0.22)
		fmat.emission_energy_multiplier = 2.6
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fl.material_override = fmat
		fl.position = tbl_pos + Vector3(0.42 + fx, tbl_h + (0.43 if fx == 0.0 else 0.39), -0.06)
		add_child(fl)
	_add_point_light(tbl_pos + Vector3(0.35, tbl_h + 0.72, 0.35), Color(1.0, 0.76, 0.44), 1.75, 6.4, 0.10, "candle")

	var book_spr := _add_prop("open_book", tbl_pos + Vector3(0.84, 0.0, 0.14), 0.62, Vector2.ZERO, tbl_h + 0.02, false, true)
	if book_spr != null:
		book_spr.rotation_degrees.x = -58.0

	# ---- 客厅右侧宽敞透气区（彻底去掉奇怪的酒馆亮橘圆桌圆凳！只留端正靠东墙的复古书架、储物木箱、挂画摆钟与绿植）----
	_place_glb_prop("bookcase_tavern.glb", Vector3(6.62, 0.0, 0.25), 1.62, -90.0, Vector2(0.36, 0.70), 0.90, winlu_wood)
	_place_glb_prop("storage_chest.glb", Vector3(6.48, 0.0, 2.05), 0.56, -90.0, Vector2(0.36, 0.44), 0.88, winlu_wood)
	_add_prop("plant", Vector3(6.45, 0.0, 3.65), 0.92, Vector2(0.36, 0.30))
	var east_paint := _add_prop("painting_lake", Vector3(ROOM_W * 0.5 - 0.06, 0.0, 1.95), 0.84, Vector2.ZERO, 1.32, false, true)
	if east_paint != null:
		east_paint.rotation_degrees.y = -90.0
	var east_clk := _add_prop("wall_clock_wood", Vector3(ROOM_W * 0.5 - 0.06, 0.0, 3.10), 0.78, Vector2.ZERO, 1.20, false, true)
	if east_clk != null:
		east_clk.rotation_degrees.y = -90.0
	# 客厅右侧温和暖壁灯（保证右侧宽敞地板有温暖层次，不会发暗）
	_add_point_light(Vector3(5.2, 1.85, 1.65), Color(1.0, 0.76, 0.46), 1.35, 6.2, 0.06, "lamp")

	# 前侧柔和室光漫反射（位于角色群体 +Z 侧，保证暖夜模式下人物正面与客厅地板温润清晰）
	_add_point_light(Vector3(0.4, 2.1, 5.4), Color(1.0, 0.78, 0.50), 0.95, 11.0, 0.0, "bounce")


# ==============================================================================
# 4. 三位像素主角（复用现有资产，AnimatedSprite3D 吃 3D 光照 + 真实投射阴影）
# ==============================================================================

func _build_actors() -> void:
	# 严格 1:1 现实人体与建筑比例（门高 2.12m、床长 1.94m、餐桌高 0.70m、厨台高 0.76m）：
	# 三主角全员统一 64x64 HD-2D 经典 2.4~2.7 头身像素规范（五官清晰、画风完全一致）：
	# 卡兹 ~1.72m（1.33x），伊兰 ~1.62m（1.27x），妹妹艾莉娜 ~1.36m（1.16x）
	_kaz = Node3D.new()
	_kaz.position = Vector3(0.65, 0.0, 2.55)
	add_child(_kaz)
	_kaz_spr = AnimatedSprite3D.new()
	_kaz_spr.sprite_frames = _build_kaz_frames()
	_kaz_spr.pixel_size = PIXEL_SIZE * 1.33
	_kaz_spr.centered = false
	_kaz_spr.offset = Vector2(-32.0, -1.0)
	_kaz_spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_kaz_spr.shaded = true
	_kaz_spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	_kaz_spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_kaz_spr.rotation_degrees.x = -6.0
	_kaz_spr.animation = "idle-south"
	_kaz_spr.frame = 0
	_kaz.add_child(_kaz_spr)
	_add_blob_shadow(_kaz, 0.64)

	# 艾莉娜（站在餐桌右前方的客厅开阔处迎向哥哥，统一 2.5 头身双马尾新版，带灵动撒娇待机）
	_alina = Node3D.new()
	_alina.position = Vector3(-0.62, 0.0, 1.38)
	add_child(_alina)
	var alina_frames: Array[String] = []
	for i in 9:
		var p := "res://assets/alina/anim-cajole/%d.png" % i
		if ResourceLoader.exists(p):
			alina_frames.append(p)
	if alina_frames.is_empty():
		alina_frames.append("res://assets/elina/south-draft-home.png")
	var alina_spr := _make_actor_anim_sprite(alina_frames, 7.0, 1.24, -2.0)
	_alina.add_child(alina_spr)
	_add_blob_shadow(_alina, 0.52)
	_blocks.append(Rect2(Vector2(_alina.position.x - 0.32, _alina.position.z - 0.28), Vector2(0.64, 0.56)))

	# 伊兰（站在厨房料理台前侧，避开水桶重叠，自然照看厨房）
	_elan = Node3D.new()
	_elan.position = Vector3(-5.12, 0.0, 1.05)
	add_child(_elan)
	var elan_path := "res://assets/elan-maid/south.png"
	if not ResourceLoader.exists(elan_path):
		elan_path = "res://assets/elan-south.png"
	var elan_spr := _make_actor_anim_sprite([elan_path], 1.0, 1.27, -1.0)
	_elan.add_child(elan_spr)
	_add_blob_shadow(_elan, 0.56)
	_blocks.append(Rect2(Vector2(_elan.position.x - 0.32, _elan.position.z - 0.28), Vector2(0.64, 0.56)))


func _build_kaz_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	var adult_base := HOME_DIR + "actors/kaz_adult20s/"
	var octo_base := HOME_DIR + "actors/kaz_octopath/"
	for d in PLAYER_DIRS:
		var ds: String = str(d)
		var idle_name: String = "idle-" + ds
		sf.add_animation(idle_name)
		sf.set_animation_speed(idle_name, 1.0)
		sf.set_animation_loop(idle_name, false)
		var idle_p := adult_base + "rotations/%s.png" % ds
		if not ResourceLoader.exists(idle_p):
			idle_p = octo_base + "rotations/%s.png" % ds
		if ResourceLoader.exists(idle_p):
			sf.add_frame(idle_name, load(idle_p) as Texture2D)

		sf.add_animation(ds)
		sf.set_animation_speed(ds, 9.0)
		sf.set_animation_loop(ds, true)
		for i in 8:
			var p := adult_base + "walk/%s/%d.png" % [ds, i]
			if not ResourceLoader.exists(p):
				p = octo_base + "walk/%s/%d.png" % [ds, i]
			if not ResourceLoader.exists(p):
				p = "res://assets/kaz-green/home-walk-%s/%d.png" % [ds, i]
			if ResourceLoader.exists(p):
				sf.add_frame(ds, load(p) as Texture2D)
	return sf


func _make_actor_anim_sprite(paths: Array[String], fps: float, scale_mul: float, y_pad := 0.0) -> AnimatedSprite3D:
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_speed("idle", fps)
	sf.set_animation_loop("idle", true)
	var w := 48
	for p in paths:
		if ResourceLoader.exists(p):
			var t := load(p) as Texture2D
			if t != null:
				w = t.get_width()
				sf.add_frame("idle", t)
	var spr := AnimatedSprite3D.new()
	spr.sprite_frames = sf
	spr.pixel_size = PIXEL_SIZE * scale_mul
	spr.centered = false
	spr.offset = Vector2(-float(w) * 0.5, y_pad)
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.shaded = true
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_OPAQUE_PREPASS
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	spr.rotation_degrees.x = -8.0
	spr.play("idle")
	return spr


func _add_blob_shadow(host: Node3D, diameter: float) -> void:
	# 脚底微柔贴地接触影（配合真实方向光 3D 投射影，角色彻底告别漂浮感）
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 32:
		for x in 32:
			var nx := (float(x) - 15.5) / 15.5
			var ny := (float(y) - 15.5) / 15.5
			var r2 := nx * nx + ny * ny
			if r2 < 1.0:
				var a := pow(1.0 - r2, 1.6) * 0.42
				img.set_pixel(x, y, Color(0.03, 0.02, 0.04, a))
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
	host.add_child(mi)


# ==============================================================================
# 5. 飘浮微尘 + HD-2D 镜头 + 统一后期 + HUD
# ==============================================================================

func _build_dust_particles() -> void:
	var p := CPUParticles3D.new()
	p.position = Vector3(0.1, 1.35, -0.5)
	p.amount = 36
	p.lifetime = 5.5
	p.preprocess = 3.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(4.2, 1.1, 2.2)
	p.gravity = Vector3(0.05, 0.02, 0.01)
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.08
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.055)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.90, 0.65, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	add_child(p)


func _build_camera() -> void:
	_camera = Camera3D.new()
	# 娃娃屋高俯视黄金角（-37.5°）：保持 1.88m 真实门高比例的同时，三间卧室床铺与装备完全通透可见
	_camera.fov = 31.0
	_camera.near = 0.5
	_camera.far = 60.0
	_camera.position = Vector3(0.0, 10.65, 13.05)
	_camera.rotation_degrees = Vector3(-37.5, 0.0, 0.0)
	add_child(_camera)
	_camera.make_current()


func _build_post_fx() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = POST_SHADER
	_post_rect.material = mat
	layer.add_child(_post_rect)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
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
	var panel := PanelContainer.new()
	panel.position = Vector2(10, 38)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiFeedback.make_hd2d_box(
		Color(0.06, 0.08, 0.13, 0.84), Color(0.86, 0.76, 0.52, 0.85), 3, 1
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
	_hud_label.add_theme_color_override("font_color", Color(0.97, 0.92, 0.78))
	mg.add_child(_hud_label)
	UiFeedback.add_gold_corners(panel, Color(0.95, 0.85, 0.58, 0.85), 4.0, 2.0)
	layer.add_child(panel)

	_hint_label = Label.new()
	_hint_label.position = Vector2(10, 338)
	_hint_label.size = Vector2(620, 18)
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint_label.add_theme_font_override("font", _font)
	_hint_label.add_theme_font_size_override("font_size", 10)
	_hint_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.76, 0.90))
	_hint_label.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.03, 0.92))
	_hint_label.add_theme_constant_override("outline_size", 3)
	_hint_label.text = "WASD/左键移动 · E交互 · [1]后期景深  [2]窗光束  [3]黄昏/暖夜  [4]全景/近景"
	layer.add_child(_hint_label)
	_refresh_hud()


func _refresh_hud() -> void:
	if _hud_label == null:
		return
	var mode_str := "暖夜炉火" if _night_mode else "夕阳微光"
	var cam_str := "游玩近景" if _closeup_cam else "全景娃娃屋"
	_hud_label.text = "2.5D 卡兹的家 · %s · %s · 后期:%s" % [
		mode_str, cam_str, "开" if _post_on else "关"
	]


func _apply_lighting_preset() -> void:
	if _env == null or _sun == null:
		return
	var e := _env.environment
	if _night_mode:
		e.ambient_light_color = Color(0.13, 0.16, 0.30)
		e.ambient_light_energy = 0.34
		_sun.light_color = Color(0.42, 0.56, 0.94)
		_sun.light_energy = 0.36
	else:
		# 压住夕阳主光与环境光，让金色丁达尔窗光束与炉火层次更立体不发白
		e.ambient_light_color = Color(0.20, 0.21, 0.32)
		e.ambient_light_energy = 0.44
		_sun.light_color = Color(1.0, 0.80, 0.54)
		_sun.light_energy = 0.78
	for w in _window_sprs:
		w.modulate = Color(0.36, 0.50, 0.86) if _night_mode else Color(1.22, 1.06, 0.82)
	for r in _godrays:
		r.visible = _rays_on
		for child in r.get_children():
			if child is MeshInstance3D:
				var sm := (child as MeshInstance3D).material_override as ShaderMaterial
				if sm != null:
					sm.set_shader_parameter(
						"ray_color",
						Color(0.45, 0.62, 1.0, 0.20) if _night_mode else Color(1.0, 0.86, 0.54, 0.30)
					)
	for l in _lights:
		var node := l["node"] as OmniLight3D
		if l["tag"] == "window":
			node.light_energy = 0.52 if _night_mode else float(l["base"])
			node.light_color = Color(0.42, 0.60, 0.98) if _night_mode else Color(1.0, 0.84, 0.54)
		elif l["tag"] == "bounce":
			# 暖夜模式下柔和提亮角色正面炉火/烛光漫反射，保持电影级冷暖层次
			node.light_energy = 1.05 if _night_mode else 0.42
		else:
			node.light_energy = float(l["base"]) * (1.32 if _night_mode else 0.95)
	if _post_rect != null:
		_post_rect.visible = _post_on
	_refresh_hud()


# ==============================================================================
# 6. 输入、移动与 3D 交互（支持 WASD / 点击地面 / E 交互 / 1-2-3 对比）
# ==============================================================================

func _unhandled_input(event: InputEvent) -> void:
	if _talk_open:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_advance_talk()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			if (event as InputEventKey).keycode in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_E]:
				_advance_talk()
				get_viewport().set_input_as_handled()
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
					_night_mode = not _night_mode
					_apply_lighting_preset()
				KEY_4:
					_closeup_cam = not _closeup_cam
					_refresh_hud()
				KEY_M:
					_exit_to_city()
				KEY_E, KEY_SPACE:
					_try_interact_nearest()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT and _camera != null:
			var from := _camera.project_ray_origin(mb.position)
			var dir := _camera.project_ray_normal(mb.position)
			if absf(dir.y) > 0.001:
				var t := -from.y / dir.y
				if t > 0.0:
					var hit := from + dir * t
					# 点在艾莉娜/伊兰/泰迪熊附近直接交互，否则走过去
					if _try_interact_at(hit):
						return
					var hx := clampf(hit.x, -ROOM_W * 0.5 + 0.55, ROOM_W * 0.5 - 0.55)
					var hz := clampf(hit.z, -ROOM_D * 0.5 + 0.85, ROOM_D * 0.5 - 0.45)
					_kaz_target = Vector3(hx, 0.0, hz)
					_kaz_has_target = true


func _try_interact_at(world_pt: Vector3) -> bool:
	if world_pt.distance_to(_alina.position) < 0.85:
		_interact_alina()
		return true
	if world_pt.distance_to(_elan.position) < 0.85:
		_interact_elan()
		return true
	if _teddy != null and world_pt.distance_to(_teddy.position) < 0.75:
		_interact_teddy()
		return true
	return false


func _try_interact_nearest() -> void:
	var p := _kaz.position
	if p.distance_to(_alina.position) < 1.55:
		_interact_alina()
	elif p.distance_to(_elan.position) < 1.55:
		_interact_elan()
	elif _teddy != null and p.distance_to(_teddy.position) < 1.45:
		_interact_teddy()
	elif p.z > ROOM_D * 0.5 - 1.15 and absf(p.x) < 1.35:
		_exit_to_city()


func _exit_to_city() -> void:
	if ResourceLoader.exists("res://scenes/city.tscn"):
		get_tree().change_scene_to_file("res://scenes/city.tscn")


func _interact_alina() -> void:
	_bounce_node3d(_alina, 0.24)
	_say_3d(_alina.position + Vector3(0, 1.35, 0), "艾莉娜", "炉灶上的炖菜快好啦，哥哥今晚别再往灰松林乱跑了哦！")


func _interact_elan() -> void:
	_bounce_node3d(_elan, 0.12)
	_say_3d(_elan.position + Vector3(0, 1.35, 0), "伊兰", "傍晚的阳光照进屋里真暖和……谢谢你收留我，卡兹。")


func _interact_teddy() -> void:
	# 致敬推文 1：软乎乎泰迪熊的挤压回弹手感！
	if _teddy != null:
		var tw := create_tween()
		tw.tween_property(_teddy, "scale", Vector3(1.16, 0.84, 1.0), 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_teddy, "scale", Vector3(0.95, 1.06, 1.0), 0.11).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_teddy, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_SINE)
	_say_3d(_teddy.position + Vector3(0, 1.05, 0), "卡兹", "（心想）艾莉娜珍藏的毛绒大熊，软乎乎的……别让她看见我在捏。")


func _bounce_node3d(n: Node3D, height: float) -> void:
	var tw := create_tween()
	tw.tween_property(n, "position:y", height, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position:y", 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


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
	# 灯火柔和摇曳（极轻 sin 运算）
	for l in _lights:
		var amp := float(l["amp"])
		if amp > 0.001:
			var node := l["node"] as OmniLight3D
			var mult := 1.28 if _night_mode else 1.0
			node.light_energy = float(l["base"]) * mult + sin(_elapsed * 5.8 + float(l["phase"])) * amp + cos(_elapsed * 11.3 + float(l["phase"])) * amp * 0.35

	if _shot:
		if Engine.get_process_frames() >= 36:
			var out_name := "res://hd2d_home_v16_dusk.png"
			if _closeup_cam:
				out_name = "res://hd2d_home_v16_closeup.png"
			elif _night_mode:
				out_name = "res://hd2d_home_v16_night.png"
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(out_name))
			get_tree().quit()
		return

	if not _talk_open:
		_update_kaz_move(delta)

	_apply_camera_pose(1.0)


func _apply_camera_pose(t: float) -> void:
	if _camera == null or _kaz == null:
		return
	if _closeup_cam:
		# 真实 HD-2D 游玩近中景跟随镜头（对标《八方旅人》/ 黑夜猫奏的室内步行视野，人物与表情清脆锐利）
		var tx := clampf(_kaz.position.x * 0.65 - 1.35, -3.4, 3.4)
		var ty := 6.05
		var tz := _kaz.position.z + 6.95
		_camera.position = _camera.position.lerp(Vector3(tx, ty, tz), t)
		_camera.rotation_degrees.x = lerpf(_camera.rotation_degrees.x, -33.5, t)
	else:
		# 娃娃屋全景俯视（完整展现三室一厅布局，走入任意房间都看得清清楚楚）
		var tx := clampf(_kaz.position.x * 0.35, -2.2, 2.2)
		var ty := 10.65
		var tz := 13.05 + clampf(_kaz.position.z * 0.28, -1.2, 1.0)
		_camera.position = _camera.position.lerp(Vector3(tx, ty, tz), t)
		_camera.rotation_degrees.x = lerpf(_camera.rotation_degrees.x, -37.5, t)


func _update_kaz_move(delta: float) -> void:
	var dir := Vector2.ZERO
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
		dir = dir.normalized()
	elif _kaz_has_target:
		var diff := Vector2(_kaz_target.x - _kaz.position.x, _kaz_target.z - _kaz.position.z)
		if diff.length() < 0.10:
			_kaz_has_target = false
		else:
			dir = diff.normalized()

	if dir.length_squared() > 0.01:
		_kaz_facing = _vec_to_dir(dir)
		var step := dir * PLAYER_SPEED * delta
		var nx := clampf(_kaz.position.x + step.x, -ROOM_W * 0.5 + 0.55, ROOM_W * 0.5 - 0.55)
		var nz := clampf(_kaz.position.z + step.y, -ROOM_D * 0.5 + 0.85, ROOM_D * 0.5 - 0.45)
		if not _is_blocked(Vector2(nx, _kaz.position.z)):
			_kaz.position.x = nx
		if not _is_blocked(Vector2(_kaz.position.x, nz)):
			_kaz.position.z = nz
		if _kaz_spr.animation != _kaz_facing or not _kaz_spr.is_playing():
			_kaz_spr.play(_kaz_facing)
		_kaz_walk_t += delta
	else:
		var idle_anim := "idle-" + _kaz_facing
		if _kaz_spr.sprite_frames.has_animation(idle_anim):
			if _kaz_spr.animation != idle_anim:
				_kaz_spr.animation = idle_anim
		elif _kaz_spr.animation != _kaz_facing:
			_kaz_spr.animation = _kaz_facing
		_kaz_spr.stop()
		_kaz_spr.frame = 0


func _is_blocked(p: Vector2) -> bool:
	for r in _blocks:
		if r.grow(0.18).has_point(p):
			return true
	return false


func _vec_to_dir(v: Vector2) -> String:
	var a := atan2(v.y, v.x)
	var idx := int(round(a / (TAU / 8.0))) % 8
	if idx < 0:
		idx += 8
	return PLAYER_DIRS[idx]
