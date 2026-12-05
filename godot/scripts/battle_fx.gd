class_name BattleFx
extends RefCounted

# 战斗特效：斩击动画、护盾动画、AP 珠子碎裂。
# 贴图通过 host 的缓存加载，避免开战时从磁盘解 PNG。

var _host: CanvasLayer
var _stage: Control
var _foe_panel: Control
var _bar: Control
var _tex_loader: Callable

var slash: TextureRect
var shield: TextureRect

var _slash_frames: Array[Texture2D] = []
var _slash_i := 0
var _slash_timer: Timer
var _shield_tween: Tween
var _sfx_hit: AudioStreamPlayer
var _sfx_card: AudioStreamPlayer
var _sfx_shield: AudioStreamPlayer
var _sfx_block_hit: AudioStreamPlayer
var _sfx_poison: AudioStreamPlayer
var _sfx_buff: AudioStreamPlayer
var _sfx_death: AudioStreamPlayer
var _sfx_multi: AudioStreamPlayer
var _multi_serial := 0
var _execute_serial := 0
var _execute_tween: Tween
var _shake_tween: Tween
var _execute_art: TextureRect
var _execute_saved: Dictionary = {}
var _execute_peers: Array[Dictionary] = []
var _execute_shade: ColorRect
var _execute_cut: Polygon2D
var _execute_number: Label
var _white_material: ShaderMaterial
var _vfx_spark: AnimatedSprite2D
var _vfx_crit: AnimatedSprite2D
var _vfx_parry: AnimatedSprite2D
var _vfx_claw: AnimatedSprite2D
var _vfx_sword: AnimatedSprite2D
var _vfx_block: AnimatedSprite2D
var _vfx_poison: AnimatedSprite2D
var _vfx_death: AnimatedSprite2D
var _vfx_pivots: Dictionary = {}
var _normal_hit_tween: Tween
var _hero_hurt_flash: TextureRect
var _hero_flash_tween: Tween
var _float_layer: Control
var _shield_ring: Control
var _shield_ring_progress := 0.0
var _shield_ring_color := Color(0.58, 0.88, 1.0)
var _shield_ring_tween: Tween
var _float_recent: Array[Dictionary] = []
var _target_outline_mat: ShaderMaterial
var _poison_outline_mat: ShaderMaterial

const HERO_HIT_POS := Vector2(320, 212)
const BURN_SHADER := preload("res://shaders/pixel_burn_dissolve.gdshader")
const OUTLINE_SHADER := preload("res://shaders/pixel_outline.gdshader")
const FLOAT_SPREAD_OFFSETS: Array[Vector2] = [
	Vector2(0, 0), Vector2(18, -8), Vector2(-18, -6), Vector2(30, -16), Vector2(-30, -14), Vector2(10, -22),
]

const EXECUTE_HIT_FRAMES := 3
const WHITE_FLASH_SHADER := """
shader_type canvas_item;
uniform float flash_amount = 0.0;
void fragment() {
	vec4 pixel = texture(TEXTURE, UV) * COLOR;
	COLOR = vec4(mix(pixel.rgb, vec3(1.0), flash_amount), pixel.a);
}
"""


func setup(host: CanvasLayer, stage: Control, foe_panel: Control, bar: Control, tex_loader: Callable) -> void:
	_host = host
	_stage = stage
	_foe_panel = foe_panel
	_bar = bar
	_tex_loader = tex_loader


func build() -> void:
	slash = TextureRect.new()
	slash.visible = false
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slash.z_index = 9
	slash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	slash.stretch_mode = TextureRect.STRETCH_SCALE
	slash.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	slash.size = Vector2(96, 64)
	_stage.add_child(slash)
	_slash_timer = Timer.new()
	_slash_timer.wait_time = 0.07
	_slash_timer.timeout.connect(_advance_slash)
	_host.add_child(_slash_timer)
	for i in 4:
		var frame: Texture2D = _tex_loader.call("res://assets/fx/slash-%d.png" % i)
		if frame != null:
			_slash_frames.append(frame)
	shield = TextureRect.new()
	shield.visible = false
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.z_index = 33
	shield.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shield.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shield.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shield.texture = _tex_loader.call("res://assets/cards/guard.png")
	shield.size = Vector2(46, 46)
	shield.pivot_offset = shield.size * 0.5
	_host.add_child(shield)
	# 防御/增益护盾扩散光环（纯矢量像素风细环，零额外贴图开销）
	_shield_ring = Control.new()
	_shield_ring.visible = false
	_shield_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield_ring.z_index = 31
	_shield_ring.size = Vector2(640, 360)
	_shield_ring.draw.connect(func() -> void:
		if not _shield_ring.visible:
			return
		var t := clampf(_shield_ring_progress, 0.0, 1.0)
		var alpha := (1.0 - t) * 0.90
		var r1 := lerpf(20.0, 62.0, t)
		var r2 := lerpf(12.0, 44.0, t)
		# 半透明能量穹顶填充 + 外圈高亮屏障 + 内圈细金光纹
		_shield_ring.draw_circle(HERO_HIT_POS, r2, Color(_shield_ring_color, alpha * 0.20))
		_shield_ring.draw_arc(HERO_HIT_POS, r1, 0.0, TAU, 32, Color(_shield_ring_color, alpha), 2.8)
		_shield_ring.draw_arc(HERO_HIT_POS, r2, 0.0, TAU, 28, Color(0.92, 0.98, 1.0, alpha * 0.78), 1.5)
	)
	_host.add_child(_shield_ring)
	_sfx_hit = _make_sfx("res://assets/sfx/battle/slash_beast.ogg", -6.0, true)
	_sfx_card = _make_sfx("res://assets/sfx/battle/card_play.wav", -8.0)
	_sfx_shield = _make_sfx("res://assets/sfx/battle/shield_up.wav", -6.0)
	_sfx_block_hit = _make_sfx("res://assets/sfx/battle/block_hit.wav", -5.0)
	_sfx_poison = _make_sfx("res://assets/sfx/battle/poison.wav", -6.0)
	_sfx_buff = _make_sfx("res://assets/sfx/battle/buff_magic.wav", -7.0)
	_sfx_death = _make_sfx("res://assets/sfx/battle/foe_death.wav", -5.0)
	_sfx_multi = _make_sfx("res://assets/sfx/battle/multi_slash.wav", -6.0)
	_execute_shade = ColorRect.new()
	_execute_shade.size = Vector2(640, 360)
	_execute_shade.color = Color.BLACK
	_execute_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_execute_shade.z_index = 41
	_execute_shade.visible = false
	_host.add_child(_execute_shade)
	_execute_cut = Polygon2D.new()
	_execute_cut.polygon = PackedVector2Array([Vector2(-58, 24), Vector2(52, -29), Vector2(57, -25), Vector2(-44, 27)])
	_execute_cut.color = Color(1.0, 0.95, 0.8)
	_execute_cut.z_index = 11
	_execute_cut.visible = false
	_stage.add_child(_execute_cut)
	_execute_number = Label.new()
	_execute_number.add_theme_font_size_override("font_size", 24)
	_execute_number.add_theme_color_override("font_color", Color(1.0, 0.82, 0.43))
	_execute_number.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04))
	_execute_number.add_theme_constant_override("outline_size", 3)
	_execute_number.add_theme_constant_override("line_spacing", 0)
	_execute_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_execute_number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_execute_number.z_index = 15
	_execute_number.visible = false
	_stage.add_child(_execute_number)
	var shader := Shader.new()
	shader.code = WHITE_FLASH_SHADER
	_white_material = ShaderMaterial.new()
	_white_material.shader = shader
	# 预加载 pixelfx MIT 开源像素战斗特效（精灵表切片缓存，避免战斗时卡顿）
	_vfx_spark = _make_pixelfx_sprite("hit-spark", _stage, 14)
	_vfx_crit = _make_pixelfx_sprite("crit-hit", _stage, 14)
	_vfx_parry = _make_pixelfx_sprite("parry", _host, 32)
	_vfx_claw = _make_pixelfx_sprite("claw-swipe", _host, 32)
	_vfx_sword = _make_pixelfx_sprite("sword-slash", _host, 32)
	_vfx_block = _make_pixelfx_sprite("shield-block", _host, 32)
	_vfx_poison = _make_pixelfx_sprite("poisoned", _host, 32)
	_vfx_death = _make_pixelfx_sprite("disintegrate", _stage, 16)
	# 我方受击红闪暗角（中心透明、边缘柔红，画面中央受击时瞬闪）
	var hurt_grad := Gradient.new()
	hurt_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	hurt_grad.colors = PackedColorArray([
		Color(0.85, 0.12, 0.14, 0.0),
		Color(0.85, 0.12, 0.14, 0.16),
		Color(0.75, 0.06, 0.08, 0.58),
	])
	var hurt_tex := GradientTexture2D.new()
	hurt_tex.gradient = hurt_grad
	hurt_tex.fill = GradientTexture2D.FILL_RADIAL
	hurt_tex.fill_from = Vector2(0.5, 0.5)
	hurt_tex.fill_to = Vector2(1.0, 0.5)
	_hero_hurt_flash = TextureRect.new()
	_hero_hurt_flash.texture = hurt_tex
	_hero_hurt_flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_hurt_flash.size = Vector2(640, 360)
	_hero_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero_hurt_flash.z_index = 35
	_hero_hurt_flash.visible = false
	_host.add_child(_hero_hurt_flash)
	_float_layer = Control.new()
	_float_layer.size = Vector2(640, 360)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_float_layer.z_index = 36
	_host.add_child(_float_layer)


func _make_sfx(path: String, volume_db: float, preload_now := false) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.volume_db = volume_db
	player.set_meta("sfx_path", path)
	if preload_now and ResourceLoader.exists(path):
		player.stream = load(path) as AudioStream
	_host.add_child(player)
	return player


func _play_sfx(player: AudioStreamPlayer, pitch := 1.0) -> void:
	if player == null:
		return
	if player.stream == null:
		var path := str(player.get_meta("sfx_path", ""))
		if path != "" and ResourceLoader.exists(path):
			player.stream = load(path) as AudioStream
	if player.stream != null:
		player.pitch_scale = pitch
		player.play()


func play_card_sfx(kind := "card") -> void:
	if kind == "buff":
		_play_sfx(_sfx_buff, 1.08)
	elif kind == "shield":
		_play_sfx(_sfx_shield, 1.0)
	else:
		_play_sfx(_sfx_card, randf_range(0.96, 1.06))


func _make_pixelfx_sprite(id: String, parent: Node, z: int) -> AnimatedSprite2D:
	var sprite := AnimatedSprite2D.new()
	sprite.visible = false
	sprite.z_index = z
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.set_meta("vfx_id", id)
	sprite.animation_finished.connect(func() -> void: sprite.visible = false)
	parent.add_child(sprite)
	return sprite


func _ensure_pixelfx_loaded(sprite: AnimatedSprite2D, id: String) -> void:
	if sprite.sprite_frames != null:
		return
	var json_path := "res://assets/vfx/%s.json" % id
	var tex_path := "res://assets/vfx/%s.png" % id
	if ResourceLoader.exists(tex_path) and FileAccess.file_exists(json_path):
		var sheet := _tex_loader.call(tex_path) as Texture2D
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(json_path))
		if sheet != null and parsed is Dictionary:
			var meta: Dictionary = parsed.get("meta", {}).get("pixelfx", {})
			var fps := float(meta.get("fps", 30.0))
			var frames_list: Array = parsed.get("frames", [])
			var sf := SpriteFrames.new()
			sf.add_animation("play")
			sf.set_animation_loop("play", false)
			sf.set_animation_speed("play", fps)
			for entry in frames_list:
				var f: Dictionary = entry.get("frame", {})
				var atlas := AtlasTexture.new()
				atlas.atlas = sheet
				atlas.region = Rect2(float(f.get("x", 0)), float(f.get("y", 0)), float(f.get("w", 0)), float(f.get("h", 0)))
				sf.add_frame("play", atlas)
			sprite.sprite_frames = sf
			var fsize: Array = meta.get("frameSize", [0, 0])
			var pivot: Array = meta.get("pivot", [0, 0])
			if fsize.size() >= 2 and pivot.size() >= 2:
				_vfx_pivots[id] = Vector2(float(fsize[0]) * 0.5 - float(pivot[0]), float(fsize[1]) * 0.5 - float(pivot[1]))


func _play_pixelfx(sprite: AnimatedSprite2D, id: String, at: Vector2, scale_val := 1.0, tint := Color.WHITE) -> void:
	if sprite == null:
		return
	_ensure_pixelfx_loaded(sprite, id)
	if sprite.sprite_frames == null or not sprite.sprite_frames.has_animation("play"):
		return
	var offset: Vector2 = _vfx_pivots.get(id, Vector2.ZERO)
	sprite.position = at + offset * scale_val
	sprite.scale = Vector2.ONE * scale_val
	sprite.modulate = tint
	sprite.visible = true
	sprite.frame = 0
	sprite.play("play")


func stop_all() -> void:
	_execute_serial += 1
	_multi_serial += 1
	_restore_execute()
	if _slash_timer != null:
		_slash_timer.stop()
	if slash != null:
		slash.visible = false
		slash.scale = Vector2.ONE
		slash.pivot_offset = Vector2.ZERO
	if _slash_timer != null:
		_slash_timer.wait_time = 0.07
	if _shield_tween != null and _shield_tween.is_valid():
		_shield_tween.kill()
	if _shield_ring_tween != null and _shield_ring_tween.is_valid():
		_shield_ring_tween.kill()
	if _shield_ring != null:
		_shield_ring.visible = false
	if shield != null:
		shield.visible = false
		shield.scale = Vector2.ONE
	if _bar != null:
		_bar.modulate = Color.WHITE
	if _foe_panel != null:
		_foe_panel.modulate = Color.WHITE
	if _sfx_hit != null:
		_sfx_hit.stop()
	if _normal_hit_tween != null and _normal_hit_tween.is_valid():
		_normal_hit_tween.kill()
	if _hero_flash_tween != null and _hero_flash_tween.is_valid():
		_hero_flash_tween.kill()
	if _hero_hurt_flash != null:
		_hero_hurt_flash.visible = false
		_hero_hurt_flash.modulate.a = 1.0
	if _host != null:
		_host.offset = Vector2.ZERO
	if _float_layer != null:
		for child in _float_layer.get_children():
			child.queue_free()
	_float_recent.clear()
	for vfx in [_vfx_spark, _vfx_crit, _vfx_parry, _vfx_claw, _vfx_sword, _vfx_block, _vfx_poison, _vfx_death]:
		if vfx != null:
			vfx.stop()
			vfx.visible = false


func set_target(target: Control) -> void:
	_foe_panel = target


func play(kind: String) -> void:
	if kind == "strike":
		start_slash()
	elif kind == "guard":
		start_shield(true)
	elif kind == "buff":
		start_shield(false)


func start_slash() -> void:
	if _slash_frames.is_empty():
		return
	_slash_i = 0
	slash.texture = _slash_frames[0]
	slash.modulate = Color.WHITE
	slash.position = _foe_panel.position + Vector2((_foe_panel.size.x - slash.size.x) * 0.5, 40)
	slash.visible = true
	_slash_timer.start()
	if _sfx_hit != null and _sfx_hit.stream != null:
		_sfx_hit.play()
	var target := _foe_panel
	var hit_center := target.position + Vector2(target.size.x * 0.5, 62)
	_play_pixelfx(_vfx_spark, "hit-spark", hit_center, 0.85, Color(1.0, 0.96, 0.85))
	# 轻度打击感：微幅受击亮闪 + 弹性轻颤，不影响原节奏
	target.modulate = Color(1.42, 1.18, 1.06)
	if _normal_hit_tween != null and _normal_hit_tween.is_valid():
		_normal_hit_tween.kill()
	var base_x := target.position.x
	_normal_hit_tween = _host.create_tween()
	_normal_hit_tween.tween_property(target, "position:x", base_x + 3.0, 0.03)
	_normal_hit_tween.tween_property(target, "position:x", base_x - 2.0, 0.04)
	_normal_hit_tween.tween_property(target, "position:x", base_x, 0.04)
	_normal_hit_tween.parallel().tween_property(target, "modulate", Color.WHITE, 0.08)


func start_shield(is_guard := true) -> void:
	var bar_center := _bar.position + _bar.size * 0.5
	var center := HERO_HIT_POS
	if is_guard:
		_play_sfx(_sfx_shield, randf_range(0.95, 1.05))
		# 360° 完整对称冰蓝星芒光爆 + 能量穹顶双环 + 像素盾牌徽章弹出
		_play_pixelfx(_vfx_parry, "parry", center, 1.65, Color(0.55, 0.90, 1.0, 1.0))
		_shield_ring_color = Color(0.48, 0.86, 1.0)
		_bar.modulate = Color(0.66, 0.92, 1.25)
	else:
		_play_pixelfx(_vfx_parry, "parry", center, 1.18, Color(1.0, 0.90, 0.52, 0.98))
		_shield_ring_color = Color(1.0, 0.86, 0.44)
		_bar.modulate = Color(1.18, 1.06, 0.72)

	# 中央扩散护盾/增益光环
	if _shield_ring != null:
		if _shield_ring_tween != null and _shield_ring_tween.is_valid():
			_shield_ring_tween.kill()
		_shield_ring_progress = 0.0
		_shield_ring.visible = true
		_shield_ring.queue_redraw()
		_shield_ring_tween = _host.create_tween()
		_shield_ring_tween.tween_method(func(v: float) -> void:
			_shield_ring_progress = v
			_shield_ring.queue_redraw()
		, 0.0, 1.0, 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_shield_ring_tween.tween_callback(func() -> void:
			_shield_ring.visible = false
		)

	# 中央像素盾徽弹出展开 + 柔和上浮淡出（仅防御牌展示盾牌图标）
	if _shield_tween != null and _shield_tween.is_valid():
		_shield_tween.kill()
	_shield_tween = _host.create_tween()
	if is_guard and shield != null and shield.texture != null:
		shield.position = center - shield.pivot_offset + Vector2(0, 6)
		shield.scale = Vector2(0.45, 0.45)
		shield.modulate = Color(0.86, 0.96, 1.0, 0.0)
		shield.visible = true
		_shield_tween.tween_property(shield, "modulate:a", 0.96, 0.06)
		_shield_tween.parallel().tween_property(shield, "scale", Vector2(1.18, 1.18), 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_shield_tween.parallel().tween_property(shield, "position:y", center.y - shield.pivot_offset.y - 8.0, 0.12)
		_shield_tween.tween_property(shield, "scale", Vector2(1.0, 1.0), 0.05)
		_shield_tween.tween_property(shield, "modulate:a", 0.0, 0.14)
		_shield_tween.parallel().tween_property(_bar, "modulate", Color.WHITE, 0.16)
		_shield_tween.tween_callback(func() -> void:
			shield.visible = false
			shield.scale = Vector2.ONE
			_bar.modulate = Color.WHITE
		)
	else:
		_shield_tween.tween_property(_bar, "modulate", Color.WHITE, 0.28)


func play_execute(art: TextureRect, impact: Callable, finished: Callable) -> void:
	_execute_serial += 1
	_restore_execute()
	_execute_art = art
	_execute_saved = {
		"scale": art.scale, "pivot": art.pivot_offset, "z": _stage.z_index,
		"position": art.position, "modulate": art.modulate, "material": art.material,
	}
	art.pivot_offset = art.size * Vector2(0.5, 0.9)
	_stage.z_index = 42
	for child in _stage.get_children():
		if child != _foe_panel and child != slash and child is Control and child != _execute_number:
			_execute_peers.append({"node": child, "modulate": child.modulate})
			child.modulate = Color(0.42, 0.42, 0.42)
	_execute_shade.modulate.a = 0.0
	_execute_shade.visible = true
	_white_material.set_shader_parameter("flash_amount", 0.0)
	art.material = _white_material
	_execute_tween = _host.create_tween()
	_execute_tween.set_parallel(true)
	_execute_tween.tween_property(art, "scale", art.scale * 1.075, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_execute_tween.tween_property(_execute_shade, "modulate:a", 0.38, 0.14)
	_execute_tween.chain().tween_callback(_execute_impact.bind(impact, finished, _execute_serial))
	# 若本帧刚经历大 delta（如进战首帧资源加载），延后至下一干净帧再步进，防止蓄力演出被首帧一举吞掉
	if _host.get_process_delta_time() > 0.05:
		_execute_tween.pause()
		var tw_ref := _execute_tween
		_host.get_tree().process_frame.connect(func() -> void:
			if tw_ref != null and tw_ref.is_valid():
				tw_ref.play()
		, CONNECT_ONE_SHOT)


func _execute_impact(impact: Callable, finished: Callable, serial: int) -> void:
	var result: Dictionary = impact.call()
	var center := _foe_panel.position + _execute_art.position + _execute_art.size * 0.5
	_slash_timer.stop()
	_slash_i = 0
	slash.pivot_offset = slash.size * 0.5
	slash.scale = Vector2(1.5, 1.5)
	slash.position = center - slash.size * 0.5
	slash.modulate = Color.WHITE
	if not _slash_frames.is_empty():
		slash.texture = _slash_frames[0]
		slash.visible = true
	_execute_cut.position = center
	_execute_cut.modulate.a = 1.0
	_execute_cut.visible = true
	_white_material.set_shader_parameter("flash_amount", 1.0)
	_sfx_hit.play()
	# 仅停住这次命中的刀光与敌人，不暂停整个场景或修改全局时间倍率。
	var tree := _host.get_tree()
	for i in EXECUTE_HIT_FRAMES:
		await tree.process_frame
		if serial != _execute_serial:
			return
	_slash_timer.wait_time = 0.045
	if not _slash_frames.is_empty():
		_slash_timer.start()
	_play_pixelfx(_vfx_crit, "crit-hit", center, 0.78, Color(1.0, 0.95, 0.80))
	_execute_number.text = str(result["damage"])
	if int(result["blocked"]) > 0:
		_execute_number.text += "\n格挡 %d" % int(result["blocked"])
	if bool(result["killed"]):
		_execute_number.text += "\n击破"
	_execute_number.position = center + Vector2(-70, -46)
	_execute_number.size = Vector2(140, 60)
	_execute_number.pivot_offset = _execute_number.size * 0.5
	_execute_number.scale = Vector2(0.50, 0.50)
	_execute_number.modulate = Color.WHITE
	_execute_number.visible = true
	var rest: Vector2 = _execute_saved["position"]
	_shake_tween = _host.create_tween()
	for offset in [Vector2(4, -1), Vector2(-3, 1), Vector2(2, 0), Vector2(-2, 0), Vector2(1, 0), Vector2.ZERO]:
		_shake_tween.tween_property(_execute_art, "position", rest + offset, 0.035)
	_execute_tween = _host.create_tween()
	_execute_tween.set_parallel(true)
	_execute_tween.tween_method(func(amount: float): _white_material.set_shader_parameter("flash_amount", amount), 1.0, 0.0, 0.08)
	_execute_tween.tween_property(_execute_cut, "modulate:a", 0.0, 0.14)
	# 斩杀大数字：158% 过冲回弹 + 顺斜斩方向微微右上弹射，分量十足
	var num_tw := _host.create_tween()
	num_tw.tween_property(_execute_number, "scale", Vector2(1.58, 1.58), 0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	num_tw.tween_property(_execute_number, "scale", Vector2.ONE, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_execute_tween.tween_property(_execute_number, "position", _execute_number.position + Vector2(10, -24), 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_execute_tween.chain().tween_interval(0.08)
	_execute_tween.chain().tween_property(_execute_art, "scale", _execute_saved["scale"], 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_execute_tween.parallel().tween_property(_execute_shade, "modulate:a", 0.0, 0.28)
	_execute_tween.parallel().tween_property(_execute_number, "modulate:a", 0.0, 0.28)
	if bool(result["killed"]):
		_execute_tween.parallel().tween_property(_execute_art, "modulate:a", 0.0, 0.2)
	_execute_tween.chain().tween_callback(func():
		_restore_execute()
		finished.call()
	)


func _restore_execute() -> void:
	if _execute_tween != null and _execute_tween.is_valid():
		_execute_tween.kill()
	if _shake_tween != null and _shake_tween.is_valid():
		_shake_tween.kill()
	if not _execute_saved.is_empty():
		_stage.z_index = int(_execute_saved["z"])
		if is_instance_valid(_execute_art):
			_execute_art.scale = _execute_saved["scale"]
			_execute_art.pivot_offset = _execute_saved["pivot"]
			_execute_art.position = _execute_saved["position"]
			_execute_art.modulate = _execute_saved["modulate"]
			_execute_art.material = _execute_saved["material"]
		_execute_saved.clear()
	for peer in _execute_peers:
		if is_instance_valid(peer["node"]):
			peer["node"].modulate = peer["modulate"]
	_execute_peers.clear()
	for effect in [_execute_shade, _execute_cut, _execute_number]:
		if effect != null:
			effect.visible = false
	_execute_art = null
	if slash != null:
		slash.visible = false
		slash.scale = Vector2.ONE
		slash.pivot_offset = Vector2.ZERO
	if _slash_timer != null:
		_slash_timer.stop()
		_slash_timer.wait_time = 0.07


func shatter_pip(host: CanvasLayer, pip: Control) -> void:
	# 从 AP 排里摘出来的珠子放大淡出，再撒四片碎屑。
	var origin := pip.global_position
	pip.z_index = 6
	var tween := host.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pip, "scale", Vector2(1.4, 1.4), 0.16)
	tween.tween_property(pip, "modulate:a", 0.0, 0.16)
	tween.chain().tween_callback(pip.queue_free)
	for i in 4:
		var bit := ColorRect.new()
		bit.color = Color(0.55, 0.78, 1.0)
		bit.size = Vector2(4, 3)
		bit.position = origin + Vector2(5, 5)
		bit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bit.z_index = 6
		host.add_child(bit)
		var dir := Vector2.from_angle(float(i) * TAU / 4.0) * 16.0
		var shard := host.create_tween()
		shard.set_parallel(true)
		shard.tween_property(bit, "position", bit.position + dir, 0.18)
		shard.tween_property(bit, "modulate:a", 0.0, 0.18)
		shard.chain().tween_callback(bit.queue_free)


func _advance_slash() -> void:
	_slash_i += 1
	if _slash_i >= _slash_frames.size():
		_slash_timer.stop()
		slash.visible = false
		return
	slash.texture = _slash_frames[_slash_i]


## 通用飘字（升级版打击感：字号分级 + 138%~162% 过冲回弹 + 顺打击方向斜抛 + 并发防重叠）。
func spawn_float_text(
	at: Vector2,
	text: String,
	color: Color,
	font_size := 15,
	impact_dir := Vector2.ZERO,
	amount := 0,
	is_heavy := false
) -> void:
	if _float_layer == null or text == "":
		return
	# 1. 字号 = 分量（伤害值分级，拉开普攻与重击/暴击的视觉差距）
	var final_size := _calc_damage_font_size(amount, font_size, is_heavy)
	var heavy := is_heavy or amount >= 10 or final_size >= 20
	# 2. 散开防重叠（同区域 0.45s 内并发跳字按扇形槽位自动错开）
	var spread := _pick_float_spread(at)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", final_size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.04, 0.96))
	lbl.add_theme_constant_override("outline_size", 4 if heavy else 3)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.size = Vector2(112, 32)
	var start_pos := at + spread - lbl.size * 0.5
	lbl.position = start_pos
	lbl.pivot_offset = lbl.size * 0.5
	lbl.scale = Vector2(0.48, 0.48)
	_float_layer.add_child(lbl)

	# 3. 顺打击方向斜抛 + 4. 138%~162% 过冲回弹
	var dir := impact_dir.normalized() if impact_dir.length_squared() > 0.01 else Vector2(0.0, -1.0)
	var kick_dist := 18.0 if heavy else 13.0
	var kick_pos := start_pos + Vector2(dir.x * kick_dist, minf(dir.y * kick_dist, -8.0))
	var settle_pos := kick_pos + Vector2(dir.x * 7.0, -18.0)
	var peak_scale := Vector2(1.62, 1.62) if heavy else Vector2(1.38, 1.38)

	var tw := _host.create_tween()
	tw.tween_property(lbl, "scale", peak_scale, 0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "position", kick_pos, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "scale", Vector2(1.04, 1.04) if heavy else Vector2.ONE, 0.085).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "position", settle_pos, 0.40).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.32).set_delay(0.14)
	tw.tween_callback(lbl.queue_free)


func _calc_damage_font_size(amount: int, fallback: int, is_heavy: bool) -> int:
	if amount <= 0:
		return maxi(fallback, 20) if is_heavy else fallback
	if is_heavy or amount >= 18:
		return 23
	if amount >= 12:
		return 20
	if amount >= 7:
		return 18
	return 15


func _pick_float_spread(at: Vector2) -> Vector2:
	var now := Time.get_ticks_msec()
	var kept: Array[Dictionary] = []
	var near_count := 0
	for rec in _float_recent:
		if now - int(rec["t"]) <= 450:
			kept.append(rec)
			if (rec["pos"] as Vector2).distance_to(at) < 42.0:
				near_count += 1
	_float_recent = kept
	_float_recent.append({"pos": at, "t": now})
	return FLOAT_SPREAD_OFFSETS[near_count % FLOAT_SPREAD_OFFSETS.size()]


## 缓存像素呼吸描边材质（暖金瞄准锁定 / 毒绿异常状态，零每帧分配）。
func get_target_outline_mat() -> ShaderMaterial:
	if _target_outline_mat == null:
		_target_outline_mat = ShaderMaterial.new()
		_target_outline_mat.shader = OUTLINE_SHADER
		_target_outline_mat.set_shader_parameter("outline_color", Color(1.0, 0.88, 0.44, 0.96))
		_target_outline_mat.set_shader_parameter("outline_px", 1.0)
		_target_outline_mat.set_shader_parameter("pulse_speed", 6.0)
		_target_outline_mat.set_shader_parameter("pulse_min", 0.52)
		_target_outline_mat.set_shader_parameter("inner_tint", 0.10)
	return _target_outline_mat


func get_poison_outline_mat() -> ShaderMaterial:
	if _poison_outline_mat == null:
		_poison_outline_mat = ShaderMaterial.new()
		_poison_outline_mat.shader = OUTLINE_SHADER
		_poison_outline_mat.set_shader_parameter("outline_color", Color(0.42, 0.94, 0.44, 0.88))
		_poison_outline_mat.set_shader_parameter("outline_px", 1.0)
		_poison_outline_mat.set_shader_parameter("pulse_speed", 3.6)
		_poison_outline_mat.set_shader_parameter("pulse_min", 0.38)
		_poison_outline_mat.set_shader_parameter("inner_tint", 0.06)
	return _poison_outline_mat


## 消耗牌像素灼烧溶解演出：卡片从底部向上燃起双层像素焰边并化作余烬消散进消耗堆。
func play_card_burn(card_clone: Control, global_pos: Vector2) -> void:
	if _float_layer == null or card_clone == null:
		return
	var mat := ShaderMaterial.new()
	mat.shader = BURN_SHADER
	mat.set_shader_parameter("dissolve", 0.0)
	mat.set_shader_parameter("pixel_grid", 26.0)
	card_clone.position = global_pos
	card_clone.pivot_offset = card_clone.size * 0.5
	card_clone.z_index = 36
	card_clone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_clone.material = mat
	_apply_parent_mat_recursive(card_clone)
	_float_layer.add_child(card_clone)
	var center := global_pos + card_clone.size * 0.5
	_play_pixelfx(_vfx_parry, "parry", center, 0.95, Color(1.0, 0.62, 0.24, 0.95))
	var tw := _host.create_tween()
	tw.set_parallel(true)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("dissolve", v), 0.0, 1.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(card_clone, "position:y", global_pos.y - 26.0, 0.42).set_ease(Tween.EASE_OUT)
	tw.tween_property(card_clone, "scale", Vector2(1.08, 1.08), 0.14)
	tw.chain().tween_callback(card_clone.queue_free)


func _apply_parent_mat_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is CanvasItem:
			(child as CanvasItem).use_parent_material = true
		_apply_parent_mat_recursive(child)


## 敌人前扑出手动画：蓄力微收 → 向前下探并触发 on_impact → 回弹原位。
func play_foe_lunge(art: TextureRect, on_impact: Callable) -> void:
	if art == null or not is_instance_valid(art):
		if on_impact.is_valid():
			on_impact.call()
		return
	var orig_pos := art.position
	var orig_scale := art.scale
	art.pivot_offset = art.size * 0.5
	var tw := _host.create_tween()
	tw.tween_property(art, "position:y", orig_pos.y - 4.0, 0.03).set_ease(Tween.EASE_OUT)
	tw.tween_property(art, "position:y", orig_pos.y + 12.0, 0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(art, "scale", orig_scale * 1.10, 0.04)
	tw.tween_callback(func() -> void:
		if on_impact.is_valid():
			on_impact.call()
	)
	tw.tween_property(art, "position", orig_pos, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(art, "scale", orig_scale, 0.16)


## 多段剑击演出（如宫廷剑术 4 段连斩）：按段数逐次斩出交错角度刀光、像素火花与错落飘字。
func play_multi_slash(panel: Control, art: TextureRect, hits: Array, on_done: Callable) -> void:
	_multi_serial += 1
	var serial := _multi_serial
	if panel == null or hits.is_empty():
		if on_done.is_valid():
			on_done.call()
		return
	var base_x := panel.position.x
	var center := panel.position + Vector2(panel.size.x * 0.5, 58)
	var angles: Array[float] = [-0.46, 0.38, -0.26, 0.52]
	var offsets: Array[Vector2] = [Vector2(-14, -10), Vector2(14, -4), Vector2(-10, 8), Vector2(12, -12)]
	var tree := _host.get_tree()
	for i in hits.size():
		if serial != _multi_serial or not is_instance_valid(panel):
			return
		var h: Dictionary = hits[i]
		var hit_pos := center + offsets[i % offsets.size()]
		var ang: float = angles[i % angles.size()]
		_spawn_quick_slash(hit_pos, ang, i % 2 == 1)
		_play_pixelfx(_vfx_spark, "hit-spark", hit_pos, 0.72 if i < hits.size() - 1 else 0.92, Color(1.0, 0.96, 0.84))
		_play_sfx(_sfx_multi, 0.98 + float(i) * 0.09)
		var dmg := int(h.get("damage", 0))
		var blk := int(h.get("blocked", 0))
		var text_pos := hit_pos + Vector2((-14 if i % 2 == 0 else 14), -16)
		var slash_dir := Vector2(0.85 if i % 2 == 0 else -0.75, -0.55)
		if dmg > 0:
			var col := Color(1.0, 0.88, 0.48) if (i == 0 and dmg > 2) else Color(1.0, 0.95, 0.84)
			var fsize := 17 if (i == 0 and dmg > 2) else 14
			spawn_float_text(text_pos, "-%d" % dmg, col, fsize, slash_dir, dmg, i == 0 and dmg >= 8)
		elif blk > 0:
			spawn_float_text(text_pos, "挡 %d" % blk, Color(0.65, 0.88, 1.0), 12, slash_dir)
		panel.modulate = Color(1.45, 1.24, 1.12)
		var nudge := 3.0 if i % 2 == 0 else -3.0
		var tw := _host.create_tween()
		tw.tween_property(panel, "position:x", base_x + nudge, 0.025)
		tw.tween_property(panel, "position:x", base_x, 0.055)
		tw.parallel().tween_property(panel, "modulate", Color.WHITE, 0.07)
		if bool(h.get("killed", false)):
			play_foe_death(panel, art)
		if i < hits.size() - 1:
			await tree.create_timer(0.11).timeout
	if serial != _multi_serial:
		return
	await tree.create_timer(0.12).timeout
	if serial == _multi_serial and on_done.is_valid():
		on_done.call()


func _spawn_quick_slash(center: Vector2, rot_rad: float, flip_h: bool) -> void:
	# 独立短促倾斜刀光节点：支持多段快速叠放，互不打断
	var s := TextureRect.new()
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.z_index = 13
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.size = Vector2(88, 56)
	s.pivot_offset = s.size * 0.5
	s.position = center - s.pivot_offset
	s.rotation = rot_rad
	s.flip_h = flip_h
	s.modulate = Color(1.0, 0.96, 0.84, 1.0)
	if not _slash_frames.is_empty():
		s.texture = _slash_frames[0]
	_stage.add_child(s)
	var tw := _host.create_tween()
	for fi in range(1, _slash_frames.size()):
		tw.tween_interval(0.032)
		tw.tween_callback(func() -> void:
			if is_instance_valid(s):
				s.texture = _slash_frames[fi]
		)
	tw.tween_property(s, "modulate:a", 0.0, 0.06)
	tw.tween_callback(s.queue_free)


## 画面中央我方受击反馈（共享血量视角：敌方攻击命中画面正中）。
func play_hero_hit(is_alley: bool, hp_damage: int, blocked: int, parry_reduced := 0, sword_intent := 0) -> void:
	if parry_reduced > 0:
		_play_pixelfx(_vfx_parry, "parry", HERO_HIT_POS + Vector2(-18, -14), 0.72, Color(0.95, 0.88, 0.62, 0.95))
		spawn_float_text(HERO_HIT_POS + Vector2(-42, -26), "招架 -%d" % parry_reduced, Color(0.96, 0.86, 0.52), 13)
		if sword_intent > 0:
			spawn_float_text(HERO_HIT_POS + Vector2(44, -26), "剑意 %d" % sword_intent, Color(0.74, 0.92, 1.0), 12)
	if hp_damage > 0:
		_play_sfx(_sfx_hit, randf_range(0.94, 1.06))
		if is_alley:
			_play_pixelfx(_vfx_sword, "sword-slash", HERO_HIT_POS, 1.35, Color(1.0, 0.88, 0.84))
		else:
			_play_pixelfx(_vfx_claw, "claw-swipe", HERO_HIT_POS, 1.35, Color(1.0, 0.72, 0.78))
		spawn_float_text(HERO_HIT_POS + Vector2(0, -10), "-%d" % hp_damage, Color(1.0, 0.42, 0.38), 22, Vector2(-0.65, -0.45), hp_damage, hp_damage >= 10)
		if blocked > 0:
			spawn_float_text(HERO_HIT_POS + Vector2(36, 12), "挡 %d" % blocked, Color(0.62, 0.88, 1.0), 12, Vector2(0.5, -0.5))
		_trigger_hero_hurt_screen()
	elif blocked > 0:
		_play_sfx(_sfx_block_hit, randf_range(0.96, 1.06))
		_play_pixelfx(_vfx_block, "shield-block", HERO_HIT_POS, 1.15, Color(0.75, 0.93, 1.0))
		spawn_float_text(HERO_HIT_POS + Vector2(0, -8), "格挡 %d" % blocked, Color(0.62, 0.88, 1.0), 17, Vector2(0.0, -1.0))
	else:
		_play_sfx(_sfx_block_hit, 1.12)
		spawn_float_text(HERO_HIT_POS + Vector2(0, -8), "0", Color(0.82, 0.85, 0.88), 15)


func _trigger_hero_hurt_screen() -> void:
	if _hero_flash_tween != null and _hero_flash_tween.is_valid():
		_hero_flash_tween.kill()
	if _hero_hurt_flash != null:
		_hero_hurt_flash.visible = true
		_hero_hurt_flash.modulate.a = 0.92
	_hero_flash_tween = _host.create_tween()
	_hero_flash_tween.tween_property(_host, "offset", Vector2(5, 3), 0.03)
	_hero_flash_tween.tween_property(_host, "offset", Vector2(-4, -2), 0.04)
	_hero_flash_tween.tween_property(_host, "offset", Vector2(2, 1), 0.03)
	_hero_flash_tween.tween_property(_host, "offset", Vector2.ZERO, 0.04)
	if _hero_hurt_flash != null:
		_hero_flash_tween.parallel().tween_property(_hero_hurt_flash, "modulate:a", 0.0, 0.24)
		_hero_flash_tween.tween_callback(func() -> void: _hero_hurt_flash.visible = false)


## 画面中央我方中毒反馈。
func play_hero_poison(amount: int) -> void:
	_play_sfx(_sfx_poison, randf_range(0.95, 1.05))
	_play_pixelfx(_vfx_poison, "poisoned", HERO_HIT_POS, 1.25, Color(0.76, 1.0, 0.68))
	spawn_float_text(HERO_HIT_POS + Vector2(0, -8), "中毒 +%d" % amount, Color(0.62, 0.96, 0.52), 16)


## 敌人自身护甲 / 强化反馈。
func play_foe_buff(panel: Control, is_block: bool, amount: int) -> void:
	if panel == null:
		return
	var center := panel.position + Vector2(panel.size.x * 0.5, 58)
	if is_block:
		_play_sfx(_sfx_shield, 1.05)
		_play_pixelfx(_vfx_parry, "parry", center, 0.72, Color(0.72, 0.90, 1.0))
		spawn_float_text(center + Vector2(0, -20), "+%d" % amount, Color(0.62, 0.88, 1.0), 14)
	else:
		_play_sfx(_sfx_buff, 1.0)
		spawn_float_text(center + Vector2(0, -20), "力量 +%d" % amount, Color(1.0, 0.82, 0.48), 13)


## 敌人击杀退场：瞬白闪 + pixelfx disintegrate 像素瓦解消散 + 角色淡出。
func play_foe_death(panel: Control, art: TextureRect) -> void:
	if panel == null or art == null:
		return
	_play_sfx(_sfx_death, randf_range(0.95, 1.05))
	var center := panel.position + Vector2(panel.size.x * 0.5, 58)
	_play_pixelfx(_vfx_death, "disintegrate", center, 1.15, Color(0.95, 0.92, 0.88))
	art.material = _white_material
	_white_material.set_shader_parameter("flash_amount", 0.85)
	var tw := _host.create_tween()
	tw.tween_property(art, "modulate:a", 0.0, 0.28).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(art, "position:y", art.position.y + 6.0, 0.28)
	tw.tween_callback(func() -> void:
		art.material = null
		_white_material.set_shader_parameter("flash_amount", 0.0)
	)
	if _slash_i == _slash_frames.size() - 1:
		slash.modulate = Color(1, 1, 1, 0.55)
