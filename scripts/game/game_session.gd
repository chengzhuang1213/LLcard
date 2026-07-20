class_name GameSession
extends RefCounted

const PLAYER := 0
const AI := 1
const MAX_HEALTH := 30
const MAX_MANA := 7
const MAX_BOARD := 5
const MAX_HAND := 8
const MAX_CRYSTALS := 3

var sides: Array[Dictionary] = []
var current_side := PLAYER
var first_side := PLAYER
var phase := "setup"
var winner := -2
var log: Array[String] = []
var draw_events: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var auto_side := -1
var auto_phase := ""

func setup(player_hero_id: String, ai_hero_id: String, player_card_ids: Array[String], seed_value: int = 0) -> void:
	assert(CardCatalog.validate_selection(player_card_ids, player_hero_id).is_empty())
	rng.seed = seed_value if seed_value != 0 else Time.get_ticks_usec()
	draw_events.clear()
	auto_side = -1
	auto_phase = ""
	sides = [
		_make_side(HeroCatalog.get_hero(player_hero_id), player_card_ids),
		_make_side(HeroCatalog.get_hero(ai_hero_id), _make_ai_deck(ai_hero_id)),
	]
	_shuffle(sides[PLAYER].deck)
	_shuffle(sides[AI].deck)
	first_side = rng.randi_range(PLAYER, AI)
	current_side = first_side
	if first_side == PLAYER:
		sides[AI].stardust = 5
	else:
		sides[PLAYER].stardust = 5
	for side_index in [PLAYER, AI]:
		for draw_index in 4:
			_draw_card(side_index, false)
	_ai_mulligan()
	phase = "mulligan"
	log.append("%s先手；后手获得5点星尘。" % sides[first_side].hero.name)

func _make_side(hero: Dictionary, card_ids: Array[String]) -> Dictionary:
	var deck: Array[Dictionary] = []
	for card_id: String in card_ids:
		deck.append(CardCatalog.get_card(card_id))
	return {
		"hero": hero,
		"health": MAX_HEALTH,
		"mana_max": 0,
		"mana": 0,
		"crystals": 0,
		"stardust": 0,
		"pending_stardust": 0,
		"deck": deck,
		"hand": [] as Array[Dictionary],
		"board": [] as Array[Dictionary],
		"fatigue": 0,
		"power_used": false,
		"summon_buff_attack": 0,
		"summon_buff_health": 0,
		"stats": {
			"drawn_by_card": {},
			"drawn_card_seen": {},
			"played_by_card": {},
			"turns_ended": 0,
			"mana_unspent": 0,
			"crystals_unspent": 0,
			"hero_power_uses": 0,
			"healing_uses": 0,
			"zero_heal_uses": 0,
			"overheal_amount": 0,
			"self_damage_deaths": 0,
			"core_combo_count": 0,
			"core_combo_achieved": false,
			"fatigue_damage": 0,
		},
	}

func _make_ai_deck(hero_id: String) -> Array[String]:
	return CardCatalog.recommended_deck(hero_id)

func confirm_player_mulligan(indices: Array[int]) -> void:
	if phase != "mulligan":
		return
	_mulligan(PLAYER, indices)
	phase = "battle"
	_start_turn(current_side)

func _ai_mulligan() -> void:
	_mulligan(AI, recommended_mulligan_indices(AI))

func recommended_mulligan_indices(side_index: int) -> Array[int]:
	var replace: Array[int] = []
	if side_index < 0 or side_index >= sides.size():
		return replace
	var side: Dictionary = sides[side_index]
	var hero_id := String(side.hero.id)
	var has_cheap_minion := false
	for card: Dictionary in side.hand:
		if card.type == "minion" and int(card.cost) <= 2:
			has_cheap_minion = true
	for index in side.hand.size():
		var card: Dictionary = side.hand[index]
		var keep := false
		match hero_id:
			"eli":
				keep = card.type == "minion" and int(card.cost) <= 2
			"yoshiko":
				keep = card.type == "minion" and (int(card.cost) <= 2 or (String(card.id) == "black_feather_mage" and has_cheap_minion))
			"kotori":
				keep = card.type == "minion" and (int(card.cost) <= 2 or String(card.id) == "healing_lead")
		if not keep:
			replace.append(index)
	return replace

func _mulligan(side_index: int, indices: Array[int]) -> void:
	var unique_indices: Array[int] = []
	for index: int in indices:
		if not unique_indices.has(index):
			unique_indices.append(index)
	unique_indices.sort()
	unique_indices.reverse()
	var returned: Array[Dictionary] = []
	for index: int in unique_indices:
		if index >= 0 and index < sides[side_index].hand.size():
			returned.append(sides[side_index].hand.pop_at(index))
	for card: Dictionary in returned:
		_draw_card(side_index, false)
	for card: Dictionary in returned:
		sides[side_index].deck.append(card)
	_shuffle(sides[side_index].deck)

func _shuffle(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var temporary = items[index]
		items[index] = items[swap_index]
		items[swap_index] = temporary

func _start_turn(side_index: int) -> void:
	if is_game_over():
		return
	var side := sides[side_index]
	side.mana_max = mini(MAX_MANA, int(side.mana_max) + 1)
	side.mana = side.mana_max
	side.power_used = false
	side.summon_buff_attack = 0
	side.summon_buff_health = 0
	_resolve_stardust(side_index)
	for unit: Dictionary in side.board:
		unit.can_attack = true
	_draw_card(side_index)
	if is_game_over():
		return
	log.append("%s的回合开始（%d/%d费用）。" % [side.hero.name, side.mana, side.mana_max])

func _draw_card(side_index: int, apply_fatigue: bool = true) -> void:
	var side := sides[side_index]
	if side.deck.is_empty():
		if apply_fatigue:
			side.fatigue += 1
			side.health -= side.fatigue
			side.stats.fatigue_damage += int(side.fatigue)
			log.append("%s受到%d点疲劳伤害。" % [side.hero.name, side.fatigue])
			_check_hero_deaths()
		return
	var card: Dictionary = side.deck.pop_front()
	_increment_card_stat(side_index, "drawn_by_card", String(card.id))
	side.stats.drawn_card_seen[String(card.id)] = true
	if side.hand.size() >= MAX_HAND:
		log.append("%s手牌已满，%s被丢弃。" % [side.hero.name, card.name])
		return
	side.hand.append(card)
	draw_events.append({"side": side_index, "hero_id": String(side.hero.id)})

func _increment_card_stat(side_index: int, stat_name: String, card_id: String) -> void:
	var values: Dictionary = sides[side_index].stats[stat_name]
	values[card_id] = int(values.get(card_id, 0)) + 1

func _deal_self_damage(side_index: int, amount: int) -> void:
	var side: Dictionary = sides[side_index]
	var was_alive := int(side.health) > 0
	side.health -= maxi(0, amount)
	if was_alive and int(side.health) <= 0:
		side.stats.self_damage_deaths += 1

func _record_healing(side_index: int, attempted: int, restored: int) -> void:
	if attempted <= 0:
		return
	var stats: Dictionary = sides[side_index].stats
	stats.healing_uses += 1
	if restored <= 0:
		stats.zero_heal_uses += 1
	stats.overheal_amount += maxi(0, attempted - restored)

func _record_core_combo(side_index: int) -> void:
	sides[side_index].stats.core_combo_count += 1
	sides[side_index].stats.core_combo_achieved = true

func play_minion(side_index: int, hand_index: int, board_index: int = -1) -> bool:
	if not _can_act(side_index) or hand_index < 0 or hand_index >= sides[side_index].hand.size():
		return false
	var side := sides[side_index]
	if side.board.size() >= MAX_BOARD:
		return false
	var card: Dictionary = side.hand[hand_index]
	if card.type != "minion":
		return false
	if int(card.cost) > int(side.mana):
		return false
	var placement_index: int = side.board.size() if board_index == -1 else board_index
	if placement_index < 0 or placement_index > side.board.size():
		return false
	var received_summon_buff := int(side.summon_buff_attack) > 0 or int(side.summon_buff_health) > 0
	side.mana -= int(card.cost)
	side.hand.remove_at(hand_index)
	_increment_card_stat(side_index, "played_by_card", String(card.id))
	var has_charge := Array(card.get("keywords", [])).has("charge")
	var summoned_unit := {
		"id": card.id,
		"name": card.name,
		"cost": card.cost,
		"attack": card.attack,
		"health": card.health,
		"max_health": card.health,
		"can_attack": has_charge,
		"trigger": card.get("trigger", ""),
		"trigger_amount": card.get("trigger_amount", card.get("amount", 0)),
		"text": card.get("text", ""),
	}
	side.board.insert(placement_index, summoned_unit)
	var summoned: Dictionary = side.board[placement_index]
	if int(side.summon_buff_attack) > 0 or int(side.summon_buff_health) > 0:
		summoned.attack += int(side.summon_buff_attack)
		summoned.health += int(side.summon_buff_health)
		summoned.max_health += int(side.summon_buff_health)
	if received_summon_buff and String(side.hero.id) == "eli":
		_record_core_combo(side_index)
	log.append("%s召唤%s（%d/%d）。" % [side.hero.name, card.name, card.attack, card.health])
	_resolve_vanguard(side_index, placement_index, card)
	_check_hero_deaths()
	return true

func _resolve_vanguard(side_index: int, summoned_index: int, card: Dictionary) -> void:
	match String(card.get("vanguard", "")):
		"buff_other_attack":
			var target_index := -1
			for index in sides[side_index].board.size():
				if index == summoned_index:
					continue
				if target_index == -1 or int(sides[side_index].board[index].attack) > int(sides[side_index].board[target_index].attack):
					target_index = index
			if target_index >= 0:
				sides[side_index].board[target_index].attack += int(card.amount)
		"self_damage":
			_deal_self_damage(side_index, int(card.amount))
		"heal_hero":
			var restored := _heal_hero(side_index, int(card.amount))
			_record_healing(side_index, int(card.amount), restored)
		"self_damage_unit":
			if summoned_index >= 0 and summoned_index < sides[side_index].board.size():
				sides[side_index].board[summoned_index].health -= int(card.amount)
				_cleanup_deaths()
		"grant_turn_summon_buff":
			sides[side_index].summon_buff_attack += int(card.amount)
			sides[side_index].summon_buff_health += int(card.amount)
		"discard_random_and_self_damage":
			_deal_self_damage(side_index, int(card.amount))
			if not sides[side_index].hand.is_empty():
				var discard_index := rng.randi_range(0, sides[side_index].hand.size() - 1)
				var discarded: Dictionary = sides[side_index].hand.pop_at(discard_index)
				log.append("%s随机丢弃了%s。" % [sides[side_index].hero.name, discarded.name])

func can_play_card(side_index: int, hand_index: int) -> bool:
	return bool(card_playability(side_index, hand_index).playable)

func card_playability(side_index: int, hand_index: int) -> Dictionary:
	if not _can_act(side_index) or hand_index < 0 or hand_index >= sides[side_index].hand.size():
		return {"playable": false, "reason": "现在不能操作这张牌"}
	var side := sides[side_index]
	var card: Dictionary = side.hand[hand_index]
	if int(card.cost) > int(side.mana):
		return {"playable": false, "reason": "费用不足"}
	if card.type == "minion":
		if side.board.size() >= MAX_BOARD:
			return {"playable": false, "reason": "战场已满"}
		return {"playable": true, "reason": ""}
	if int(card.crystal_cost) > int(side.crystals):
		return {"playable": false, "reason": "水晶不足"}
	match String(card.target):
		"friendly_minion":
			if side.board.is_empty():
				return {"playable": false, "reason": "没有可选的友方随从"}
		"any_minion":
			if sides[PLAYER].board.is_empty() and sides[AI].board.is_empty():
				return {"playable": false, "reason": "场上没有可选随从"}
	return {"playable": true, "reason": ""}

func hero_power_playability(side_index: int) -> Dictionary:
	if not _can_act(side_index):
		return {"playable": false, "reason": "现在不是该角色的回合"}
	var side := sides[side_index]
	if bool(side.power_used):
		return {"playable": false, "reason": "本回合已经使用过英雄技能"}
	if int(side.mana) < 1:
		return {"playable": false, "reason": "费用不足"}
	match String(side.hero.id):
		"eli":
			if side.board.is_empty():
				return {"playable": false, "reason": "没有可强化的友方随从"}
		"yoshiko":
			if sides[PLAYER].board.is_empty() and sides[AI].board.is_empty():
				return {"playable": false, "reason": "场上没有可选择的随从"}
		"kotori":
			var has_damaged_target := int(side.health) < MAX_HEALTH
			for unit: Dictionary in side.board:
				if int(unit.health) < int(unit.max_health):
					has_damaged_target = true
			if not has_damaged_target:
				return {"playable": false, "reason": "没有需要治疗的友方角色"}
	return {"playable": true, "reason": ""}

func play_spell(side_index: int, hand_index: int, target_side: int = -1, target_index: int = -1) -> bool:
	if not can_play_card(side_index, hand_index):
		return false
	var side := sides[side_index]
	var card: Dictionary = side.hand[hand_index]
	if card.type != "spell" or not _valid_spell_target(card, side_index, target_side, target_index):
		return false
	side.mana -= int(card.cost)
	side.crystals -= int(card.crystal_cost)
	side.hand.remove_at(hand_index)
	_increment_card_stat(side_index, "played_by_card", String(card.id))
	var healing_attempted := 0
	var healing_restored := 0
	match String(card.effect):
		"draw":
			for draw_index in int(card.amount):
				_draw_card(side_index)
		"bounce":
			var returned_id: String = sides[target_side].board[target_index].id
			sides[target_side].board.remove_at(target_index)
			var returned_card := CardCatalog.get_card(returned_id)
			if sides[target_side].hand.size() < MAX_HAND:
				sides[target_side].hand.append(returned_card)
			else:
				log.append("%s手牌已满，返回的%s被丢弃。" % [sides[target_side].hero.name, returned_card.name])
		"weaken":
			var target: Dictionary = sides[target_side].board[target_index]
			target.attack = maxi(0, int(target.attack) - int(card.amount))
		"buff":
			var target: Dictionary = sides[target_side].board[target_index]
			target.attack += int(card.attack_amount)
			target.health += int(card.health_amount)
			target.max_health += int(card.health_amount)
		"group_buff":
			for target: Dictionary in side.board:
				target.attack += int(card.attack_amount)
				target.health += int(card.health_amount)
				target.max_health += int(card.health_amount)
		"damage":
			sides[target_side].board[target_index].health -= int(card.amount)
			_cleanup_deaths()
		"self_damage_single":
			_deal_self_damage(side_index, int(card.self_amount))
			sides[target_side].board[target_index].health -= int(card.amount)
			_cleanup_deaths()
		"area_damage":
			for affected_side in [PLAYER, AI]:
				for unit: Dictionary in sides[affected_side].board:
					unit.health -= int(card.amount)
			_cleanup_deaths()
		"self_damage_enemy_area":
			_deal_self_damage(side_index, int(card.self_amount))
			for unit: Dictionary in sides[1 - side_index].board:
				unit.health -= int(card.amount)
			_cleanup_deaths()
		"self_damage_enemy_hero":
			_deal_self_damage(side_index, int(card.self_amount))
			sides[1 - side_index].health -= int(card.amount)
		"sacrifice_damage_enemy_hero":
			var sacrificed_attack := int(sides[target_side].board[target_index].attack)
			sides[target_side].board[target_index].health = 0
			_cleanup_deaths()
			sides[1 - side_index].health -= sacrificed_attack
		"heal":
			healing_attempted = int(card.amount)
			if target_index == -1:
				healing_restored = _heal_hero(target_side, int(card.amount))
			else:
				healing_restored = _heal_unit(target_side, target_index, int(card.amount))
		"heal_all_friendly_minions":
			for index in side.board.size():
				healing_attempted += int(side.board[index].max_health)
				var missing := int(side.board[index].max_health) - int(side.board[index].health)
				healing_restored += _heal_unit(side_index, index, missing)
		"heal_all_friendly_minions_amount":
			for index in side.board.size():
				healing_attempted += int(card.amount)
				healing_restored += _heal_unit(side_index, index, int(card.amount))
		"group_heal":
			healing_attempted += int(card.amount)
			healing_restored += _heal_hero(side_index, int(card.amount))
			for index in side.board.size():
				healing_attempted += int(card.amount)
				healing_restored += _heal_unit(side_index, index, int(card.amount))
	if healing_attempted > 0:
		_record_healing(side_index, healing_attempted, healing_restored)
	log.append("%s施放%s（%d费用，%d水晶）：%s" % [side.hero.name, card.name, card.cost, card.crystal_cost, card.text])
	_check_hero_deaths()
	if not is_game_over():
		_trigger_after_spell(side_index)
		_check_hero_deaths()
	return true

func _valid_spell_target(card: Dictionary, side_index: int, target_side: int, target_index: int) -> bool:
	match String(card.target):
		"none":
			return true
		"friendly_minion":
			return target_side == side_index and target_index >= 0 and target_index < sides[target_side].board.size()
		"friendly_character":
			return target_side == side_index and (target_index == -1 or (target_index >= 0 and target_index < sides[target_side].board.size()))
		"friendly_hero":
			return target_side == side_index and target_index == -1
		"any_minion":
			return target_side in [PLAYER, AI] and target_index >= 0 and target_index < sides[target_side].board.size()
	return false

func attack(side_index: int, attacker_index: int, target_side: int, target_index: int = -1) -> bool:
	if not _can_act(side_index) or target_side == side_index:
		return false
	var board: Array = sides[side_index].board
	if attacker_index < 0 or attacker_index >= board.size() or not bool(board[attacker_index].can_attack):
		return false
	var attacker: Dictionary = board[attacker_index]
	attacker.can_attack = false
	if target_index == -1:
		sides[target_side].health -= int(attacker.attack)
		log.append("%s攻击%s，造成%d点伤害。" % [attacker.name, sides[target_side].hero.name, attacker.attack])
	else:
		if target_index < 0 or target_index >= sides[target_side].board.size():
			attacker.can_attack = true
			return false
		var defender: Dictionary = sides[target_side].board[target_index]
		attacker.health -= int(defender.attack)
		defender.health -= int(attacker.attack)
		log.append("%s与%s交战。" % [attacker.name, defender.name])
		_cleanup_deaths()
	_check_hero_deaths()
	return true

func use_hero_power(side_index: int, target_side: int, target_index: int = -1) -> bool:
	if not bool(hero_power_playability(side_index).playable):
		return false
	var side := sides[side_index]
	var hero_id: String = side.hero.id
	if hero_id == "eli":
		if target_side != side_index or target_index < 0 or target_index >= side.board.size():
			return false
		side.board[target_index].attack += 1
	elif hero_id == "yoshiko":
		if target_index < 0 or target_side < 0 or target_side >= sides.size() or target_index >= sides[target_side].board.size():
			return false
		_deal_self_damage(side_index, 1)
		sides[target_side].board[target_index].health -= 1
		_cleanup_deaths()
		_check_hero_deaths()
	elif hero_id == "kotori":
		if target_side != side_index:
			return false
		if target_index == -1:
			if int(side.health) >= MAX_HEALTH:
				return false
			var restored := _heal_hero(side_index, 1)
			_record_healing(side_index, 1, restored)
		else:
			if target_index < 0 or target_index >= side.board.size() or int(side.board[target_index].health) >= int(side.board[target_index].max_health):
				return false
			var restored := _heal_unit(side_index, target_index, 1)
			_record_healing(side_index, 1, restored)
	else:
		return false
	side.mana -= 1
	side.power_used = true
	side.stats.hero_power_uses += 1
	log.append("%s使用英雄技能：%s。" % [side.hero.name, side.hero.power_name])
	return true

func end_turn(side_index: int) -> bool:
	if not _can_act(side_index):
		return false
	sides[side_index].stats.turns_ended += 1
	sides[side_index].stats.mana_unspent += int(sides[side_index].mana)
	sides[side_index].stats.crystals_unspent += int(sides[side_index].crystals)
	_trigger_end_turn(side_index)
	_check_hero_deaths()
	if is_game_over():
		return true
	_add_health_stardust(side_index)
	current_side = 1 - side_index
	_start_turn(current_side)
	return true

func _trigger_after_spell(side_index: int) -> void:
	var total_damage := 0
	for unit: Dictionary in sides[side_index].board:
		if unit.trigger == "after_spell_damage_enemy_hero":
			total_damage += int(unit.trigger_amount)
	if total_damage > 0:
		sides[1 - side_index].health -= total_damage
		_record_core_combo(side_index)
		log.append("黑羽术士的效果造成%d点英雄伤害。" % total_damage)

func _trigger_end_turn(side_index: int) -> void:
	var total_healing := 0
	for unit: Dictionary in sides[side_index].board:
		if unit.trigger == "end_turn_heal_hero":
			total_healing += int(unit.trigger_amount)
	if total_healing > 0:
		var restored := _heal_hero(side_index, total_healing)
		_record_healing(side_index, total_healing, restored)
		log.append("温柔中心为%s恢复%d点生命。" % [sides[side_index].hero.name, total_healing])

func _heal_hero(side_index: int, amount: int) -> int:
	var before := int(sides[side_index].health)
	sides[side_index].health = mini(MAX_HEALTH, before + maxi(0, amount))
	return int(sides[side_index].health) - before

func _heal_unit(side_index: int, unit_index: int, amount: int) -> int:
	if unit_index < 0 or unit_index >= sides[side_index].board.size():
		return 0
	var unit: Dictionary = sides[side_index].board[unit_index]
	var before := int(unit.health)
	unit.health = mini(int(unit.max_health), before + maxi(0, amount))
	var restored := int(unit.health) - before
	if restored > 0 and unit.trigger == "on_heal_gain_attack":
		unit.attack += int(unit.trigger_amount)
		_record_core_combo(side_index)
		log.append("%s获得治疗，攻击力+%d。" % [unit.name, unit.trigger_amount])
	return restored

func _add_health_stardust(side_index: int) -> void:
	var health := int(sides[side_index].health)
	if health <= 0:
		return
	var amount := 1 if health >= 21 else (2 if health >= 11 else 3)
	add_pending_stardust(side_index, amount)

func add_pending_stardust(side_index: int, amount: int) -> void:
	var side := sides[side_index]
	if int(side.crystals) >= MAX_CRYSTALS:
		return
	side.pending_stardust += amount

func _resolve_stardust(side_index: int) -> void:
	var side := sides[side_index]
	if int(side.crystals) >= MAX_CRYSTALS:
		side.stardust = 0
		side.pending_stardust = 0
		return
	side.stardust += int(side.pending_stardust)
	side.pending_stardust = 0
	while int(side.stardust) >= 10 and int(side.crystals) < MAX_CRYSTALS:
		side.stardust -= 10
		side.crystals += 1
	if int(side.crystals) >= MAX_CRYSTALS:
		side.stardust = 0
		side.pending_stardust = 0

func _cleanup_deaths() -> void:
	for side_index in [PLAYER, AI]:
		var board: Array = sides[side_index].board
		for index in range(board.size() - 1, -1, -1):
			if int(board[index].health) <= 0:
				var dead_name: String = board[index].name
				board.remove_at(index)
				add_pending_stardust(side_index, 6)
				log.append("%s退场；%s获得6点待结算星尘。" % [dead_name, sides[side_index].hero.name])

func _check_hero_deaths() -> void:
	var player_dead := int(sides[PLAYER].health) <= 0
	var ai_dead := int(sides[AI].health) <= 0
	if not player_dead and not ai_dead:
		return
	phase = "finished"
	if player_dead and ai_dead:
		winner = -1
	elif ai_dead:
		winner = PLAYER
	else:
		winner = AI

func _can_act(side_index: int) -> bool:
	return phase == "battle" and not is_game_over() and current_side == side_index

func is_game_over() -> bool:
	return phase == "finished"

func auto_play_current_side() -> void:
	if phase != "battle" or is_game_over():
		return
	var side_index := current_side
	begin_auto_turn(side_index)
	while current_side == side_index and not is_game_over():
		var result := auto_play_next_action()
		if not bool(result.get("performed", false)):
			break

func begin_auto_turn(side_index: int) -> void:
	auto_side = side_index
	auto_phase = "start"

func auto_play_next_action() -> Dictionary:
	if phase != "battle" or is_game_over() or auto_side != current_side:
		return {"performed": false}
	while true:
		var log_before := log.size()
		match auto_phase:
			"start":
				auto_phase = "yoshiko_setup" if String(sides[auto_side].hero.id) == "yoshiko" else "minions"
			"yoshiko_setup":
				auto_phase = "spells"
				if _auto_play_black_feather_setup(auto_side):
					return _auto_action_result("summon", log_before)
			"minions":
				var best_index := _auto_best_minion_index(auto_side) if sides[auto_side].board.size() < MAX_BOARD else -1
				if best_index >= 0 and play_minion(auto_side, best_index):
					return _auto_action_result("summon", log_before)
				auto_phase = "power" if String(sides[auto_side].hero.id) == "yoshiko" else "spells"
			"spells":
				if _auto_play_one_best_spell(auto_side):
					return _auto_action_result("spell", log_before)
				auto_phase = "minions" if String(sides[auto_side].hero.id) == "yoshiko" else "power"
			"power":
				auto_phase = "attacks"
				if _auto_use_power(auto_side):
					return _auto_action_result("power", log_before)
			"attacks":
				var attacker_index := _next_ready_attacker(auto_side)
				if attacker_index >= 0:
					var opponent := 1 - auto_side
					var target_index := _best_trade_target(auto_side, attacker_index, opponent)
					if attack(auto_side, attacker_index, opponent, target_index):
						var attack_action := _auto_action_result("attack", log_before)
						attack_action.attacker_side = auto_side
						attack_action.attacker_index = attacker_index
						attack_action.target_side = opponent
						attack_action.target_index = target_index
						return attack_action
				auto_phase = "end"
			"end":
				var ending_side := auto_side
				auto_side = -1
				auto_phase = ""
				if end_turn(ending_side):
					return _auto_action_result("end_turn", log_before)
				return {"performed": false}
			_:
				return {"performed": false}
	return {"performed": false}

func _auto_action_result(action_type: String, log_before: int) -> Dictionary:
	var entries: Array[String] = []
	for index in range(log_before, log.size()):
		entries.append(log[index])
	var text := "；".join(entries)
	if action_type == "end_turn":
		text = "对方结束回合。%s" % text
	return {"performed": true, "type": action_type, "text": text, "logs": entries}

func _auto_play_one_best_spell(side_index: int) -> bool:
	var best_index := -1
	var best_target := {"valid": false, "side": -1, "index": -1}
	var best_score := -999999
	for index in sides[side_index].hand.size():
		var card: Dictionary = sides[side_index].hand[index]
		if card.type != "spell" or not can_play_card(side_index, index):
			continue
		var target := _auto_spell_target(side_index, card)
		if not bool(target.valid):
			continue
		var score := _auto_spell_priority(side_index, card, target)
		if score > best_score:
			best_score = score
			best_index = index
			best_target = target
	return best_index >= 0 and play_spell(side_index, best_index, int(best_target.side), int(best_target.index))

func _auto_play_minions(side_index: int) -> void:
	while sides[side_index].board.size() < MAX_BOARD and not is_game_over():
		var best_index := _auto_best_minion_index(side_index)
		if best_index < 0 or not play_minion(side_index, best_index):
			break

func _auto_best_minion_index(side_index: int) -> int:
	var side: Dictionary = sides[side_index]
	var best_index := -1
	var best_score := -999999
	for index in side.hand.size():
		var card: Dictionary = side.hand[index]
		if card.type != "minion" or int(card.cost) > int(side.mana):
			continue
		if String(card.id) == "little_demon_familiar" and int(side.health) <= 1:
			continue
		if String(card.id) == "fallen_finale" and int(side.health) <= 2:
			continue
		var score := int(card.cost) * 100 + int(card.attack) + int(card.health)
		match String(side.hero.id):
			"eli":
				if String(card.id) == "perfect_conductor" and _has_affordable_followup_minion(side_index, int(card.cost)):
					score += 10000
				elif int(side.summon_buff_attack) > 0:
					score = 5000 - int(card.cost) * 100
			"yoshiko":
				if String(card.id) == "black_feather_mage":
					score += 3000
			"kotori":
				if String(card.id) == "healing_lead":
					score += 5000
		if score > best_score:
			best_score = score
			best_index = index
	return best_index

func _has_affordable_followup_minion(side_index: int, excluded_cost: int) -> bool:
	var remaining_mana := int(sides[side_index].mana) - excluded_cost
	if remaining_mana < 1 or sides[side_index].board.size() >= MAX_BOARD - 1:
		return false
	for card: Dictionary in sides[side_index].hand:
		if card.type == "minion" and String(card.id) != "perfect_conductor" and int(card.cost) <= remaining_mana:
			return true
	return false

func _auto_play_black_feather_setup(side_index: int) -> bool:
	var side: Dictionary = sides[side_index]
	for index in side.hand.size():
		var card: Dictionary = side.hand[index]
		if String(card.id) != "black_feather_mage" or int(card.cost) > int(side.mana):
			continue
		var remaining_mana := int(side.mana) - int(card.cost)
		for spell: Dictionary in side.hand:
			if spell.type == "spell" and int(spell.cost) <= remaining_mana and int(spell.crystal_cost) <= int(side.crystals):
				return play_minion(side_index, index)
	return false

func _auto_play_spells(side_index: int) -> void:
	while _auto_play_one_best_spell(side_index) and not is_game_over():
		pass

func _auto_spell_priority(side_index: int, card: Dictionary, target: Dictionary) -> int:
	var score := int(card.cost) * 10
	var hero_id := String(sides[side_index].hero.id)
	if hero_id == "eli" and String(card.effect) in ["buff", "group_buff"]:
		score += 100 + sides[side_index].board.size() * 20
	elif hero_id == "yoshiko":
		if _has_trigger(side_index, "after_spell_damage_enemy_hero"):
			score += 100
		if String(card.effect) == "sacrifice_damage_enemy_hero" and int(target.index) >= 0:
			var attack_value := int(sides[side_index].board[int(target.index)].attack)
			if attack_value >= int(sides[1 - side_index].health):
				score += 10000
	elif hero_id == "kotori" and (String(card.effect).begins_with("heal") or String(card.effect) == "group_heal"):
		score += 100
	return score

func _has_trigger(side_index: int, trigger_name: String) -> bool:
	for unit: Dictionary in sides[side_index].board:
		if String(unit.trigger) == trigger_name:
			return true
	return false

func _auto_spell_target(side_index: int, card: Dictionary) -> Dictionary:
	var opponent := 1 - side_index
	match String(card.effect):
		"draw":
			return {"valid": sides[side_index].hand.size() <= 6, "side": -1, "index": -1}
		"group_buff":
			return {"valid": sides[side_index].board.size() >= 2, "side": -1, "index": -1}
		"heal_all_friendly_minions":
			var missing := _total_missing_minion_health(side_index)
			return {"valid": missing >= 3 or _damaged_healing_lead(side_index), "side": -1, "index": -1}
		"heal_all_friendly_minions_amount":
			var effective := _effective_group_minion_healing(side_index, int(card.amount))
			return {"valid": effective >= 2 or _damaged_healing_lead(side_index), "side": -1, "index": -1}
		"group_heal":
			var effective := mini(MAX_HEALTH - int(sides[side_index].health), int(card.amount))
			effective += _effective_group_minion_healing(side_index, int(card.amount))
			return {"valid": effective >= int(card.amount) or _damaged_healing_lead(side_index), "side": -1, "index": -1}
		"bounce", "weaken":
			if sides[opponent].board.is_empty():
				return {"valid": false, "side": opponent, "index": -1}
			var best_index := 0
			for index in sides[opponent].board.size():
				if int(sides[opponent].board[index].attack) + int(sides[opponent].board[index].health) > int(sides[opponent].board[best_index].attack) + int(sides[opponent].board[best_index].health):
					best_index = index
			return {"valid": true, "side": opponent, "index": best_index}
		"damage", "self_damage_single":
			if card.effect == "self_damage_single" and int(sides[side_index].health) <= int(card.self_amount):
				return {"valid": false, "side": opponent, "index": -1}
			if sides[opponent].board.is_empty():
				return {"valid": false, "side": opponent, "index": -1}
			var best_index := 0
			for index in sides[opponent].board.size():
				var current: Dictionary = sides[opponent].board[index]
				var best: Dictionary = sides[opponent].board[best_index]
				if (int(current.health) <= int(card.amount) and int(best.health) > int(card.amount)) or int(current.attack) > int(best.attack):
					best_index = index
			return {"valid": true, "side": opponent, "index": best_index}
		"buff":
			if sides[side_index].board.is_empty():
				return {"valid": false, "side": side_index, "index": -1}
			var best_index := 0
			for index in sides[side_index].board.size():
				if int(sides[side_index].board[index].attack) > int(sides[side_index].board[best_index].attack):
					best_index = index
			return {"valid": true, "side": side_index, "index": best_index}
		"heal":
			if card.target == "friendly_hero":
				var hero_missing := MAX_HEALTH - int(sides[side_index].health)
				return {"valid": hero_missing >= mini(2, int(card.amount)), "side": side_index, "index": -1}
			for index in sides[side_index].board.size():
				var unit: Dictionary = sides[side_index].board[index]
				if String(unit.id) == "healing_lead" and int(unit.health) < int(unit.max_health):
					return {"valid": true, "side": side_index, "index": index}
			var best_index := -1
			var most_missing := MAX_HEALTH - int(sides[side_index].health)
			for index in sides[side_index].board.size():
				var missing := int(sides[side_index].board[index].max_health) - int(sides[side_index].board[index].health)
				if missing > most_missing:
					most_missing = missing
					best_index = index
			return {"valid": most_missing > 0, "side": side_index, "index": best_index}
		"area_damage":
			return {"valid": sides[opponent].board.size() > sides[side_index].board.size(), "side": -1, "index": -1}
		"self_damage_enemy_area":
			return {"valid": int(sides[side_index].health) > int(card.self_amount) and sides[opponent].board.size() >= 2, "side": -1, "index": -1}
		"self_damage_enemy_hero":
			return {"valid": int(sides[side_index].health) > int(card.self_amount), "side": -1, "index": -1}
		"sacrifice_damage_enemy_hero":
			if sides[side_index].board.is_empty():
				return {"valid": false, "side": side_index, "index": -1}
			var target_index := -1
			for index in sides[side_index].board.size():
				if int(sides[side_index].board[index].attack) >= int(sides[opponent].health):
					if target_index == -1 or int(sides[side_index].board[index].attack) < int(sides[side_index].board[target_index].attack):
						target_index = index
			if target_index >= 0:
				return {"valid": true, "side": side_index, "index": target_index}
			target_index = 0
			for index in sides[side_index].board.size():
				var current: Dictionary = sides[side_index].board[index]
				var chosen: Dictionary = sides[side_index].board[target_index]
				var current_dying := int(current.health) <= _max_board_attack(opponent)
				var chosen_dying := int(chosen.health) <= _max_board_attack(opponent)
				if (current_dying and not chosen_dying) or (current_dying == chosen_dying and (int(current.health) < int(chosen.health) or (int(current.health) == int(chosen.health) and int(current.attack) > int(chosen.attack)))):
					target_index = index
			var chosen: Dictionary = sides[side_index].board[target_index]
			var expendable: bool = sides[side_index].board.size() >= 2 and int(chosen.attack) >= 2 and (int(chosen.health) <= 1 or int(chosen.health) <= _max_board_attack(opponent))
			return {"valid": expendable, "side": side_index, "index": target_index}
	return {"valid": false, "side": -1, "index": -1}

func _total_missing_minion_health(side_index: int) -> int:
	var total := 0
	for unit: Dictionary in sides[side_index].board:
		total += maxi(0, int(unit.max_health) - int(unit.health))
	return total

func _effective_group_minion_healing(side_index: int, amount: int) -> int:
	var total := 0
	for unit: Dictionary in sides[side_index].board:
		total += mini(maxi(0, int(unit.max_health) - int(unit.health)), amount)
	return total

func _damaged_healing_lead(side_index: int) -> bool:
	for unit: Dictionary in sides[side_index].board:
		if String(unit.id) == "healing_lead" and int(unit.health) < int(unit.max_health):
			return true
	return false

func _max_board_attack(side_index: int) -> int:
	var result := 0
	for unit: Dictionary in sides[side_index].board:
		result = maxi(result, int(unit.attack))
	return result

func _auto_use_power(side_index: int) -> bool:
	var side := sides[side_index]
	if int(side.mana) < 1 or bool(side.power_used):
		return false
	match String(side.hero.id):
		"eli":
			if not side.board.is_empty():
				var target := 0
				for index in side.board.size():
					if int(side.board[index].attack) > int(side.board[target].attack):
						target = index
				return use_hero_power(side_index, side_index, target)
		"yoshiko":
			var opponent := 1 - side_index
			if int(side.health) > 1 and not sides[opponent].board.is_empty():
				var target := 0
				for index in sides[opponent].board.size():
					if int(sides[opponent].board[index].health) < int(sides[opponent].board[target].health):
						target = index
				return use_hero_power(side_index, opponent, target)
		"kotori":
			var target := -2
			var missing := MAX_HEALTH - int(side.health)
			if missing > 0:
				target = -1
			for index in side.board.size():
				if String(side.board[index].id) == "healing_lead" and int(side.board[index].health) < int(side.board[index].max_health):
					target = index
					break
				var unit_missing := int(side.board[index].max_health) - int(side.board[index].health)
				if unit_missing > missing:
					missing = unit_missing
					target = index
			if target >= -1:
				return use_hero_power(side_index, side_index, target)
	return false

func _next_ready_attacker(side_index: int) -> int:
	for index in sides[side_index].board.size():
		if bool(sides[side_index].board[index].can_attack):
			return index
	return -1

func _best_trade_target(side_index: int, attacker_index: int, target_side: int) -> int:
	var attack_value := int(sides[side_index].board[attacker_index].attack)
	var best_target := -1
	var best_score := -9999
	for index in sides[target_side].board.size():
		var target: Dictionary = sides[target_side].board[index]
		if int(target.health) <= attack_value:
			var score := int(target.attack) + int(target.health)
			if score > best_score:
				best_score = score
				best_target = index
	return best_target
