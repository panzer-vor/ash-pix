extends SceneTree

var _battle: CanvasLayer
var _failed := false


func _initialize() -> void:
	call_deferred("_run")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _start_execute(index: int) -> void:
	_battle._select_active()
	var panel: Control = _battle._foe_slots[index]["panel"]
	_check(_battle._try_play_at(panel.get_global_rect().get_center()), "斩杀未开始")


func _wait_complete() -> void:
	while _battle._busy and _battle.visible:
		await process_frame


func _run() -> void:
	create_timer(20).timeout.connect(func():
		push_error("斩杀回归测试超时")
		quit(1)
	)
	_battle = load("res://scripts/battle.gd").new()
	root.add_child(_battle)
	_battle.open_fight(false, 2)
	await create_timer(0.2).timeout
	var art: TextureRect = _battle._foe_slots[1]["art"]
	var rest := art.position
	var start := Time.get_ticks_msec()
	_start_execute(1)
	await create_timer(0.08).timeout
	_check(_battle._server.view()["ap"] == 3 and _battle._server.view()["enemies"][1]["hp"] == 35, "预备阶段提前结算")
	_check(art.scale.x > 1.0 and _battle._end.disabled, "目标强调或输入锁缺失")
	_check(_battle._stage.scale == Vector2.ONE and _battle._foe_slots[0]["art"].scale == Vector2.ONE, "未命中的敌人被一起放大")
	while float(_battle._fx._white_material.get_shader_parameter("flash_amount")) != 1.0:
		await process_frame
	_check(_battle._server.view()["enemies"][0]["hp"] == 35 and _battle._server.view()["enemies"][1]["hp"] == 25, "命中目标或伤害错误")
	_check(_battle._foe_slots[1]["bar"].value > 25, "命中时血条瞬间跳到最终值")
	var held := 0
	while float(_battle._fx._white_material.get_shader_parameter("flash_amount")) == 1.0:
		held += 1
		await process_frame
	_check(held == 3, "命中停顿不是 3 帧")
	_check(_battle._fx._execute_number.text == "10", "伤害跳字不真实")
	await create_timer(0.06).timeout
	_check(_battle._foe_slots[1]["bar"].value > 25 and _battle._foe_slots[1]["bar"].value < 35, "血条未经过中间值")
	await _wait_complete()
	var duration := (Time.get_ticks_msec() - start) / 1000.0
	_check(duration >= 0.8 and duration <= 1.2, "斩杀演出不在 0.8～1.2 秒范围：%s 秒" % duration)
	_check(art.position == rest and art.material == null and art.scale == Vector2.ONE and art.pivot_offset == Vector2.ZERO and _battle._stage.scale == Vector2.ONE, "演出结束未还原")
	_check(_battle._foe_slots[1]["bar"].value == 25, "演出结束血条未到真实值")
	# 覆盖部分／完全格挡与低血增伤，不绕过服务器伤害公式。
	for test in [{"hp": 35, "block": 4, "text": "6\n格挡 4", "left": 29}, {"hp": 35, "block": 20, "text": "0\n格挡 10", "left": 35}, {"hp": 16, "block": 0, "text": "15", "left": 1}]:
		_battle.open_fight(false, 2)
		await process_frame
		var enemy: Dictionary = _battle._server.get("_enemies")[1]
		enemy["hp"] = test["hp"]
		enemy["block"] = test["block"]
		_start_execute(1)
		await create_timer(0.35).timeout
		_check(_battle._fx._execute_number.text == test["text"] and _battle._server.view()["enemies"][1]["hp"] == test["left"], "格挡／低血增伤跳字错误")
		await _wait_complete()
	for delay in [0.08, 0.19, 0.4]:
		_battle.open_fight(false, 2)
		await process_frame
		_start_execute(1)
		await create_timer(delay).timeout
		_battle.open_fight(false, 2)
		await create_timer(1.05).timeout
		_check(_battle._server.view()["ap"] == 3 and _battle._server.view()["enemies"][1]["hp"] == 35 and not _battle._busy, "旧演出污染重开的战斗")
		_check(_battle._stage.scale == Vector2.ONE and not _battle._fx._execute_shade.visible and art.material == null and art.position == rest, "中断未还原材质／位置／遮罩")
	_battle.open_fight(false)
	await process_frame
	_battle._server.get("_enemies")[0]["hp"] = 3
	var results: Array[String] = []
	_battle.finished.connect(func(result: String): results.append(result))
	_start_execute(0)
	await create_timer(0.35).timeout
	_check(results.is_empty() and _battle.visible and _battle._fx._execute_number.text == "3\n击破", "击杀提前关闭或过量伤害跳字不真实")
	await _wait_complete()
	_check(results == ["win"] and not _battle.visible, "演出结束未返回胜利")
	_battle.open_fight(false)
	await process_frame
	_battle._server.set("_hand", [{"uid": 101, "id": "strike", "kind": "strike"}])
	_battle._refresh(_battle._server.view())
	await process_frame
	_battle._selected_uid = 101
	start = Time.get_ticks_msec()
	_check(_battle._try_play_at(_battle._foe_slots[0]["panel"].get_global_rect().get_center()), "普通牌未出牌")
	_check(_battle._fx.slash.visible and not _battle._fx._execute_shade.visible, "普通攻击缺少刀光或误播主动技能演出")
	await create_timer(0.1).timeout
	var bar: ProgressBar = _battle._foe_slots[0]["bar"]
	_check(bar.value > 29 and bar.value < 35, "普通牌掉血没有动画")
	await _wait_complete()
	duration = (Time.get_ticks_msec() - start) / 1000.0
	_check(duration >= 0.3 and duration <= 0.6 and not _battle._fx._execute_shade.visible, "普通牌被斩杀演出拖慢")
	_check(bar.value == 29, "普通牌掉血未到真实值")
	_battle._end_turn()
	await create_timer(0.1).timeout
	_check(_battle._bar.value < 35 and _battle._bar.value > 23, "共享生命掉血没有动画")
	await _wait_complete()
	_check(_battle._bar.value == 23, "共享生命动画未到真实值")
	_battle.open_fight(false)
	await process_frame
	_battle._server.set("_hand", [{"uid": 102, "id": "guard", "kind": "guard"}])
	_battle._refresh(_battle._server.view())
	await process_frame
	_battle._selected_uid = 102
	var portrait: Control = _battle._party_root.get_child(0)
	_check(_battle._try_play_at(portrait.get_global_rect().get_center()), "防御牌无法对新左侧角色栏使用")
	_check(_battle._fx.shield.visible and _battle._fx.shield.texture != null and _battle._server.view()["unit"]["block"] == 5, "防御牌护盾贴图或真实护甲缺失")
	await _wait_complete()
	_check(not _battle._fx.shield.visible, "防御牌动画未清理")
	# 回归覆盖：1) 右键取消选中与瞄准弧线  2) 主动技浮卡自动换行且不超出 640×360 屏幕  3) 牌堆弹窗展示真实卡牌网格
	_battle._select_active()
	_check(_battle._selected_uid == _battle.SKILL_UID, "主动技能未能选中")
	var rclick := InputEventMouseButton.new()
	rclick.button_index = MOUSE_BUTTON_RIGHT
	rclick.pressed = true
	_battle._input(rclick)
	_check(_battle._selected_uid == -1 and not _battle._dragging, "右键未能取消选中和瞄准线条")
	var active_btn: Button = _battle._active_buttons[0]
	_check(active_btn.tooltip_text == "", "主动技能仍残留原生超长 tooltip_text")
	_battle._show_skill_tip(active_btn, str(active_btn.get_meta("title")), str(active_btn.get_meta("detail")))
	await process_frame
	var tip_rect: Rect2 = _battle._hover_tip.get_global_rect()
	_check(_battle._hover_tip.visible and tip_rect.position.x >= 0.0 and tip_rect.end.x <= 640.0 and tip_rect.position.y >= 0.0 and tip_rect.end.y <= 360.0, "主动技能介绍浮卡超出屏幕：%s" % str(tip_rect))
	_battle._hide_skill_tip()
	_battle._show_pile("draw")
	await process_frame
	var draw_cnt: int = _battle._state["piles"]["draw"].size()
	_check(_battle._pile_open and _battle._pile_grid.get_child_count() == draw_cnt and draw_cnt > 0, "抽牌堆未以卡牌网格展示")
	var first_card: Control = _battle._pile_grid.get_child(0).get_child(0)
	_check(first_card.size == _battle.CARD_SIZE, "抽牌堆子项不是真实卡牌控件")
	_battle._input(rclick)
	_check(not _battle._pile_open and not _battle._pile_panel.visible, "右键未能关闭牌堆弹窗")
	# 回归覆盖：4) 瞄准像素描边挂载与取消还原  5) 消耗牌灼烧溶解  6) 跳字分级字号与防重叠
	_battle._select_active()
	var foe_slot0: Dictionary = _battle._foe_slots[0]
	var foe_art0: TextureRect = foe_slot0["art"]
	var foe_center0: Vector2 = (foe_slot0["panel"] as Control).get_global_rect().get_center()
	_battle._highlight_target(foe_center0)
	_check(foe_art0.material == _battle._fx.get_target_outline_mat(), "瞄准敌人未挂暖金像素描边")
	_battle._input(rclick)
	_check(foe_art0.material == null, "取消瞄准后敌人描边未还原为 null")
	_check(_battle._fx._calc_damage_font_size(15, 15, false) > _battle._fx._calc_damage_font_size(6, 15, false), "伤害跳字未按伤害分量分级字号")
	var sp0: Vector2 = _battle._fx._pick_float_spread(Vector2(300, 180))
	var sp1: Vector2 = _battle._fx._pick_float_spread(Vector2(300, 180))
	_check(sp0 != sp1, "并发同位置伤害跳字未散开防重叠")
	_battle._server.set("_hand", [{"uid": 103, "id": "ap_boost", "kind": "ap_boost"}])
	_battle._refresh(_battle._server.view())
	await process_frame
	_battle._selected_uid = 103
	var party_card: Control = _battle._party_root.get_child(0)
	_check(_battle._try_play_at(party_card.get_global_rect().get_center()), "消耗牌未能打出")
	_check(_battle._server.view()["pile"]["exhaust"] == 1 and _battle._fx._float_layer.get_child_count() > 0, "消耗牌未进消耗堆或未播放灼烧溶解")
	await _wait_complete()
	_battle.open_fight(false, 2)
	await process_frame
	_start_execute(1)
	while float(_battle._fx._white_material.get_shader_parameter("flash_amount")) != 1.0:
		await process_frame
	_battle.queue_free()
	await create_timer(0.15).timeout
	print("PASS: 仅目标放大、血条中间值/最终值、真实伤害、3 帧停顿、格挡/低血/击杀、中断清理及普通牌节奏" if not _failed else "FAIL")
	quit(1 if _failed else 0)
