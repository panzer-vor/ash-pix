class_name BattleServer
extends RefCounted

# 战斗规则口径：docs/战斗底层必读.md（AGENTS.md 必读）。
# 共享单管血量；初始牌组打击×4 + 防御×4；消耗牌进消耗堆。
# 小巷战：三黑衣人横排，另走 start_alley_fight()。

const _Cards := preload("res://scripts/battle_cards.gd")
const AP_START := 3
const AP_MAX := 5
const AP_REGEN := 2

const OPENING_DRAW := 4
const TURN_DRAW := 2
const HAND_MAX := 6
const DECK_MAX := _Cards.DECK_MAX
const STRIKE := 6
const GUARD := 5
const EXECUTE_AP := 2
const EXECUTE_HIT := 10
## 斩杀低血百分比增伤（加法区 +50%），不再用旧的固定 15 点。
const EXECUTE_LOW_PCT := 0.5
const HP_PER_ALLY := 5
const KAZ_HP := 35
const HOUND_HP := 35
const HOUND_NAME := "猎犬"
const ALLEY_FRONT_HP := 16
const ALLEY_SUPPORT_HP := 19
const ALLEY_NAME := "黑衣人"
const VULN_PCT := 0.5
const WEAK_MULT := 0.75

var _rng := BattleRng.new(1)
# 灰松林那只是头目。生命按普通猎犬的 1.3 倍，意图是头目自己的循环。
var _leader_fight := false
var _alley_fight := false
var _sewer_encounter := ""
var _hero := {}
# 兼容旧单敌路径：始终等于 _enemies[0]（若有）。
var _enemy := {}
var _enemies: Array = []
var _draw: Array = []
var _hand: Array = []
var _discard: Array = []
## 消耗堆：带消耗标记的牌／绝招打出后进入这里。
var _exhaust: Array = []
var _ap := AP_START
var _turn := 0
# 斩杀的加价。放一次 +1。这一回合没放，回合结束 -1，最低回到原价。
var _skill_markup := 0
var _skill_used_this_turn := false
var _just_cast := false
var _result := ""
var _outcome := ""
var _log: Array[String] = []
var _last_enemy_events: Array[Dictionary] = []
var _last_player_hits: Array[Dictionary] = []
var _seq := 0
var _party: Array[Dictionary] = []


class BattleRng:
	# 可复现的随机数（mulberry32）：同一种子 = 同一局。
	var _state: int

	func _init(seed: int) -> void:
		_state = seed & 0xFFFFFFFF

	func next() -> float:
		_state = (_state + 0x6D2B79F5) & 0xFFFFFFFF
		var t := _state
		t = ((t ^ (t >> 15)) * (t | 1)) & 0xFFFFFFFF
		t = (t ^ ((t + (((t ^ (t >> 7)) * (t | 61)) & 0xFFFFFFFF)) & 0xFFFFFFFF)) & 0xFFFFFFFF
		return float((t ^ (t >> 14)) & 0xFFFFFFFF) / 4294967296.0

	func shuffle(items: Array) -> Array:
		var i := items.size() - 1
		while i > 0:
			var j := int(floor(next() * float(i + 1)))
			var tmp = items[i]
			items[i] = items[j]
			items[j] = tmp
			i -= 1
		return items


func start_fight(leader: bool, enemy_count := 1) -> void:
	_reset_common()
	_leader_fight = leader
	_alley_fight = false
	_sewer_encounter = ""
	var foe_hp := int(round(HOUND_HP * 1.3)) if leader else HOUND_HP
	for i in clampi(enemy_count, 1, 3):
		_enemies.append(_make_foe(i, HOUND_NAME, "front", foe_hp, i))
	_sync_enemy_alias()
	_deal_opening_deck()
	_roll_all_intents()
	_begin_turn(true)


func start_alley_fight() -> void:
	_reset_common()
	_leader_fight = false
	_alley_fight = true
	_sewer_encounter = ""
	# 相位错开：A 攻击、B 上毒、C 给同伴加甲。
	_enemies = [
		_make_foe(0, ALLEY_NAME, "front", ALLEY_FRONT_HP, 0),
		_make_foe(1, ALLEY_NAME, "front", ALLEY_FRONT_HP, 1),
		_make_foe(2, ALLEY_NAME, "front", ALLEY_SUPPORT_HP, 1),
	]
	_sync_enemy_alias()
	_deal_opening_deck()
	_roll_all_intents()
	_begin_turn(true)


## 下水道专属遭遇：rats / ooze_bat / elite_golem / boss_rat
func start_sewer_fight(encounter_id: String) -> void:
	_reset_common()
	_alley_fight = false
	_sewer_encounter = encounter_id
	_leader_fight = (encounter_id == "boss_rat" or encounter_id == "elite_golem")
	match encounter_id:
		"rats":
			_enemies = [
				_make_sewer_foe(0, "魔化疫病沟鼠", 22, 0, "plague_rat", "res://assets/sewer/enemies/mob-plague-rat.png", Vector2(88, 72)),
				_make_sewer_foe(1, "魔化疫病沟鼠", 22, 1, "plague_rat", "res://assets/sewer/enemies/mob-plague-rat.png", Vector2(88, 72)),
			]
		"ooze_bat":
			_enemies = [
				_make_sewer_foe(0, "暗渠腐泥怪", 26, 0, "sewer_ooze", "res://assets/sewer/enemies/mob-toxic-slime.png", Vector2(88, 74)),
				_make_sewer_foe(1, "暗渠吸血魔蝠", 20, 1, "gloom_bat", "res://assets/sewer/enemies/mob-gloom-bat.png", Vector2(86, 86)),
			]
		"elite_golem":
			_enemies = [
				_make_sewer_foe(0, "腐淤铁栅巨像", 68, 0, "sludge_golem", "res://assets/sewer/enemies/elite-sludge-golem.png", Vector2(114, 114)),
			]
		"boss_rat":
			_enemies = [
				_make_sewer_foe(0, "魔化巨鼠王 · 噬渠灾厄", 92, 0, "boss_rat", "res://assets/sewer/enemies/boss-corrupted-rat.png", Vector2(132, 118)),
			]
		_:
			_enemies = [
				_make_sewer_foe(0, "魔化疫病沟鼠", 22, 0, "plague_rat", "res://assets/sewer/enemies/mob-plague-rat.png", Vector2(88, 72)),
			]
	_sync_enemy_alias()
	_deal_opening_deck()
	_roll_all_intents()
	_begin_turn(true)


func _make_sewer_foe(uid: int, foe_name: String, hp: int, phase: int, ai: String, art: String, art_size: Vector2) -> Dictionary:
	var f := _make_foe(uid, foe_name, "front", hp, phase)
	f["ai"] = ai
	f["art"] = art
	f["art_size"] = art_size
	return f


func _reset_common() -> void:
	_outcome = ""
	_result = ""
	_turn = 0
	_log = []
	_seq = 0
	_rng = BattleRng.new(Time.get_ticks_msec() % 1000000)
	var hp := KAZ_HP
	_hero = {"hp": hp, "max_hp": hp, "block": 0, "statuses": {}}
	_enemies = []
	_enemy = {}
	_draw = []
	_hand = []
	_discard = []
	_exhaust = []
	_skill_markup = 0
	_skill_used_this_turn = false
	_just_cast = false
	_party.clear()
	for id in PartyData.party.slice(0, 4):
		var member := PartyData.char_of(id).duplicate(true)
		member["id"] = id
		_party.append(member)


func _make_foe(uid: int, foe_name: String, row: String, hp: int, phase: int) -> Dictionary:
	return {
		"uid": uid,
		"name": foe_name,
		"row": row,
		"hp": hp,
		"max_hp": hp,
		"block": 0,
		"statuses": {},
		"turn": 0,
		"phase": phase,
		"intent": [],
	}


func _deal_opening_deck() -> void:
	# 出战卡组来自 PartyData；空则回退初始打击/防御。
	var source: Array = PartyData.battle_deck.duplicate()
	if source.is_empty():
		for i in _Cards.OPENING_STRIKE:
			source.append("strike")
		for i in _Cards.OPENING_GUARD:
			source.append("guard")
	var n := mini(source.size(), _Cards.DECK_MAX)
	for i in n:
		var raw = source[i]
		var card_id := PartyData.deck_card_id(raw) if typeof(raw) != TYPE_STRING else str(raw)
		if card_id == "":
			continue
		_seq += 1
		_draw.append({"uid": _seq, "kind": card_id, "id": card_id})
	_rng.shuffle(_draw)


func _sync_enemy_alias() -> void:
	_enemy = _enemies[0] if not _enemies.is_empty() else {}


func play_card(uid: int, target: String) -> void:
	if _result != "" or _outcome != "":
		return
	var index := -1
	for i in _hand.size():
		if int(_hand[i]["uid"]) == uid:
			index = i
			break
	if index < 0:
		return
	var card: Dictionary = _hand[index]
	var card_id := str(card.get("id", card.get("kind", "")))
	if not _card_supported(card_id):
		_say("此卡牌尚未接入战斗结算：%s" % card_id)
		push_warning("此卡牌尚未接入战斗结算：%s" % card_id)
		return
	var cost := _Cards.cost_of(card_id)
	if _ap < cost:
		return
	var foe: Variant = _foe_by_target(target)
	if _card_needs_target(card_id) and foe == null:
		_say("请选择存活的敌人")
		return
	_hand.remove_at(index)
	_ap -= cost
	# 消耗牌进消耗堆；常规牌进弃牌堆。抽牌堆空则洗弃牌重抽。
	if _Cards.is_exhaust(card_id):
		_exhaust.append(card)
	else:
		_discard.append(card)
	if card_id == "guard":
		_hero["block"] = int(_hero["block"]) + GUARD
		_say("防御")
		return
	if card_id == "ap_boost":
		_ap = mini(AP_MAX, _ap + 1)
		_say("AP +1")
		return
	_say(str(_Cards.info(card_id)["name"]))
	_last_player_hits.clear()
	if card_id == "court_blade":
		for i in 4:
			if int(foe["hp"]) <= 0:
				break
			_deal_attack(foe, 2, _hero["statuses"], foe["statuses"], 0.0, i == 0)
	else:
		_deal_attack(foe, STRIKE, _hero["statuses"], foe["statuses"], 0.0, true)
		if card_id == "armor_break_strike":
			foe["statuses"]["vulnerable"] = 1
	_check_win()


func cast_execute(target: String) -> void:
	if _result != "" or _outcome != "":
		return
	if not _execute_equipped():
		_say("未携带斩杀")
		return
	var cost := _skill_cost()
	if _ap < cost:
		return
	var foe: Variant = _foe_by_target(target)
	if foe == null:
		return
	_ap -= cost
	_skill_markup += 1
	_skill_used_this_turn = true
	_just_cast = true
	var low := int(foe["hp"]) * 100 < int(foe["max_hp"]) * 50
	_say("斩杀")
	_last_player_hits.clear()
	# 低血：百分比增伤加法区 +50%（基础 10 → 结算 15），不是另写固定伤害。
	var pct := EXECUTE_LOW_PCT if low else 0.0
	_deal_attack(foe, EXECUTE_HIT, _hero["statuses"], foe["statuses"], pct, true)
	_check_win()


func take_enemy_events() -> Array[Dictionary]:
	var events := _last_enemy_events.duplicate(true)
	_last_enemy_events.clear()
	return events


func take_player_hits() -> Array[Dictionary]:
	var hits := _last_player_hits.duplicate(true)
	_last_player_hits.clear()
	return hits


func _has_passive(skill_id: String) -> bool:
	# 我方被眩晕时被动无效（见战斗底层必读）
	if int(_hero["statuses"].get("stun", 0)) > 0:
		return false
	for member in _party:
		for skill in member["skills"]:
			if str(skill["id"]) == skill_id and bool(skill["on"]):
				return true
	return false


func end_turn() -> void:
	if _result != "" or _outcome != "" or _enemies.is_empty():
		return
	_last_enemy_events.clear()
	_relax_skill()
	if not _any_living():
		return
	for foe in _enemies:
		if int(foe["hp"]) <= 0:
			continue
		foe["block"] = 0
		var statuses: Dictionary = foe["statuses"]
		if int(statuses.get("stun", 0)) > 0:
			_tick(statuses, "stun")
			_say("%s这一下没动。" % str(foe["name"]))
		else:
			var actions: Array = foe["intent"]
			for action in actions:
				if _result != "":
					break
				_act(foe, action)
		_tick(statuses, "vulnerable")
		_tick(statuses, "weak")
		foe["turn"] = int(foe["turn"]) + 1
		foe["phase"] = int(foe["phase"]) + 1
		if _result != "":
			break
	_roll_all_intents()
	if _result == "":
		_begin_turn(false)


func flee() -> void:
	_outcome = "flee"


func smite(include_leader := false) -> void:
	# 默认保留旧测试语义：小怪一刀倒下，头目不吃；战斗按钮显式传入 true。
	if _enemies.is_empty() or _result != "" or _outcome != "":
		return
	if _leader_fight and not include_leader:
		return
	for foe in _enemies:
		if int(foe["hp"]) <= 0:
			continue
		foe["block"] = 0
		_hurt(foe, int(foe["hp"]))
	_check_win()


func view() -> Dictionary:
	if _enemies.is_empty():
		return {"result": _outcome, "error": "没有战斗"}
	var cast := "execute" if _just_cast else ""
	_just_cast = false
	var skills: Array = []
	for card in _hand:
		skills.append(_card_view(card))
	var enemy_views: Array = []
	for foe in _enemies:
		enemy_views.append(_foe_view(foe))
	var primary: Dictionary = enemy_views[0]
	for item in enemy_views:
		if int(item.get("hp", 0)) > 0:
			primary = item
			break
	var reward_gold := 120 if _sewer_encounter == "boss_rat" else (85 if _sewer_encounter == "elite_golem" else (28 if _sewer_encounter != "" else (45 if _leader_fight else (25 if _alley_fight else 15))))
	return {
		"result": _outcome if _outcome != "" else _result,
		"mode": "alley" if _alley_fight else "hound",
		"rewardGold": reward_gold,
		"ap": _ap,
		"turn": _turn,
		"party": _party_view(),
		"pile": {"draw": _draw.size(), "discard": _discard.size(), "exhaust": _exhaust.size()},
		"piles": {
			"draw": _pile_view(_draw, true),
			"discard": _pile_view(_discard, false),
			"exhaust": _pile_view(_exhaust, false),
		},
		"unit": {
			"name": "卡兹",
			"hp": _hero["hp"],
			"maxHp": _hero["max_hp"],
			"block": _hero["block"],
			"statuses": _status_list(_hero),
			"active": "斩杀",
			"activeAp": _skill_cost(),
			"activeBase": EXECUTE_AP,
			"activeRaised": _skill_markup > 0,
			"activeText": "物理伤害 10；目标生命低于 50% 时百分比增伤 +50%。每放一次费用 +1；本回合未放则回合结束降 1 费，最低回到 2。",
			# 血怒定义见战斗底层必读；序章界面暂不展示。
			"passive": "",
			"passiveText": "",
		},
		"enemy": primary,
		"enemies": enemy_views,
		"skills": skills,
		"cast": cast,
		"log": _log,
	}


func _execute_equipped() -> bool:
	for member in _party:
		if str(member["id"]) != "kaz":
			continue
		for skill in member["skills"]:
			if str(skill["id"]) == "execute" and bool(skill["on"]):
				return true
	return false


func _party_view() -> Array[Dictionary]:
	var members: Array[Dictionary] = []
	for member in _party:
		var skills: Array[Dictionary] = []
		for skill in member["skills"]:
			if not bool(skill["on"]):
				continue
			var active := str(skill["id"]) == "execute"
			skills.append({
				"id": skill["id"], "name": skill["name"], "detail": skill["detail"],
				"active": active, "ap": _skill_cost() if active else 0,
				"can": active and _ap >= _skill_cost() and _result == "" and _outcome == "",
			})
		members.append({
			"id": member["id"], "name": member["name"], "art": member["art"],
			"skillSlots": member["skill_slots"], "skills": skills,
		})
	return members


func _pile_view(pile: Array, hide_order := false) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for card in pile:
		var item := _card_view(card)
		# 牌堆检视仅作展示，保持卡面清晰高亮不灰显
		item["can"] = true
		cards.append(item)
	if hide_order:
		# 牌库不暴露真实抽牌顺序，按费用与卡牌 id 整齐归类展示
		cards.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var ap_a := int(a.get("ap", 0))
			var ap_b := int(b.get("ap", 0))
			if ap_a != ap_b:
				return ap_a < ap_b
			return str(a.get("id", "")) < str(b.get("id", ""))
		)
	return cards


func _foe_view(foe: Dictionary) -> Dictionary:
	return {
		"uid": foe["uid"],
		"name": foe["name"],
		"row": foe.get("row", "front"),
		"hp": maxi(int(foe["hp"]), 0),
		"maxHp": foe["max_hp"],
		"block": foe["block"],
		"intent": _intent_line(foe),
		"intentItems": _intent_items(foe),
		"statuses": _status_list(foe),
		"alive": int(foe["hp"]) > 0,
		"art": str(foe.get("art", "")),
		"artSize": foe.get("art_size", Vector2.ZERO),
	}


func _begin_turn(first: bool) -> void:
	_turn += 1
	if not first:
		_hero["block"] = 0
		_apply_poison_tick()
		if _result != "":
			return
	_ap = AP_START if first else maxi(0, mini(AP_MAX, _ap + AP_REGEN))
	# 开局抽 4；之后每回合抽 2。手里的牌留着，满 6 张就不再抽；回合结束不自动弃牌。
	_pull(OPENING_DRAW if first else TURN_DRAW)


func _apply_poison_tick() -> void:
	var statuses: Dictionary = _hero["statuses"]
	var n := int(statuses.get("poison", 0))
	if n <= 0:
		return
	_say("中毒 %d" % n)
	_hurt(_hero, n)
	_tick(statuses, "poison")


func _pull(count: int) -> void:
	var room := HAND_MAX - _hand.size()
	var n := mini(count, maxi(0, room))
	for i in n:
		if _draw.is_empty():
			if _discard.is_empty():
				break
			_draw.append_array(_rng.shuffle(_discard))
			_discard = []
		_hand.append(_draw.pop_back())


func _foe_by_target(target: String) -> Variant:
	if not target.begins_with("e"):
		return null
	var uid := target.substr(1).to_int()
	for foe in _enemies:
		if int(foe["uid"]) == uid and int(foe["hp"]) > 0:
			return foe
	return null


func _living_enemy() -> Variant:
	for foe in _enemies:
		if int(foe["hp"]) > 0:
			return foe
	return null


func _any_living() -> bool:
	return _living_enemy() != null


func _check_win() -> void:
	if _result != "":
		return
	if not _any_living():
		_result = "win"


func _skill_cost() -> int:
	return EXECUTE_AP + _skill_markup


func _relax_skill() -> void:
	if not _skill_used_this_turn:
		_skill_markup = maxi(0, _skill_markup - 1)
	_skill_used_this_turn = false


func _act(actor: Dictionary, action: Dictionary) -> void:
	var kind := str(action.get("kind", ""))
	if kind == "attack":
		var times := int(action.get("times", 1))
		var total_hp_dmg := 0
		var total_blocked := 0
		var total_parry := 0
		for i in times:
			if _result != "":
				break
			var incoming := _foe_damage(actor, int(action["amount"]))
			# 伊兰被动「招架姿态」：被攻击时先 +1 剑意，再按当前剑意层数减少本次伤害（每层 -1）
			if _has_passive("parry_stance"):
				var h_st: Dictionary = _hero["statuses"]
				var next_intent := int(h_st.get("sword_intent", 0)) + 1
				h_st["sword_intent"] = next_intent
				var parry_cut := mini(incoming, next_intent)
				incoming = maxi(0, incoming - parry_cut)
				total_parry += parry_cut
			var hp_before := int(_hero["hp"])
			var blk_before := int(_hero["block"])
			_hurt(_hero, incoming)
			total_hp_dmg += hp_before - int(_hero["hp"])
			total_blocked += blk_before - int(_hero["block"])
		_last_enemy_events.append({
			"uid": int(actor["uid"]),
			"kind": "attack",
			"hpDamage": total_hp_dmg,
			"blocked": total_blocked,
			"parryReduced": total_parry,
			"swordIntent": int(_hero["statuses"].get("sword_intent", 0)),
			"heroHp": int(_hero["hp"]),
			"heroBlock": int(_hero["block"]),
		})
		return
	if kind == "block":
		var amount := int(action["amount"])
		var allies := str(action.get("targets", "")) == "allies"
		if allies:
			var any := false
			for foe in _enemies:
				if int(foe["hp"]) <= 0:
					continue
				if foe == actor:
					continue
				foe["block"] = int(foe["block"]) + amount
				any = true
			if any:
				_say("同伴护甲 +%d" % amount)
		else:
			actor["block"] = int(actor["block"]) + amount
		_last_enemy_events.append({
			"uid": int(actor["uid"]),
			"kind": "block",
			"amount": amount,
			"allies": allies,
		})
		return
	if kind == "poison":
		var statuses: Dictionary = _hero["statuses"]
		var add := int(action.get("amount", 0))
		statuses["poison"] = int(statuses.get("poison", 0)) + add
		_say("上毒 %d" % add)
		_last_enemy_events.append({
			"uid": int(actor["uid"]),
			"kind": "poison",
			"amount": add,
			"heroHp": int(_hero["hp"]),
			"heroBlock": int(_hero["block"]),
		})
		return
	if kind == "buff" and str(action.get("status", "")) == "strength":
		var statuses2: Dictionary = actor["statuses"]
		var add_str := int(action["amount"])
		statuses2["strength"] = int(statuses2.get("strength", 0)) + add_str
		_say("力量 +%d" % add_str)
		_last_enemy_events.append({
			"uid": int(actor["uid"]),
			"kind": "buff",
			"amount": add_str,
		})


func _foe_damage(actor: Dictionary, amount: int) -> int:
	# 敌人打我方：同样走「百分比增伤加法 → 减伤乘法 → 固定值」。
	return _resolve_damage(amount, actor["statuses"], _hero["statuses"], 0.0)


## 我方攻击结算入口（技能触发后再结算每次攻击，由调用方分段）。
func _deal_attack(foe: Dictionary, base: int, atk_st: Dictionary, def_st: Dictionary, extra_pct := 0.0, consume_intent := true) -> void:
	var intent_bonus := 0
	if consume_intent:
		intent_bonus = int(atk_st.get("sword_intent", 0))
		if intent_bonus > 0:
			atk_st.erase("sword_intent")
	var hp_before := int(foe["hp"])
	var blk_before := int(foe["block"])
	var final_dmg := _resolve_damage(base, atk_st, def_st, extra_pct, intent_bonus)
	_hurt(foe, final_dmg)
	_last_player_hits.append({
		"uid": int(foe["uid"]),
		"damage": hp_before - int(foe["hp"]),
		"blocked": blk_before - int(foe["block"]),
		"hpAfter": maxi(0, int(foe["hp"])),
		"blockAfter": int(foe["block"]),
		"killed": int(foe["hp"]) <= 0,
	})


## 增伤加法、减伤乘法、先百分比再固定值；最后由 _hurt 扣护甲。
func _resolve_damage(base: int, atk_st: Dictionary, def_st: Dictionary, extra_pct := 0.0, extra_flat := 0) -> int:
	var pct_add := extra_pct
	if int(def_st.get("vulnerable", 0)) > 0:
		pct_add += VULN_PCT
	var dmg := float(base) * (1.0 + pct_add)
	if int(atk_st.get("weak", 0)) > 0:
		dmg *= WEAK_MULT
	# 固定加伤：力量、剑意等；固定减伤以后在此追加。
	dmg += float(int(atk_st.get("strength", 0)) + extra_flat)
	return maxi(0, int(floor(dmg + 0.0001)))


func _hurt(target: Dictionary, amount: int) -> void:
	if int(target["hp"]) <= 0:
		return
	var left := maxi(0, amount)
	var blocked := mini(int(target["block"]), left)
	target["block"] = int(target["block"]) - blocked
	left -= blocked
	var lost := mini(int(target["hp"]), left)
	target["hp"] = int(target["hp"]) - lost
	if int(target["hp"]) <= 0 and target == _hero:
		_result = "lose"


func _tick(statuses: Dictionary, status: String) -> void:
	var n := int(statuses.get(status, 0)) - 1
	if n <= 0:
		statuses.erase(status)
	else:
		statuses[status] = n


func _roll_all_intents() -> void:
	for foe in _enemies:
		_roll_intent(foe)


func _roll_intent(foe: Dictionary) -> void:
	if int(foe["hp"]) <= 0:
		foe["intent"] = []
		return
	if _sewer_encounter != "":
		_roll_sewer_intent(foe)
		return
	if _alley_fight:
		_roll_alley_intent(foe)
		return
	var turn: int = foe["turn"]
	if _leader_fight:
		# 两下各 8，接着护甲 +2 且力量 +1，再打 10，然后重复。
		var step := ((turn % 3) + 3) % 3
		if step == 0:
			foe["intent"] = [{"kind": "attack", "amount": 8, "times": 2}]
		elif step == 1:
			foe["intent"] = [
				{"kind": "block", "amount": 2},
				{"kind": "buff", "status": "strength", "amount": 1},
			]
		else:
			foe["intent"] = [{"kind": "attack", "amount": 10}]
		return
	# 打 12、加 6 点护甲、打 10、力量 +3，然后重复。力量留着，下一轮的攻击会更高。
	var step4 := ((turn % 4) + 4) % 4
	if step4 == 0:
		foe["intent"] = [{"kind": "attack", "amount": 12}]
	elif step4 == 1:
		foe["intent"] = [{"kind": "block", "amount": 6}]
	elif step4 == 2:
		foe["intent"] = [{"kind": "attack", "amount": 10}]
	else:
		foe["intent"] = [{"kind": "buff", "status": "strength", "amount": 3}]


func _roll_alley_intent(foe: Dictionary) -> void:
	var phase := int(foe.get("phase", 0))
	if int(foe["uid"]) == 2:
		# 攻击 4×2 → 同伴 +5 护甲
		if phase % 2 == 0:
			foe["intent"] = [{"kind": "attack", "amount": 4, "times": 2}]
		else:
			foe["intent"] = [{"kind": "block", "amount": 5, "targets": "allies"}]
		return
	# 另两名黑衣人：攻击 5 → 上毒 2 → 力量 +1
	var step := ((phase % 3) + 3) % 3
	if step == 0:
		foe["intent"] = [{"kind": "attack", "amount": 5}]
	elif step == 1:
		foe["intent"] = [{"kind": "poison", "amount": 2}]
	else:
		foe["intent"] = [{"kind": "buff", "status": "strength", "amount": 1}]


func _roll_sewer_intent(foe: Dictionary) -> void:
	var ai := str(foe.get("ai", "plague_rat"))
	var phase := int(foe.get("phase", 0))
	match ai:
		"plague_rat":
			# 啃咬 7 → 毒牙上毒 3 → 敏捷连咬 4×2
			var s := ((phase % 3) + 3) % 3
			if s == 0:
				foe["intent"] = [{"kind": "attack", "amount": 7}]
			elif s == 1:
				foe["intent"] = [{"kind": "poison", "amount": 3}]
			else:
				foe["intent"] = [{"kind": "attack", "amount": 4, "times": 2}]
		"sewer_ooze":
			# 腐泥护甲 7 + 上毒 2 → 沉重拍击 9
			if phase % 2 == 0:
				foe["intent"] = [{"kind": "block", "amount": 7}, {"kind": "poison", "amount": 2}]
			else:
				foe["intent"] = [{"kind": "attack", "amount": 9}]
		"gloom_bat":
			# 利爪连扑 4×2 → 尖啸力量 +2 + 打击 5
			if phase % 2 == 0:
				foe["intent"] = [{"kind": "attack", "amount": 4, "times": 2}]
			else:
				foe["intent"] = [{"kind": "buff", "status": "strength", "amount": 2}, {"kind": "attack", "amount": 5}]
		"sludge_golem":
			# 支线精英·腐淤铁栅巨像：铁栅固守(甲 10 + 力 +2) → 石柱重砸 14 → 毒泥拍击(8 + 毒 3)
			var sg := ((phase % 3) + 3) % 3
			if sg == 0:
				foe["intent"] = [{"kind": "block", "amount": 10}, {"kind": "buff", "status": "strength", "amount": 2}]
			elif sg == 1:
				foe["intent"] = [{"kind": "attack", "amount": 14}]
			else:
				foe["intent"] = [{"kind": "attack", "amount": 8}, {"kind": "poison", "amount": 3}]
		"boss_rat":
			# 主线 BOSS·魔化巨鼠王：双爪连裂 7×2 → 魔晶狂嚎(甲 8 + 力 +2) → 毒尾重扫(11 + 毒 4)
			var sb := ((phase % 3) + 3) % 3
			if sb == 0:
				foe["intent"] = [{"kind": "attack", "amount": 7, "times": 2}]
			elif sb == 1:
				foe["intent"] = [{"kind": "block", "amount": 8}, {"kind": "buff", "status": "strength", "amount": 2}]
			else:
				foe["intent"] = [{"kind": "attack", "amount": 11}, {"kind": "poison", "amount": 4}]
		_:
			foe["intent"] = [{"kind": "attack", "amount": 7}]


func _status_list(body: Dictionary) -> Array:
	var out: Array = []
	var statuses: Dictionary = body["statuses"]
	for id in statuses:
		var n := int(statuses[id])
		if n > 0:
			out.append({"id": str(id), "n": n})
	return out


func _intent_items(foe: Dictionary) -> Array[Dictionary]:
	# 结构化意图条目，供战斗 UI 以图标+精简数值渲染，减少界面常驻文字
	var items: Array[Dictionary] = []
	if int(foe["hp"]) <= 0:
		return items
	var actions: Array = foe["intent"]
	for action in actions:
		var kind := str(action.get("kind", ""))
		if kind == "attack":
			var dmg := _foe_damage(foe, int(action["amount"]))
			var times := int(action.get("times", 1))
			if times > 1:
				items.append({"icon": "multi_hit", "text": "%d×%d" % [dmg, times], "tip": "多段攻击 %d×%d" % [dmg, times]})
			else:
				items.append({"icon": "attack", "text": str(dmg), "tip": "攻击 %d" % dmg})
		elif kind == "block":
			var amt := int(action["amount"])
			var tip := ("同伴护甲 +%d" if str(action.get("targets", "")) == "allies" else "格挡 +%d") % amt
			items.append({"icon": "guard", "text": str(amt), "tip": tip})
		elif kind == "poison":
			var amt := int(action["amount"])
			items.append({"icon": "poison", "text": str(amt), "tip": "上毒 %d" % amt})
		elif kind == "buff" and str(action.get("status", "")) == "strength":
			var amt := int(action["amount"])
			items.append({"icon": "execute", "text": "+%d" % amt, "tip": "力量 +%d" % amt})
	return items


func _intent_line(foe: Dictionary) -> String:
	if int(foe["hp"]) <= 0:
		return ""
	var parts: Array[String] = []
	var actions: Array = foe["intent"]
	for action in actions:
		var kind := str(action.get("kind", ""))
		if kind == "attack":
			var times := int(action.get("times", 1))
			var mark := "×%d" % times if times > 1 else ""
			parts.append("攻击 %d%s" % [_foe_damage(foe, int(action["amount"])), mark])
		elif kind == "block":
			if str(action.get("targets", "")) == "allies":
				parts.append("护甲 %d" % int(action["amount"]))
			else:
				parts.append("格挡 %d" % int(action["amount"]))
		elif kind == "poison":
			parts.append("上毒 %d" % int(action["amount"]))
		elif kind == "buff" and str(action.get("status", "")) == "strength":
			parts.append("力量 %d" % int(action["amount"]))
	return " ".join(parts)


func _card_view(card: Dictionary) -> Dictionary:
	var id := str(card.get("id", card["kind"]))
	var info := _Cards.info(id)
	var needs := _card_needs_target(id)
	var supported := _card_supported(id)
	var effect := str(info.get("effect", "未定义卡牌"))
	var desc := effect + ("。（尚未接入战斗结算）" if not supported else "")
	var bucket := _Cards.function_bucket(id)
	var type_name := {"damage": "攻击", "defense": "防御", "ailment": "状态", "support": "辅助"}
	var short_effects := {
		"strike": "伤害 6", "strike_zero": "伤害 6", "guard": "护甲 5",
		"armor_break_strike": "伤害 6\n易伤 1", "court_blade": "伤害 2 × 4", "ap_boost": "AP +1",
	}
	var is_ex := _Cards.is_exhaust(id)
	return {
		"uid": card["uid"],
		"id": id,
		"name": str(info.get("name", id)),
		"ap": _Cards.cost_of(id),
		"desc": desc,
		"typeLine": str(type_name.get(bucket, "其他")) + (" · 单体" if needs else " · 自身") + (" · 消耗" if is_ex else ""),
		"effect": str(short_effects.get(id, "尚未接入")),
		"art": id,
		"bucket": bucket,
		"exhaust": is_ex,
		"needsTarget": needs,
		"can": supported and _result == "" and _outcome == "" and _ap >= _Cards.cost_of(id),
	}


func _card_supported(id: String) -> bool:
	# 未接入的目录牌明确禁用，不再伪装成打击／防御。
	return id in ["strike", "strike_zero", "guard", "armor_break_strike", "court_blade", "ap_boost"]


func _card_needs_target(id: String) -> bool:
	return id not in ["guard", "ap_boost", "inspire", "shield_wall", "shield_reflect", "thousand_blades"]


func _say(line: String) -> void:
	_log.append(line)
	if _log.size() > 5:
		_log = _log.slice(-5)
