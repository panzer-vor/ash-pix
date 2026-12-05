class_name BattleCards
extends RefCounted

## 战斗卡牌目录（与 docs/战斗底层必读.md 同步）。
## 运行时以本表 id 为准；数值改动先改必读再改这里。

const DECK_MAX := 20
## 主卡组移出硬下限：可卸到此张数为止，不可更低。
const DECK_MIN := 15
const OPENING_STRIKE := 4
const OPENING_GUARD := 4

## 功能桶：伤害优先；防御为护甲／格挡类；其余按标签。
const DEFENSE_IDS := ["guard", "shield_wall", "shield_reflect"]

## id -> { name, rarity, cost, exhaust, tags, effect }
const CATALOG: Dictionary = {
	"strike": {"name": "打击", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["damage"], "effect": "物理伤害 6"},
	"guard": {"name": "防御", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["support"], "effect": "获得 5 点护甲"},
	"strike_zero": {"name": "打击-零", "rarity": "R", "cost": 0, "exhaust": false, "tags": ["damage"], "effect": "物理伤害 6"},
	"thousand_blades": {"name": "千刃", "rarity": "SR", "cost": 2, "exhaust": true, "tags": ["damage"], "effect": "打 6 下，每下 2 点，每下随机敌人"},
	"apply_vulnerable": {"name": "易伤", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["ailment"], "effect": "上 2 回合易伤"},
	"apply_weak": {"name": "虚弱", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["ailment"], "effect": "上 2 回合虚弱"},
	"armor_break_strike": {"name": "破甲打击", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["damage", "ailment"], "effect": "物理伤害 6，上 1 回合易伤"},
	"weak_strike": {"name": "虚弱打击", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["damage", "ailment"], "effect": "物理伤害 6，上 1 回合虚弱"},
	"inspire": {"name": "激励", "rarity": "SR", "cost": 1, "exhaust": false, "tags": ["support"], "effect": "力量 +2"},
	"shield_wall": {"name": "盾墙", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["support"], "effect": "获得 8 点护甲"},
	"court_blade": {"name": "宫廷剑术", "rarity": "R", "cost": 1, "exhaust": false, "tags": ["damage", "prologue"], "effect": "近战，打 4 下，每下 2 点"},
	"shield_bash": {"name": "盾击", "rarity": "R", "cost": 1, "exhaust": false, "tags": ["damage"], "effect": "造成等同于当前护甲值的伤害"},
	"shield_reflect": {"name": "盾反", "rarity": "R", "cost": 1, "exhaust": false, "tags": ["support"], "effect": "获得 6 点护甲，反弹本回合护甲格挡的伤害"},
	"beat_up": {"name": "殴打", "rarity": "N", "cost": 0, "exhaust": false, "tags": ["damage"], "effect": "伤害 4；本场每用一次殴打，伤害 +1"},
	"ap_boost": {"name": "ap回复", "rarity": "N", "cost": 0, "exhaust": true, "tags": ["support"], "effect": "获得 1 点 AP"},
	"poison_arrow": {"name": "毒箭", "rarity": "N", "cost": 1, "exhaust": false, "tags": ["damage"], "effect": "物理伤害 7，上 1 层中毒"},
}


static func info(id: String) -> Dictionary:
	if CATALOG.has(id):
		return CATALOG[id]
	return {}


static func is_exhaust(id: String) -> bool:
	var row: Dictionary = info(id)
	return bool(row.get("exhaust", false))


static func cost_of(id: String) -> int:
	return int(info(id).get("cost", 1))


static func function_bucket(card_id: String) -> String:
	var row: Dictionary = info(card_id)
	if row.is_empty():
		return "other"
	var tags: Array = row.get("tags", [])
	if tags.has("damage"):
		return "damage"
	if card_id in DEFENSE_IDS:
		return "defense"
	var effect := str(row.get("effect", ""))
	if tags.has("support") and effect.find("护甲") >= 0:
		return "defense"
	if tags.has("ailment"):
		return "ailment"
	if tags.has("support"):
		return "support"
	return "other"


static func rarity_rank(rarity: String) -> int:
	match rarity:
		"UR":
			return 0
		"SR":
			return 1
		"R":
			return 2
		"N":
			return 3
		_:
			return 4
