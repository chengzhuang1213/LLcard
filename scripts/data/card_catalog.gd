class_name CardCatalog
extends RefCounted

const DECK_SIZE := 20
const MAX_COPIES_PER_CARD := 2

const MINION_CARDS: Array[Dictionary] = [
	{"id": "stage_helper", "type": "minion", "name": "舞台助理", "cost": 1, "attack": 1, "health": 2},
	{"id": "eager_rookie", "type": "minion", "name": "热情新人", "cost": 1, "attack": 2, "health": 1},
	{"id": "practice_guard", "type": "minion", "name": "练习守卫", "cost": 1, "attack": 0, "health": 3},
	{"id": "reckless_lead", "type": "minion", "name": "冒进领舞", "cost": 1, "attack": 2, "health": 1},
	{"id": "steady_performer", "type": "minion", "name": "稳健表演者", "cost": 2, "attack": 2, "health": 3},
	{"id": "sharp_dancer", "type": "minion", "name": "利落舞者", "cost": 2, "attack": 3, "health": 2},
	{"id": "spotlight_striker", "type": "minion", "name": "聚光突击手", "cost": 2, "attack": 4, "health": 1},
	{"id": "backstage_keeper", "type": "minion", "name": "后台守护者", "cost": 2, "attack": 1, "health": 4},
	{"id": "center_ace", "type": "minion", "name": "中心王牌", "cost": 3, "attack": 5, "health": 3},
	{"id": "ensemble_anchor", "type": "minion", "name": "合演支柱", "cost": 3, "attack": 3, "health": 5},
	{"id": "balanced_star", "type": "minion", "name": "全能之星", "cost": 3, "attack": 4, "health": 4},
	{"id": "grand_challenger", "type": "minion", "name": "华丽挑战者", "cost": 4, "attack": 6, "health": 4},
	{"id": "unyielding_senior", "type": "minion", "name": "不屈前辈", "cost": 4, "attack": 4, "health": 6},
	{"id": "festival_headliner", "type": "minion", "name": "庆典主角", "cost": 5, "attack": 6, "health": 6},
	{"id": "arena_guardian", "type": "minion", "name": "会场守护者", "cost": 6, "attack": 6, "health": 8},
	{"id": "legendary_finale", "type": "minion", "name": "传奇终演者", "cost": 7, "attack": 8, "health": 8},
]

const SPELL_CARDS: Array[Dictionary] = [
	{"id": "flash_of_inspiration", "type": "spell", "name": "灵感迸发", "cost": 1, "crystal_cost": 1, "effect": "draw", "amount": 2, "target": "none", "text": "抽2张牌。"},
	{"id": "forced_exit", "type": "spell", "name": "强制退场", "cost": 3, "crystal_cost": 1, "effect": "bounce", "target": "any_minion", "text": "将一个随从移回其拥有者手牌。"},
	{"id": "rhythm_disruption", "type": "spell", "name": "节奏干扰", "cost": 2, "crystal_cost": 1, "effect": "weaken", "amount": 2, "target": "any_minion", "text": "使一个随从永久失去2点攻击（最低为0）。"},
	{"id": "precise_beat", "type": "spell", "name": "精准节拍", "cost": 2, "crystal_cost": 1, "effect": "damage", "amount": 3, "target": "any_minion", "text": "对一个随从造成3点伤害。"},
	{"id": "curtain_call_aftershock", "type": "spell", "name": "谢幕余波", "cost": 4, "crystal_cost": 2, "effect": "area_damage", "amount": 2, "target": "none", "text": "对所有随从造成2点伤害。"},
]

const CLASS_CARDS: Array[Dictionary] = [
	{"id": "discipline_committee", "type": "minion", "class_id": "eli", "name": "纪律委员", "cost": 2, "attack": 2, "health": 2, "vanguard": "buff_other_attack", "amount": 1, "text": "先锋：使另一个攻击最高的友方随从获得+1攻击。"},
	{"id": "lead_performer", "type": "minion", "class_id": "eli", "name": "首席领舞", "cost": 4, "attack": 4, "health": 4, "vanguard": "buff_other_attack", "amount": 2, "text": "先锋：使另一个攻击最高的友方随从获得+2攻击。"},
	{"id": "perfect_conductor", "type": "minion", "class_id": "eli", "name": "完美指挥", "cost": 2, "attack": 2, "health": 2, "vanguard": "grant_turn_summon_buff", "amount": 1, "text": "先锋：本回合此后召唤的友方随从获得+1/+1。"},
	{"id": "strict_training", "type": "spell", "class_id": "eli", "name": "严格训练", "cost": 1, "crystal_cost": 1, "effect": "buff", "attack_amount": 2, "health_amount": 2, "target": "friendly_minion", "text": "使一个友方随从获得+2/+2。"},
	{"id": "perfect_formation", "type": "spell", "class_id": "eli", "name": "完美阵型", "cost": 3, "crystal_cost": 2, "effect": "group_buff", "attack_amount": 1, "health_amount": 1, "target": "none", "text": "使所有友方随从获得+1/+1。"},
	{"id": "focused_drill", "type": "spell", "class_id": "eli", "name": "集中训练", "cost": 2, "crystal_cost": 1, "effect": "buff", "attack_amount": 3, "health_amount": 0, "target": "friendly_minion", "text": "使一个友方随从获得+3攻击。"},
	{"id": "endurance_drill", "type": "spell", "class_id": "eli", "name": "体能训练", "cost": 2, "crystal_cost": 1, "effect": "buff", "attack_amount": 0, "health_amount": 4, "target": "friendly_minion", "text": "使一个友方随从获得+4生命。"},
	{"id": "ace_coaching", "type": "spell", "class_id": "eli", "name": "王牌指导", "cost": 4, "crystal_cost": 2, "effect": "buff", "attack_amount": 4, "health_amount": 4, "target": "friendly_minion", "text": "使一个友方随从获得+4/+4。"},

	{"id": "little_demon_familiar", "type": "minion", "class_id": "yoshiko", "name": "小恶魔使魔", "cost": 2, "attack": 4, "health": 2, "vanguard": "self_damage", "amount": 1, "text": "先锋：对己方英雄造成1点伤害。"},
	{"id": "black_feather_mage", "type": "minion", "class_id": "yoshiko", "name": "黑羽术士", "cost": 4, "attack": 3, "health": 4, "trigger": "after_spell_damage_enemy_hero", "amount": 1, "text": "每当你施放法术后，对敌方英雄造成1点伤害。"},
	{"id": "fallen_finale", "type": "minion", "class_id": "yoshiko", "name": "堕天终演者", "cost": 5, "attack": 5, "health": 7, "keywords": ["charge"], "vanguard": "discard_random_and_self_damage", "amount": 2, "text": "冲锋。先锋：随机丢弃1张手牌，并失去2点生命。"},
	{"id": "black_feather_pact", "type": "spell", "class_id": "yoshiko", "name": "黑羽契约", "cost": 2, "crystal_cost": 1, "effect": "self_damage_single", "self_amount": 2, "amount": 3, "target": "any_minion", "text": "对己方英雄造成2点伤害，再对一个随从造成3点伤害。"},
	{"id": "end_magic", "type": "spell", "class_id": "yoshiko", "name": "终焉魔法", "cost": 5, "crystal_cost": 2, "effect": "self_damage_enemy_area", "self_amount": 2, "amount": 4, "target": "none", "text": "对己方英雄造成2点伤害，再对所有敌方随从造成4点伤害。"},
	{"id": "fallen_spark", "type": "spell", "class_id": "yoshiko", "name": "堕天火花", "cost": 1, "crystal_cost": 1, "effect": "self_damage_enemy_hero", "self_amount": 1, "amount": 1, "target": "none", "text": "对己方英雄造成1点伤害，再对敌方英雄造成1点伤害。"},
	{"id": "sacrificial_curse", "type": "spell", "class_id": "yoshiko", "name": "献祭咒文", "cost": 2, "crystal_cost": 1, "effect": "sacrifice_damage_enemy_hero", "target": "friendly_minion", "text": "消灭一个友方随从，对敌方英雄造成等同于其攻击力的伤害。"},
	{"id": "dark_burst", "type": "spell", "class_id": "yoshiko", "name": "暗夜爆裂", "cost": 3, "crystal_cost": 2, "effect": "self_damage_single", "self_amount": 3, "amount": 6, "target": "any_minion", "text": "对己方英雄造成3点伤害，再对一个随从造成6点伤害。"},

	{"id": "caring_accompanist", "type": "minion", "class_id": "kotori", "name": "贴心伴奏", "cost": 2, "attack": 2, "health": 2, "vanguard": "heal_hero", "amount": 2, "text": "先锋：为己方英雄恢复2点生命。"},
	{"id": "gentle_center", "type": "minion", "class_id": "kotori", "name": "温柔中心", "cost": 4, "attack": 3, "health": 4, "trigger": "end_turn_heal_hero", "amount": 1, "text": "回合结束时，为己方英雄恢复1点生命。"},
	{"id": "healing_lead", "type": "minion", "class_id": "kotori", "name": "治愈系领唱", "cost": 3, "attack": 4, "health": 8, "vanguard": "self_damage_unit", "amount": 4, "trigger": "on_heal_gain_attack", "trigger_amount": 1, "text": "先锋：对自身造成4点伤害。每次实际获得治疗后，攻击力+1。"},
	{"id": "healing_melody", "type": "spell", "class_id": "kotori", "name": "治愈旋律", "cost": 1, "crystal_cost": 1, "effect": "heal", "amount": 5, "target": "friendly_character", "text": "为一个友方角色恢复5点生命。"},
	{"id": "regroup", "type": "spell", "class_id": "kotori", "name": "重整状态", "cost": 3, "crystal_cost": 2, "effect": "heal_all_friendly_minions", "target": "none", "text": "使所有友方随从恢复至满生命。"},
	{"id": "short_rest", "type": "spell", "class_id": "kotori", "name": "小憩片刻", "cost": 1, "crystal_cost": 1, "effect": "heal", "amount": 4, "target": "friendly_hero", "text": "为己方英雄恢复4点生命。"},
	{"id": "mutual_support", "type": "spell", "class_id": "kotori", "name": "互相扶持", "cost": 2, "crystal_cost": 1, "effect": "heal_all_friendly_minions_amount", "amount": 2, "target": "none", "text": "为所有友方随从恢复2点生命。"},
	{"id": "healing_rain", "type": "spell", "class_id": "kotori", "name": "治愈之雨", "cost": 4, "crystal_cost": 2, "effect": "group_heal", "amount": 3, "target": "none", "text": "为己方英雄和所有友方随从恢复3点生命。"},
]

const CARDS: Array[Dictionary] = MINION_CARDS + SPELL_CARDS + CLASS_CARDS

const RECOMMENDED_DECKS := {
	"eli": [
		"stage_helper", "stage_helper",
		"eager_rookie", "eager_rookie",
		"steady_performer", "steady_performer",
		"sharp_dancer", "sharp_dancer",
		"discipline_committee", "discipline_committee",
		"perfect_conductor", "perfect_conductor",
		"balanced_star", "balanced_star",
		"lead_performer", "festival_headliner",
		"strict_training", "strict_training",
		"perfect_formation", "ace_coaching",
	],
	"yoshiko": [
		"eager_rookie", "eager_rookie",
		"reckless_lead", "reckless_lead",
		"spotlight_striker", "spotlight_striker",
		"little_demon_familiar", "little_demon_familiar",
		"black_feather_mage", "black_feather_mage",
		"center_ace", "fallen_finale",
		"black_feather_pact", "black_feather_pact",
		"fallen_spark", "fallen_spark",
		"sacrificial_curse", "sacrificial_curse",
		"dark_burst", "end_magic",
	],
	"kotori": [
		"steady_performer", "steady_performer",
		"backstage_keeper", "backstage_keeper",
		"ensemble_anchor", "ensemble_anchor",
		"caring_accompanist", "caring_accompanist",
		"gentle_center", "gentle_center",
		"healing_lead", "healing_lead",
		"healing_melody", "healing_melody",
		"regroup", "short_rest",
		"mutual_support", "mutual_support",
		"healing_rain", "healing_rain",
	],
}

static func all_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in CARDS:
		result.append(card.duplicate(true))
	return result

static func all_minions() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in MINION_CARDS:
		result.append(card.duplicate(true))
	return result

static func all_spells() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in SPELL_CARDS:
		result.append(card.duplicate(true))
	return result

static func all_class_cards(hero_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in CLASS_CARDS:
		if card.class_id == hero_id:
			result.append(card.duplicate(true))
	return result

static func available_cards(hero_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in MINION_CARDS + SPELL_CARDS:
		result.append(card.duplicate(true))
	result.append_array(all_class_cards(hero_id))
	return result

static func get_card(card_id: String) -> Dictionary:
	for card: Dictionary in CARDS:
		if card.id == card_id:
			return card.duplicate(true)
	return {}

static func recommended_deck(hero_id: String) -> Array[String]:
	var result: Array[String] = []
	var source: Array = RECOMMENDED_DECKS.get(hero_id, [])
	for card_id: String in source:
		result.append(card_id)
	return result

static func validate_selection(card_ids: Array[String], hero_id: String = "") -> String:
	if card_ids.size() != DECK_SIZE:
		return "测试牌组必须恰好选择%d张牌" % DECK_SIZE
	var copy_counts: Dictionary = {}
	for card_id: String in card_ids:
		var card := get_card(card_id)
		if card.is_empty():
			return "牌组包含未知卡牌"
		if card.has("class_id") and card.class_id != hero_id:
			return "牌组包含其他角色的职业卡"
		copy_counts[card_id] = int(copy_counts.get(card_id, 0)) + 1
		if int(copy_counts[card_id]) > MAX_COPIES_PER_CARD:
			return "同名牌最多只能选择%d张" % MAX_COPIES_PER_CARD
	return ""
