extends Node

# 灰烬团：拥有池、出战名单、每人技能启用上限。
# 战斗开场读取出战名单与携带技能快照。

signal changed

const _Cards := preload("res://scripts/battle_cards.gd")
const PARTY_CAP_START := 2
## 我方共享单管血量上限（与 battle_server.KAZ_HP 对齐）
const PARTY_MAX_HP := 35
const SAVE_PATH := "user://wuqi_save_slot0.json"

## 全角色高清二次元立绘与特写头像注册表（非地图 UI：战斗、队伍/设置、剧情立绘统一引用）
const PORTRAITS := {
	"kaz": {
		"head": "res://assets/portraits/head/kaz.png",
		"full": "res://assets/portraits/full/kaz.png",
	},
	"elan_merc": {
		"head": "res://assets/portraits/head/elan_merc.png",
		"full": "res://assets/portraits/full/elan_merc.png",
	},
	"elan_maid": {
		"head": "res://assets/portraits/head/elan_maid.png",
		"full": "res://assets/portraits/full/elan_maid.png",
	},
	"alina": {
		"head": "res://assets/portraits/head/alina.png",
		"full": "res://assets/portraits/full/alina.png",
	},
	"huiyu": {
		"head": "res://assets/portraits/head/huiyu.png",
		"full": "res://assets/portraits/full/huiyu.png",
	},
	"seraphina": {
		"head": "res://assets/portraits/head/seraphina.png",
		"full": "res://assets/portraits/full/seraphina.png",
	},
	"lex": {
		"head": "res://assets/portraits/head/lex.png",
		"full": "res://assets/portraits/full/lex.png",
	},
	"claire": {
		"head": "res://assets/portraits/head/claire.png",
		"full": "res://assets/portraits/full/claire.png",
	},
}

## 96x128 高精像素动态待机立绘注册表（横向精灵条；缺省或文件未就绪时自动回退静态立绘）
const PORTRAIT_ANIM := {
	"kaz": {
		"strip": "res://assets/portraits/anim/kaz_idle.png",
		"frames": 10,
		"fps": 7.5,
		"size": Vector2(96, 128),
	},
	"elan_merc": {
		"strip": "res://assets/portraits/anim/elan_merc_idle.png",
		"frames": 12,
		"fps": 7.5,
		"size": Vector2(96, 128),
	},
	"elan_maid": {
		"strip": "res://assets/portraits/anim/elan_maid_idle.png",
		"frames": 12,
		"fps": 7.5,
		"size": Vector2(96, 128),
	},
}

## 伊兰当前外观覆盖（入队默认黑衣佣兵服 elan_merc；仅剧情显式切换时才用女仆服 elan_maid）
var elan_outfit := ""
var title_dismissed := false

var party_cap := PARTY_CAP_START
var roster: Array[String] = ["kaz"]
var party: Array[String] = ["kaz"]
## id -> { name, art, skill_slots, skills: [{ id, name, on }] }
var chars: Dictionary = {}
## 序章旗标：小巷后回家、暂住、过夜与热菜。
var home_intro_done := false
var elan_housed := false
var stew_used := false
## 回家短剧后当晚锁门；上床后播早晨道别，完成后才可出门。
var home_slept := false
var home_morning_done := false
## 早晨后首次进工会：金狮／夜鸦对峙短剧；谈过会长后接下水道。
var guild_standoff_done := false
var guild_briefed := false
## 下水道：走到尽头／进过侧面岔路／箱庭机关与战果持久化。
var sewer_end_reached := false
var sewer_side_seen := false
var sewer_bridge_down := false
var sewer_shortcut_top := false
var sewer_shortcut_east := false
var sewer_boss_defeated := false
var sewer_elite_defeated := false
var sewer_chests_opened: Dictionary = {}
var sewer_cleared_mobs: Dictionary = {}
## id -> { title, body }；剧情解锁的设定笔记。
var tips_unlocked: Dictionary = {}
## 金币；卡牌收藏（id -> 张数）；出战卡组条目 { id, bound }，上限 DECK_MAX。
var gold := 0
var card_collection: Dictionary = {}
var battle_deck: Array = []
var _deck_inited := false
## 共享单管血量：跨战斗持久，不在火盆休息则不会回满。
var party_hp := PARTY_MAX_HP
var party_max_hp := PARTY_MAX_HP
## 最近一次存档点（场景路径 + 米制站位）。火盆只回血，不写这里。
var checkpoint_scene := ""
var checkpoint_pos := Vector2.ZERO

## 道具：背包杂物（任务物／强化石等）与战斗消耗品（休息补满）。
## bag_items / consumables：id -> 当前数量；消耗品上限见 ITEM_DEFS.max。
var bag_items: Dictionary = {}
var consumables: Dictionary = {}
## 战斗携带栏格数（初始 1）。
var item_slot_cap := 1
## 当前装备进携带栏的消耗品 id 列表（长度 ≤ item_slot_cap）。
var consumable_loadout: Array = []
var _items_inited := false

const ITEM_DEFS := {
	# —— 道具栏使用道具（休息装配／补满；个数＝可用次数）——
	"antidote": {
		"name": "解毒药",
		"kind": "consumable",
		"max": 2,
		"desc": "使用：清空我方中毒层数。休息时补满次数。",
		"icon": "res://assets/ui/item-icons/antidote.png",
	},
	"bandage": {
		"name": "应急绷带",
		"kind": "consumable",
		"max": 2,
		"desc": "使用：回复 8 点生命。休息时补满次数。",
		"icon": "res://assets/ui/battle-icons/12-hp.png",
	},
	"smoke_vial": {
		"name": "烟雾瓶",
		"kind": "consumable",
		"max": 1,
		"desc": "使用：获得 1 回合闪避。休息时补满次数。",
		"icon": "res://assets/ui/battle-icons/27-dodge.png",
	},
	# —— 普通使用：填充／任务／强化石／好感礼物 ——
	"refill_vial": {
		"name": "道具填充剂",
		"kind": "bag",
		"max": 0,
		"desc": "场外使用：立刻将已拥有的道具栏药品补满 1 次（不需睡觉）。",
		"icon": "res://assets/ui/item-icons/refill-vial.png",
	},
	"stone_n": {
		"name": "普通强化石",
		"kind": "bag",
		"max": 0,
		"desc": "强化用材料（普通）。下水道探索常见。",
		"icon": "res://assets/ui/item-icons/stone-n.png",
	},
	"stone_r": {
		"name": "稀有强化石",
		"kind": "bag",
		"max": 0,
		"desc": "强化用材料（稀有）。下水道岔路／精英附近。",
		"icon": "res://assets/ui/item-icons/stone-r.png",
	},
	"stone_sr": {
		"name": "史诗强化石",
		"kind": "bag",
		"max": 0,
		"desc": "强化用材料（史诗）。区域 Boss 后偶见。",
		"icon": "res://assets/ui/item-icons/stone-sr.png",
	},
	"gift_doll": {
		"name": "熊娃娃",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。棕色小熊玩偶，可爱向。",
		"icon": "res://assets/ui/item-icons/gift-doll.png",
	},
	"gift_sword": {
		"name": "礼仪短剑",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。金属刀剑藏品，适合武人气质。",
		"icon": "res://assets/ui/item-icons/gift-sword.png",
	},
	"gift_wood_sword": {
		"name": "木剑",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。练习用木剑，朴素实在。",
		"icon": "res://assets/ui/item-icons/gift-wood-sword.png",
	},
	"gift_diamond": {
		"name": "钻石",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。亮闪闪的切面钻石，贵重。",
		"icon": "res://assets/ui/item-icons/gift-diamond.png",
	},
	"gift_salve": {
		"name": "伤药",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。实用药膏小罐（送礼用，不是战斗栏药品）。",
		"icon": "res://assets/ui/item-icons/gift-salve.png",
	},
	"gift_mirror": {
		"name": "铜框小镜",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。精致手镜，偏爱仪容者会开心。",
		"icon": "res://assets/ui/item-icons/gift-mirror.png",
	},
	"gift_cosmetics": {
		"name": "蔷薇香氛",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。小瓶化妆品／香水。",
		"icon": "res://assets/ui/item-icons/gift-cosmetics.png",
	},
	"gift_flower": {
		"name": "粉花束",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。通用友好礼物。",
		"icon": "res://assets/ui/item-icons/gift-flower.png",
	},
	"gift_book": {
		"name": "烫金诗集",
		"kind": "bag",
		"max": 0,
		"gift": true,
		"desc": "好感礼物。适合爱书与安静独处的人。",
		"icon": "res://assets/ui/item-icons/gift-book.png",
	},
	"guild_pass": {
		"name": "公会通行签",
		"kind": "bag",
		"max": 0,
		"desc": "任务道具。证明你接过下水道清剿委托。",
		"icon": "res://assets/ui/battle-icons/05-hand.png",
	},
}


func _ready() -> void:
	_ensure_defs()
	_ensure_deck()
	ensure_items_ready()
	party_hp = clampi(party_hp, 0, party_max_hp)


func set_party_hp(v: int) -> void:
	party_hp = clampi(v, 0, party_max_hp)
	changed.emit()


func rest_full_heal() -> void:
	party_hp = party_max_hp
	refill_consumables()
	changed.emit()


## 火盆休息：回满血，补满消耗道具，并清掉「仅普通明雷」的击杀记录（精英/BOSS 永久死亡不刷新）。
func rest_and_refresh_roamers() -> void:
	rest_full_heal()
	for id in ["rats", "ooze_bat"]:
		sewer_cleared_mobs.erase(id)
	changed.emit()


func ensure_items_ready() -> void:
	if _items_inited:
		return
	_items_inited = true
	# 序章演示库存，方便先看界面；正式投放改掉落／商店
	if bag_items.is_empty() and consumables.is_empty():
		consumables = {"antidote": 2, "bandage": 1, "smoke_vial": 1}
		bag_items = {
			"stone_n": 4,
			"stone_r": 1,
			"refill_vial": 1,
			"gift_flower": 1,
			"gift_doll": 1,
			"guild_pass": 1,
		}
		consumable_loadout = ["antidote"]


func item_info(item_id: String) -> Dictionary:
	return ITEM_DEFS.get(item_id, {"name": item_id, "kind": "bag", "max": 0, "desc": "未知道具。", "icon": ""})


func item_count(item_id: String) -> int:
	var info := item_info(item_id)
	if str(info.get("kind", "")) == "consumable":
		return int(consumables.get(item_id, 0))
	return int(bag_items.get(item_id, 0))


func list_item_ids(kind: String) -> Array:
	ensure_items_ready()
	var out: Array = []
	var src: Dictionary = consumables if kind == "consumable" else bag_items
	for id in src.keys():
		var info := item_info(str(id))
		if str(info.get("kind", "")) != kind:
			continue
		if int(src[id]) > 0 or kind == "consumable":
			out.append(str(id))
	out.sort()
	return out


func consumable_equipped_count() -> int:
	var n := 0
	for id in consumable_loadout:
		if str(id) != "":
			n += 1
	return n


func refill_consumables() -> void:
	ensure_items_ready()
	for id in ITEM_DEFS.keys():
		var info: Dictionary = ITEM_DEFS[id]
		if str(info.get("kind", "")) != "consumable":
			continue
		var mx := int(info.get("max", 0))
		if mx > 0:
			consumables[id] = mx
	# 已拥有但 defs 外的消耗品也拉满（若有 max）
	for id in consumables.keys():
		var info2 := item_info(str(id))
		var mx2 := int(info2.get("max", 0))
		if str(info2.get("kind", "")) == "consumable" and mx2 > 0:
			consumables[id] = mx2


func set_checkpoint(scene_path: String, pos_m: Vector2) -> void:
	checkpoint_scene = scene_path
	checkpoint_pos = pos_m
	changed.emit()


func export_save() -> Dictionary:
	return {
		"version": 1,
		"party_hp": party_hp,
		"party_max_hp": party_max_hp,
		"gold": gold,
		"roster": roster.duplicate(),
		"party": party.duplicate(),
		"party_cap": party_cap,
		"elan_outfit": elan_outfit,
		"title_dismissed": title_dismissed,
		"home_intro_done": home_intro_done,
		"elan_housed": elan_housed,
		"stew_used": stew_used,
		"home_slept": home_slept,
		"home_morning_done": home_morning_done,
		"guild_standoff_done": guild_standoff_done,
		"guild_briefed": guild_briefed,
		"sewer_end_reached": sewer_end_reached,
		"sewer_side_seen": sewer_side_seen,
		"sewer_bridge_down": sewer_bridge_down,
		"sewer_shortcut_top": sewer_shortcut_top,
		"sewer_shortcut_east": sewer_shortcut_east,
		"sewer_boss_defeated": sewer_boss_defeated,
		"sewer_elite_defeated": sewer_elite_defeated,
		"sewer_chests_opened": sewer_chests_opened.duplicate(),
		"sewer_cleared_mobs": sewer_cleared_mobs.duplicate(),
		"tips_unlocked": tips_unlocked.duplicate(),
		"card_collection": card_collection.duplicate(),
		"battle_deck": battle_deck.duplicate(true),
		"bag_items": bag_items.duplicate(),
		"consumables": consumables.duplicate(),
		"item_slot_cap": item_slot_cap,
		"consumable_loadout": consumable_loadout.duplicate(),
		"checkpoint_scene": checkpoint_scene,
		"checkpoint_pos": {"x": checkpoint_pos.x, "y": checkpoint_pos.y},
		"chars_skills": _export_skill_flags(),
	}


func _export_skill_flags() -> Dictionary:
	_ensure_defs()
	var out := {}
	for id in chars.keys():
		var flags: Array = []
		for skill in chars[id].get("skills", []):
			flags.append({"id": str(skill.get("id", "")), "on": bool(skill.get("on", false))})
		out[id] = flags
	return out


func import_save(data: Dictionary) -> void:
	_ensure_defs()
	party_max_hp = int(data.get("party_max_hp", PARTY_MAX_HP))
	party_hp = clampi(int(data.get("party_hp", party_max_hp)), 0, party_max_hp)
	gold = int(data.get("gold", gold))
	party_cap = int(data.get("party_cap", party_cap))
	elan_outfit = str(data.get("elan_outfit", elan_outfit))
	title_dismissed = bool(data.get("title_dismissed", title_dismissed))
	home_intro_done = bool(data.get("home_intro_done", home_intro_done))
	elan_housed = bool(data.get("elan_housed", elan_housed))
	stew_used = bool(data.get("stew_used", stew_used))
	home_slept = bool(data.get("home_slept", home_slept))
	home_morning_done = bool(data.get("home_morning_done", home_morning_done))
	guild_standoff_done = bool(data.get("guild_standoff_done", guild_standoff_done))
	guild_briefed = bool(data.get("guild_briefed", guild_briefed))
	sewer_end_reached = bool(data.get("sewer_end_reached", sewer_end_reached))
	sewer_side_seen = bool(data.get("sewer_side_seen", sewer_side_seen))
	sewer_bridge_down = bool(data.get("sewer_bridge_down", sewer_bridge_down))
	sewer_shortcut_top = bool(data.get("sewer_shortcut_top", sewer_shortcut_top))
	sewer_shortcut_east = bool(data.get("sewer_shortcut_east", sewer_shortcut_east))
	sewer_boss_defeated = bool(data.get("sewer_boss_defeated", sewer_boss_defeated))
	sewer_elite_defeated = bool(data.get("sewer_elite_defeated", sewer_elite_defeated))
	sewer_chests_opened = data.get("sewer_chests_opened", {}).duplicate()
	sewer_cleared_mobs = data.get("sewer_cleared_mobs", {}).duplicate()
	tips_unlocked = data.get("tips_unlocked", {}).duplicate()
	card_collection = data.get("card_collection", {}).duplicate()
	battle_deck = data.get("battle_deck", []).duplicate(true)
	bag_items = data.get("bag_items", {}).duplicate()
	consumables = data.get("consumables", {}).duplicate()
	item_slot_cap = int(data.get("item_slot_cap", item_slot_cap))
	consumable_loadout = data.get("consumable_loadout", []).duplicate()
	_items_inited = true
	var ros: Array = data.get("roster", roster)
	var pty: Array = data.get("party", party)
	roster.clear()
	for id in ros:
		roster.append(str(id))
	party.clear()
	for id in pty:
		party.append(str(id))
	checkpoint_scene = str(data.get("checkpoint_scene", checkpoint_scene))
	var cp: Dictionary = data.get("checkpoint_pos", {})
	checkpoint_pos = Vector2(float(cp.get("x", checkpoint_pos.x)), float(cp.get("y", checkpoint_pos.y)))
	var skill_map: Dictionary = data.get("chars_skills", {})
	for id in skill_map.keys():
		if not chars.has(id):
			continue
		var flags: Array = skill_map[id]
		for skill in chars[id].get("skills", []):
			for f in flags:
				if str(f.get("id", "")) == str(skill.get("id", "")):
					skill["on"] = bool(f.get("on", false))
					break
	_deck_inited = true
	changed.emit()


func save_to_disk() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(export_save(), "\t"))
	return true


func load_from_disk() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	import_save(parsed)
	return true


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func mark_home_intro_done() -> void:
	home_intro_done = true
	elan_housed = true
	changed.emit()


func mark_stew_used() -> void:
	stew_used = true
	changed.emit()


func mark_home_slept() -> void:
	home_slept = true
	changed.emit()


func mark_home_morning_done() -> void:
	home_morning_done = true
	changed.emit()


func mark_guild_standoff_done() -> void:
	guild_standoff_done = true
	changed.emit()


func mark_guild_briefed() -> void:
	guild_briefed = true
	changed.emit()


func mark_sewer_end_reached() -> void:
	sewer_end_reached = true
	changed.emit()


func mark_sewer_side_seen() -> void:
	sewer_side_seen = true
	changed.emit()


func _ensure_deck() -> void:
	if _deck_inited:
		return
	_deck_inited = true
	_normalize_deck_entries()
	if not card_collection.is_empty() or not battle_deck.is_empty():
		return
	# 初始：打击 ×4 + 防御 ×4，绑定，同时进收藏与出战卡组。
	for i in _Cards.OPENING_STRIKE:
		_add_owned("strike", false)
		battle_deck.append({"id": "strike", "bound": true})
	for i in _Cards.OPENING_GUARD:
		_add_owned("guard", false)
		battle_deck.append({"id": "guard", "bound": true})
	changed.emit()


## 兼容旧版纯字符串卡组条目。
func _normalize_deck_entries() -> void:
	for i in battle_deck.size():
		var entry = battle_deck[i]
		if typeof(entry) == TYPE_STRING:
			battle_deck[i] = {"id": str(entry), "bound": false}
		elif typeof(entry) == TYPE_DICTIONARY:
			var d: Dictionary = entry
			if not d.has("id"):
				battle_deck[i] = {"id": str(d.get("kind", "")), "bound": bool(d.get("bound", false))}


func deck_card_id(entry) -> String:
	if typeof(entry) == TYPE_DICTIONARY:
		return str(entry.get("id", ""))
	return str(entry)


func deck_entry_bound(entry) -> bool:
	if typeof(entry) == TYPE_DICTIONARY:
		return bool(entry.get("bound", false))
	return false


func add_gold(amount: int) -> void:
	if amount == 0:
		return
	gold = maxi(0, gold + amount)
	changed.emit()


## 获得卡牌：先进收藏；主卡组未满 20 则直进组（非绑定）。满则留在卡盒。
func gain_card(card_id: String, auto_deck := true) -> bool:
	_ensure_deck()
	if _Cards.info(card_id).is_empty():
		return false
	_add_owned(card_id, false)
	var into_deck := false
	if auto_deck and battle_deck.size() < _Cards.DECK_MAX:
		battle_deck.append({"id": card_id, "bound": false})
		into_deck = true
	changed.emit()
	return into_deck


func ensure_cards_ready() -> void:
	_ensure_deck()


func owned_count(card_id: String) -> int:
	_ensure_deck()
	return int(card_collection.get(card_id, 0))


func deck_count(card_id: String) -> int:
	_ensure_deck()
	var n := 0
	for entry in battle_deck:
		if deck_card_id(entry) == card_id:
			n += 1
	return n


## 收藏里尚未编入卡组的张数（卡盒可见）。
func spare_count(card_id: String) -> int:
	return maxi(0, owned_count(card_id) - deck_count(card_id))


func try_add_to_deck(card_id: String) -> String:
	_ensure_deck()
	if _Cards.info(card_id).is_empty():
		return "没有这张牌"
	if spare_count(card_id) <= 0:
		return "卡盒里没有这张牌"
	if battle_deck.size() >= _Cards.DECK_MAX:
		return "卡组已满（%d）" % _Cards.DECK_MAX
	battle_deck.append({"id": card_id, "bound": false})
	changed.emit()
	return ""


func try_remove_from_deck(index: int) -> String:
	_ensure_deck()
	if index < 0 or index >= battle_deck.size():
		return "位置无效"
	if battle_deck.size() <= _Cards.DECK_MIN:
		return "不可低于 %d 张" % _Cards.DECK_MIN
	if deck_entry_bound(battle_deck[index]):
		return "绑定牌不可移出"
	battle_deck.remove_at(index)
	changed.emit()
	return ""


func try_remove_one_from_deck(card_id: String) -> String:
	_ensure_deck()
	if battle_deck.size() <= _Cards.DECK_MIN:
		return "不可低于 %d 张" % _Cards.DECK_MIN
	# 优先卸非绑定、从末尾找，避免误卸绑定。
	for i in range(battle_deck.size() - 1, -1, -1):
		if deck_card_id(battle_deck[i]) != card_id:
			continue
		if deck_entry_bound(battle_deck[i]):
			continue
		battle_deck.remove_at(i)
		changed.emit()
		return ""
	if deck_count(card_id) > 0:
		return "绑定牌不可移出"
	return "卡组里没有这张牌"


## 后期解绑初始 8 张用；当前剧情不调用。
func clear_starter_binds() -> void:
	_ensure_deck()
	for i in battle_deck.size():
		var entry = battle_deck[i]
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		if bool(entry.get("bound", false)):
			entry["bound"] = false
			battle_deck[i] = entry
	changed.emit()


func _add_owned(card_id: String, emit_change: bool) -> void:
	card_collection[card_id] = int(card_collection.get(card_id, 0)) + 1
	if emit_change:
		changed.emit()


## 返回 true 表示首次解锁。
func unlock_tip(id: String, title: String, body: String) -> bool:
	if tips_unlocked.has(id):
		return false
	tips_unlocked[id] = {"title": title, "body": body}
	changed.emit()
	return true


func tip_unlocked(id: String) -> bool:
	return tips_unlocked.has(id)


## 当晚在家、尚未过夜。
func is_home_night() -> bool:
	return home_intro_done and not home_slept


## 城内／室内任务条文案。空字符串表示不显示。
func city_objective() -> String:
	if has_member("elan") and not home_intro_done:
		return "带伊兰回家"
	if is_home_night():
		return "在家里安顿，上床休息"
	if home_slept and not home_morning_done:
		return "准备出门"
	if home_morning_done and not guild_standoff_done:
		return "去佣兵工会交差"
	if guild_standoff_done and not guild_briefed:
		return "与工会长谈谈"
	if guild_briefed and not sewer_end_reached:
		return "去小巷尽头的井口探查"
	if sewer_end_reached and not sewer_side_seen:
		return "返回主廊，探查侧面岔路"
	if sewer_side_seen:
		return "继续探查下水道"
	return ""


func _ensure_defs() -> void:
	if chars.is_empty():
		chars = _default_chars()


func _default_chars() -> Dictionary:
	return {
		"kaz": {
			"name": "卡兹",
			"art": PORTRAITS["kaz"]["head"],
			"portrait_full": PORTRAITS["kaz"]["full"],
			"skill_slots": 1,
			"skills": [
				{
					"id": "execute",
					"name": "斩杀",
					"on": true,
					"detail": "主动 2 AP：物理伤害 10；目标生命低于 50% 时百分比增伤 +50%。每放一次费用 +1；本回合未放则回合结束降 1，最低回到 2。",
				},
				{
					"id": "blood_rage",
					"name": "血怒",
					"on": false,
					"detail": "被动：每击杀一名敌人，力量 +1。（序章可不启用；定义见战斗底层必读）",
				},
			],
		},
		"elan": {
			"name": "伊兰",
			"art": PORTRAITS["elan_maid"]["head"],
			"portrait_full": PORTRAITS["elan_maid"]["full"],
			"skill_slots": 1,
			"skills": [
				{
					"id": "parry_stance",
					"name": "招架姿态",
					"on": true,
					"detail": "被动：被攻击时先获得 1 层剑意，再按当前剑意层数减少本次伤害（每层减 1）。",
				},
				{
					"id": "combo",
					"name": "连段",
					"on": false,
					"detail": "被动：多段伤害技能的攻击段数 +1（单段不加）。",
				},
			],
		},
	}


func _resolve_portrait_key(id: String) -> String:
	if id == "elan":
		if elan_outfit == "maid" or elan_outfit == "elan_maid":
			return "elan_maid"
		# 入队战斗与队伍界面默认使用黑衣佣兵服
		return "elan_merc"
	return id


func portrait_head(id: String) -> String:
	var key := _resolve_portrait_key(id)
	if PORTRAITS.has(key):
		return str(PORTRAITS[key]["head"])
	return ""


func portrait_full(id: String) -> String:
	var key := _resolve_portrait_key(id)
	if PORTRAITS.has(key):
		return str(PORTRAITS[key]["full"])
	return ""


func portrait_anim(id: String) -> Dictionary:
	var key := _resolve_portrait_key(id)
	if not PORTRAIT_ANIM.has(key):
		return {}
	var cfg: Dictionary = PORTRAIT_ANIM[key]
	var strip := str(cfg.get("strip", ""))
	if strip != "" and ResourceLoader.exists(strip):
		return cfg
	return {}


func char_of(id: String) -> Dictionary:
	_ensure_defs()
	if not chars.has(id):
		return {}
	var data: Dictionary = chars[id]
	var head := portrait_head(id)
	var full := portrait_full(id)
	if head != "":
		data["art"] = head
	if full != "":
		data["portrait_full"] = full
	data["portrait_anim"] = portrait_anim(id)
	return data


func has_member(id: String) -> bool:
	return roster.has(id)


func in_party(id: String) -> bool:
	return party.has(id)


func gain(id: String, auto_join := true) -> void:
	_ensure_defs()
	if not chars.has(id):
		return
	if not roster.has(id):
		roster.append(id)
	if auto_join and not party.has(id) and party.size() < party_cap:
		party.append(id)
	changed.emit()


func try_join(id: String) -> String:
	_ensure_defs()
	if not roster.has(id):
		return "还没有这个人"
	if party.has(id):
		return "已经在队伍里"
	if party.size() >= party_cap:
		return "队伍已满"
	party.append(id)
	changed.emit()
	return ""


func try_leave(id: String) -> String:
	if id == "kaz":
		return "卡兹不能离队"
	if not party.has(id):
		return "不在队伍里"
	if party.size() <= 1:
		return "至少留下一人"
	party.erase(id)
	changed.emit()
	return ""


func enabled_skill_count(id: String) -> int:
	var data := char_of(id)
	if data.is_empty():
		return 0
	var n := 0
	for skill in data.get("skills", []):
		if bool(skill.get("on", false)):
			n += 1
	return n


func skill_slots(id: String) -> int:
	return int(char_of(id).get("skill_slots", 0))


## 切换技能启用。超上限时返回错误文案。
func toggle_skill(char_id: String, skill_id: String) -> String:
	var data := char_of(char_id)
	if data.is_empty():
		return "没有这个角色"
	var skills: Array = data.get("skills", [])
	var target: Dictionary = {}
	for skill in skills:
		if str(skill.get("id", "")) == skill_id:
			target = skill
			break
	if target.is_empty():
		return "没有这个技能"
	var turning_on := not bool(target.get("on", false))
	if turning_on and enabled_skill_count(char_id) >= int(data.get("skill_slots", 0)):
		return "技能位已满（%d）" % int(data.get("skill_slots", 0))
	target["on"] = turning_on
	changed.emit()
	return ""
