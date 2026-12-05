extends SceneTree

var _failed := false
var _capture_dir := ""


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=")
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _capture(name: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	var path := _capture_dir.path_join(name + ".png")
	var error := root.get_texture().get_image().save_png(path)
	_check(error == OK, "无法保存验收截图：%s" % path)


func _check_roster_layout(battle: CanvasLayer) -> void:
	var original: Dictionary = battle._state.duplicate(true)
	var member: Dictionary = original["party"][0]
	# 只在视图中扩成四行，不新增游戏角色或改变出战名单。
	for count in [1, 2, 4]:
		var data := original.duplicate(true)
		var team: Array = []
		for i in count:
			team.append(member.duplicate(true))
		data["party"] = team
		battle._refresh(data)
		await process_frame
		_check(battle._party_root.get_child_count() == count, "角色栏显示了空位或丢失成员")
		var previous := Rect2()
		for row in battle._party_root.get_children():
			var rect: Rect2 = row.get_global_rect()
			_check(not rect.intersects(battle._bar.get_global_rect()), "四人角色栏盖住了共享生命")
			_check(not rect.intersects(battle.HAND_RECT), "角色栏盖住了手牌")
			_check(previous.size == Vector2.ZERO or not previous.intersects(rect), "角色栏成员互相重叠")
			previous = rect
			var frame: Control = row.get_meta("frame")
			_check(frame != null and frame.visible and frame.size == Vector2(44, 44), "角色框未正确构建")
	battle._refresh(original)
	await process_frame
	var frame: Control = battle._party_root.get_child(0).get_meta("frame")
	var idle := frame.modulate
	var button: Control = battle._active_buttons[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = button.get_global_rect().get_center()
	battle._input(click)
	_check(battle._selected_uid == battle.SKILL_UID and frame.modulate != idle, "点击主动技没有选中或点亮角色框")
	battle._cancel_selection()
	_check(frame.modulate == idle, "取消技能后角色框未恢复")
	var wash: GradientTexture2D = battle._hand_backing.texture
	var image := wash.get_image()
	var middle := Vector2i(image.get_size()) / 2
	_check(image.get_pixelv(middle).a >= 0.45 and image.get_pixelv(middle).a <= 0.75, "手牌底不是半透明灰雾")
	_check(image.get_pixel(0, middle.y).a < 0.01 and image.get_pixel(middle.x, 0).a < 0.01, "手牌灰雾边缘没有渐隐")


func _run() -> void:
	create_timer(25).timeout.connect(func():
		push_error("地图战斗回归超时")
		quit(1)
	)
	set_meta("forest_from_link", true)
	var scene: PackedScene = load("res://scenes/forest.tscn")
	var forest := scene.instantiate()
	root.add_child(forest)
	await create_timer(0.45).timeout
	var hound_entry: Dictionary = forest._hounds[1]
	var hound_node: Node3D = hound_entry["node"]
	# 验证直接碰撞/接近普通巡逻魔物即可自动触发战斗（无需手工调 _enter_battle）
	forest._kaz.position = hound_node.position + Vector3(0.4, 0.0, 0.4)
	await create_timer(0.6).timeout
	_check(forest._battle.visible and forest._in_battle, "2.5D 森林碰撞魔物未自动触发战斗")
	_check(not forest._kaz.visible and not forest._hud_layer.visible, "2.5D 森林探索人物／HUD 未隐藏")
	for other in forest._hounds:
		_check(not (other["node"] as Node3D).visible, "2.5D 森林地图敌人仍显示")
	_check((forest._battle.get_child(0) as ColorRect).color.a < 0.2, "战斗层遮住了 2.5D 森林背景")
	_check(forest._battle._party_root.get_child_count() == 1, "空角色位仍占据布局")
	await _check_roster_layout(forest._battle)
	await _capture("battle-map-forest")
	forest._battle._flee_fight()
	_check(not forest._in_battle and forest._kaz.visible and forest._hud_layer.visible, "2.5D 森林撤退未恢复探索")
	_check(hound_node.visible, "2.5D 森林撤退未恢复原巡逻魔物可见性")
	# 验证靠近头目犬触发原版头目对话演出，确认后吼叫震屏进入战斗
	forest._battle_cooldown = 0.0
	forest._leader_hold = false
	var leader_node: Node3D = forest._hounds[0]["node"]
	forest._kaz.position = leader_node.position + Vector3(0.0, 0.0, 1.5)
	await create_timer(0.15).timeout
	_check(forest._talk_open and forest._scripted, "靠近头目犬未触发原版遇敌台词演出")
	forest._advance_talk()
	await create_timer(0.75).timeout
	_check(forest._battle.visible and forest._in_battle, "头目吼叫演出后未切入战斗")
	forest._battle._flee_fight()
	# 验证未满 3 杀走到西口触发倒退三步 + 原版拦路台词
	forest._battle_cooldown = 0.0
	forest._exit_armed = true
	forest._kaz.position = forest._snap_ground(-17.4, 1.0)
	await create_timer(0.95).timeout
	_check(forest._talk_open and forest._kaz.position.x > -16.0, "未清完魔物走到西口未触发倒退拦路演出")
	forest._advance_talk()
	_check(not forest._scripted and not forest._talk_open, "西口拦路台词结束后未恢复自由操控")
	forest.queue_free()
	await process_frame
	scene = load("res://scenes/city.tscn")
	var city := scene.instantiate()
	root.add_child(city)
	await create_timer(0.45).timeout
	city._scripted = true
	city._kaz_teleport(city.ALLEY_STAND)
	city._kaz_moving = false
	await process_frame
	var center: Vector3 = city._camera.position
	_check(city._coat_nodes.size() == 3, "测试未装入实际小巷人物")
	# 原本隐藏的任务与黑衣人不应被离场逻辑错误重新显示。
	city._quest.visible = false
	city._coat_nodes[2].visible = false
	city._open_alley_battle()
	await process_frame
	_check(city._battle.visible and not city.player.visible and not city._elan_node.visible, "小巷探索人物未隐藏")
	_check(city._camera.position == center, "小巷进入战斗改变了地图镜头")
	for coat in city._coat_nodes:
		_check(not coat.visible, "小巷地图黑衣人仍显示")
	_check(not city._quest.visible and not city._coord.visible and not city._marker.visible, "小巷探索提示仍显示")
	for label in city._map_labels:
		_check(not label.visible, "小巷地图地点标签仍显示")
	await _capture("battle-map-alley")
	var battle: CanvasLayer = city._battle
	var left: Rect2 = battle._foe_slots[0]["panel"].get_global_rect()
	var middle: Rect2 = battle._foe_slots[1]["panel"].get_global_rect()
	var right: Rect2 = battle._foe_slots[2]["panel"].get_global_rect()
	_check(left.position.x >= battle.PARTY_RECT.end.x and not left.intersects(middle) and not middle.intersects(right), "收紧敌人后选区重叠或占用角色栏")
	_check(is_equal_approx((left.get_center().x + right.get_center().x) * 0.5, 320.0), "三敌阵列偏离画面中心")
	for slot in battle._foe_slots:
		var panel: Control = slot["panel"]
		_check(battle._target_at(panel.get_global_rect().get_center()) == int(slot["uid"]), "收紧敌人后点选目标错误")
	battle._select_active()
	var target: Control = battle._foe_slots[1]["panel"]
	var peer: TextureRect = battle._foe_slots[0]["art"]
	var peer_rect := peer.get_global_rect()
	var bar_rect: Rect2 = battle._foe_slots[1]["bar"].get_global_rect()
	_check(battle._try_play_at(target.get_global_rect().get_center()), "小巷目标斩杀未开始")
	await create_timer(0.1).timeout
	_check(peer.get_global_rect() == peer_rect and battle._foe_slots[1]["bar"].get_global_rect() == bar_rect, "目标强调移动／缩放了其他敌人或血条")
	_check(city._camera.position == center, "目标强调移动了地图镜头")
	await _capture("battle-map-target")
	while battle._busy:
		await process_frame
	var party := root.get_node("PartyData")
	party.gain("elan")
	battle.open_alley_fight()
	await create_timer(0.25).timeout
	_check(battle._party_root.get_child_count() == 2 and battle._active_buttons.size() == 1, "伊兰入队后角色栏或主动技能数量错误")
	var passive_found := false
	for child in battle._party_root.get_child(1).get_children():
		if child is Control and str(child.get_meta("skill_name", "")).begins_with("招架姿态"):
			passive_found = true
			child.mouse_entered.emit()
			_check(battle._detail_name.text == "招架姿态", "被动菱形未显示实际技能说明")
			_check(battle._hover_tip.visible and battle._hover_tip.get_global_rect().end.x <= 640.0, "被动悬停浮卡未显示或超出屏幕")
	_check(passive_found, "伊兰缺少实际携带的被动菱形")
	await _capture("battle-roster-two")
	battle._flee_fight()
	_check(not city._in_battle and city.player.visible and not city._kaz_frozen and city._elan_node.visible, "小巷撤退未恢复探索人物")
	_check(city._coat_nodes[0].visible and not city._coat_nodes[2].visible and not city._quest.visible, "小巷未恢复进入前可见性")
	city.queue_free()
	await create_timer(0.2).timeout
	print("PASS: 原地图隐藏恢复、1/2/4人角色栏及素材框、主动选中反馈、手牌渐隐、三敌布局及精确选取、目标局部缩放" if not _failed else "FAIL")
	quit(1 if _failed else 0)
