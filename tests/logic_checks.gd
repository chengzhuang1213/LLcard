extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	_check_card_catalog()
	_check_deck_validation()
	_check_recommended_decks()
	_check_class_cards()
	_check_count_conversion()
	_check_death_count()
	_check_spell_cards()
	_check_all_card_interactions()
	_check_all_hero_power_interactions()
	_check_draw_events()
	_check_mulligan_duplicate_indices()
	_check_mana_cap()
	_check_playability_guards()
	_check_fatigue_death_log()
	_check_core_limits_and_draw()
	_check_minion_placement()
	_check_combat_resolution()
	_check_staged_ai_turn()
	_check_class_mulligans()
	_check_class_ai_sequences()
	_check_full_hand_draw_and_bounce()
	_check_simultaneous_self_damage_death()
	_check_simultaneous_area_clear()
	_check_full_board_rejects_summon()
	_check_invalid_target_preserves_resources()
	_check_duplicate_mulligan_integrity()
	_check_full_simulation()
	_check_all_class_simulations()
	if failures.is_empty():
		print("PASS: card game MVP logic checks")
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _check_card_catalog() -> void:
	var cards := CardCatalog.all_minions()
	_expect(cards.size() == 16, "基础随从必须恰好为16张")
	_expect(CardCatalog.all_spells().size() == 5, "公用法术必须恰好为5张")
	_expect(CardCatalog.CLASS_CARDS.size() == 24, "三个角色必须各有3张职业随从和5张职业法术")
	_expect(CardCatalog.all_cards().size() == 45, "当前完整卡池必须恰好为45张")
	_expect(CardCatalog.available_cards("eli").size() == 29, "角色组牌池应为21张公共牌加8张本职业牌")
	for hero_id in ["eli", "yoshiko", "kotori"]:
		var class_spells := 0
		var class_minions := 0
		for card: Dictionary in CardCatalog.all_class_cards(hero_id):
			if card.type == "spell":
				class_spells += 1
			elif card.type == "minion":
				class_minions += 1
		_expect(class_spells == 5, "%s必须恰好拥有5张职业法术" % hero_id)
		_expect(class_minions == 3, "%s必须恰好拥有3张职业随从" % hero_id)
	var expected := [[1, 1, 2], [1, 2, 1], [1, 0, 3], [1, 2, 1], [2, 2, 3], [2, 3, 2], [2, 4, 1], [2, 1, 4], [3, 5, 3], [3, 3, 5], [3, 4, 4], [4, 6, 4], [4, 4, 6], [5, 6, 6], [6, 6, 8], [7, 8, 8]]
	for index in expected.size():
		_expect(cards[index].cost == expected[index][0] and cards[index].attack == expected[index][1] and cards[index].health == expected[index][2], "第%d张基础牌数值错误" % (index + 1))
		_expect(cards[index].attack + cards[index].health == [3, 5, 8, 10, 12, 14, 16][cards[index].cost - 1], "第%d张基础白板必须严格符合费用身材预算" % (index + 1))

func _check_deck_validation() -> void:
	var ids: Array[String] = []
	for index in 10:
		ids.append(CardCatalog.MINION_CARDS[index].id)
		ids.append(CardCatalog.MINION_CARDS[index].id)
	_expect(CardCatalog.validate_selection(ids).is_empty(), "10种基础牌各2张应构成合法的20张测试牌组")
	ids.pop_back()
	_expect(not CardCatalog.validate_selection(ids).is_empty(), "19张牌不能开始测试")
	ids.append(ids[0])
	_expect(not CardCatalog.validate_selection(ids).is_empty(), "同名牌超过2张不能开始测试")

func _check_recommended_decks() -> void:
	for hero_id in ["eli", "yoshiko", "kotori"]:
		var deck := CardCatalog.recommended_deck(hero_id)
		_expect(deck.size() == CardCatalog.DECK_SIZE, "%s的AI推荐牌组必须恰好为20张" % hero_id)
		_expect(CardCatalog.validate_selection(deck, hero_id).is_empty(), "%s的AI推荐牌组必须符合构筑规则" % hero_id)
	_expect(CardCatalog.recommended_deck("eli").has("perfect_conductor"), "绘里推荐牌组应包含铺场强化核心")
	_expect(CardCatalog.recommended_deck("yoshiko").has("black_feather_mage"), "善子推荐牌组应包含法术联动核心")
	_expect(CardCatalog.recommended_deck("kotori").has("healing_lead"), "小鸟推荐牌组应包含治疗成长核心")

func _check_draw_events() -> void:
	var ids := CardCatalog.recommended_deck("eli")
	var game := GameSession.new()
	game.setup("eli", "yoshiko", ids, 42)
	var events_before_turn := game.draw_events.size()
	_expect(events_before_turn >= 8, "双方初始手牌与AI换牌应记录抽牌表现事件")
	game.confirm_player_mulligan([])
	_expect(game.draw_events.size() == events_before_turn + 1, "首个回合开始时应新增1个抽牌表现事件")
	var event: Dictionary = game.draw_events.back()
	_expect(int(event.side) == game.first_side, "抽牌表现事件应记录实际抽牌方")

func _check_mulligan_duplicate_indices() -> void:
	var game := GameSession.new()
	game.setup("eli", "yoshiko", CardCatalog.recommended_deck("eli"), 42)
	game.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("stage_helper"), CardCatalog.get_card("eager_rookie"), CardCatalog.get_card("steady_performer"), CardCatalog.get_card("sharp_dancer")]
	game.sides[GameSession.PLAYER].deck = [CardCatalog.get_card("balanced_star"), CardCatalog.get_card("lead_performer")]
	var original_kept_ids: Array[String] = []
	for index in range(1, game.sides[GameSession.PLAYER].hand.size()):
		original_kept_ids.append(String(game.sides[GameSession.PLAYER].hand[index].id))
	game._mulligan(GameSession.PLAYER, [0, 0])
	var kept_count := 0
	for card: Dictionary in game.sides[GameSession.PLAYER].hand:
		if original_kept_ids.has(String(card.id)):
			kept_count += 1
	_expect(kept_count == 3, "重复的换牌索引只能更换一张牌，不能误换相邻手牌")

func _check_class_cards() -> void:
	var ids: Array[String] = []
	for index in 9:
		ids.append(CardCatalog.MINION_CARDS[index].id)
		ids.append(CardCatalog.MINION_CARDS[index].id)
	ids.append("healing_melody")
	ids.append("healing_melody")
	_expect(not CardCatalog.validate_selection(ids, "eli").is_empty(), "绘里牌组不能加入小鸟职业牌")
	ids[18] = "strict_training"
	ids[19] = "strict_training"
	_expect(CardCatalog.validate_selection(ids, "eli").is_empty(), "绘里牌组应允许加入绘里职业牌")
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.board = [{"id": "stage_helper", "name": "舞台助理", "cost": 1, "attack": 1, "health": 2, "max_health": 2, "can_attack": false, "trigger": "", "trigger_amount": 0}]
	side.hand = [CardCatalog.get_card("discipline_committee")]
	game.play_minion(GameSession.PLAYER, 0)
	_expect(side.board[0].attack == 2, "纪律委员应使另一个攻击最高的友方随从获得1点攻击")
	side.hand = [CardCatalog.get_card("strict_training")]
	side.mana = 7
	side.crystals = 1
	game.play_spell(GameSession.PLAYER, 0, GameSession.PLAYER, 0)
	_expect(side.board[0].attack == 4 and side.board[0].max_health == 4, "严格训练应使目标获得+2/+2")
	var yoshiko_game := _make_session_for("yoshiko", "eli")
	yoshiko_game.phase = "battle"
	yoshiko_game.current_side = GameSession.PLAYER
	var yoshiko_side: Dictionary = yoshiko_game.sides[GameSession.PLAYER]
	yoshiko_side.mana = 7
	yoshiko_side.hand = [CardCatalog.get_card("little_demon_familiar")]
	yoshiko_game.play_minion(GameSession.PLAYER, 0)
	_expect(yoshiko_side.health == 29, "小恶魔使魔的先锋应对己方英雄造成1点伤害")
	yoshiko_side.board = [{"id": "black_feather_mage", "name": "黑羽术士", "cost": 4, "attack": 3, "health": 4, "max_health": 4, "can_attack": false, "trigger": "after_spell_damage_enemy_hero", "trigger_amount": 1}]
	yoshiko_side.hand = [CardCatalog.get_card("fallen_spark")]
	yoshiko_side.mana = 7
	yoshiko_side.crystals = 1
	yoshiko_game.sides[GameSession.AI].health = 30
	yoshiko_game.play_spell(GameSession.PLAYER, 0)
	_expect(yoshiko_side.health == 28 and yoshiko_game.sides[GameSession.AI].health == 28, "堕天火花与黑羽术士应分别造成1点英雄伤害")
	yoshiko_side.board = [{"id": "reckless_lead", "name": "冒进领舞", "cost": 1, "attack": 2, "health": 1, "max_health": 1, "can_attack": false, "trigger": "", "trigger_amount": 0}]
	yoshiko_side.hand = [CardCatalog.get_card("sacrificial_curse")]
	yoshiko_side.mana = 7
	yoshiko_side.crystals = 1
	var enemy_health_before: int = yoshiko_game.sides[GameSession.AI].health
	yoshiko_game.play_spell(GameSession.PLAYER, 0, GameSession.PLAYER, 0)
	_expect(yoshiko_side.board.is_empty() and yoshiko_side.pending_stardust == 6, "献祭咒文应消灭己方随从并产生6点待结算星尘")
	_expect(yoshiko_game.sides[GameSession.AI].health == enemy_health_before - 2, "献祭咒文应造成等同被献祭随从攻击力的英雄伤害")
	var kotori_game := _make_session_for("kotori", "eli")
	kotori_game.phase = "battle"
	kotori_game.current_side = GameSession.PLAYER
	var kotori_side: Dictionary = kotori_game.sides[GameSession.PLAYER]
	kotori_side.health = 25
	kotori_side.mana = 7
	kotori_side.hand = [CardCatalog.get_card("caring_accompanist")]
	kotori_game.play_minion(GameSession.PLAYER, 0)
	_expect(kotori_side.health == 27, "贴心伴奏的先锋应治疗己方英雄2点")
	kotori_side.health = 24
	kotori_side.board[0].health = 1
	kotori_side.board[0].max_health = 5
	kotori_side.hand = [CardCatalog.get_card("healing_rain")]
	kotori_side.mana = 7
	kotori_side.crystals = 2
	kotori_game.play_spell(GameSession.PLAYER, 0)
	_expect(kotori_side.health == 27 and kotori_side.board[0].health == 4, "治愈之雨应治疗英雄及所有友方随从3点")
	kotori_side.board[0].health = 1
	kotori_side.board[0].max_health = 5
	kotori_side.hand = [CardCatalog.get_card("mutual_support")]
	kotori_side.mana = 2
	kotori_side.crystals = 1
	_expect(bool(kotori_game.card_playability(GameSession.PLAYER, 0).playable), "互相扶持在费用和水晶足够时必须可用")
	_expect(kotori_game.play_spell(GameSession.PLAYER, 0), "互相扶持必须能够正常施放")
	_expect(kotori_side.board[0].health == 3 and kotori_side.mana == 0 and kotori_side.crystals == 0, "互相扶持应治疗所有友方随从并正确消耗资源")
	var eli_core_game := _make_session()
	eli_core_game.phase = "battle"
	eli_core_game.current_side = GameSession.PLAYER
	var eli_core_side: Dictionary = eli_core_game.sides[GameSession.PLAYER]
	eli_core_side.mana = 7
	eli_core_side.hand = [CardCatalog.get_card("perfect_conductor"), CardCatalog.get_card("stage_helper")]
	eli_core_game.play_minion(GameSession.PLAYER, 0)
	eli_core_game.play_minion(GameSession.PLAYER, 0)
	_expect(eli_core_side.board[0].attack == 2 and eli_core_side.board[0].health == 2, "完美指挥不能获得自己的先锋强化")
	_expect(eli_core_side.board[1].attack == 2 and eli_core_side.board[1].health == 3, "完美指挥应使本回合后续召唤的随从获得+1/+1")
	var yoshiko_core_game := _make_session_for("yoshiko", "eli")
	yoshiko_core_game.phase = "battle"
	yoshiko_core_game.current_side = GameSession.PLAYER
	var yoshiko_core_side: Dictionary = yoshiko_core_game.sides[GameSession.PLAYER]
	yoshiko_core_side.mana = 7
	yoshiko_core_side.hand = [CardCatalog.get_card("fallen_finale"), CardCatalog.get_card("stage_helper"), CardCatalog.get_card("eager_rookie")]
	yoshiko_core_game.play_minion(GameSession.PLAYER, 0)
	_expect(yoshiko_core_side.health == 28 and yoshiko_core_side.hand.size() == 1, "堕天终演者应失去2点生命并随机丢弃1张牌")
	_expect(yoshiko_core_side.board[0].can_attack, "拥有冲锋的堕天终演者应在登场回合可以攻击")
	var kotori_core_game := _make_session_for("kotori", "eli")
	kotori_core_game.phase = "battle"
	kotori_core_game.current_side = GameSession.PLAYER
	var kotori_core_side: Dictionary = kotori_core_game.sides[GameSession.PLAYER]
	kotori_core_side.mana = 7
	kotori_core_side.hand = [CardCatalog.get_card("healing_lead")]
	kotori_core_game.play_minion(GameSession.PLAYER, 0)
	_expect(kotori_core_side.board[0].health == 4 and kotori_core_side.board[0].max_health == 8, "治愈系领唱的先锋应对自身造成4点伤害")
	kotori_core_game.use_hero_power(GameSession.PLAYER, GameSession.PLAYER, 0)
	_expect(kotori_core_side.board[0].health == 5 and kotori_core_side.board[0].attack == 5, "治愈系领唱每次实际获得治疗后应增加1点攻击")

func _make_session() -> GameSession:
	return _make_session_for("eli", "yoshiko")

func _make_session_for(player_hero_id: String, ai_hero_id: String) -> GameSession:
	var ids := CardCatalog.recommended_deck(player_hero_id)
	var game := GameSession.new()
	game.setup(player_hero_id, ai_hero_id, ids, 42)
	game.confirm_player_mulligan([])
	return game

func _check_count_conversion() -> void:
	var game := _make_session()
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.stardust = 4
	game.add_pending_stardust(GameSession.PLAYER, 6)
	game._resolve_stardust(GameSession.PLAYER)
	_expect(side.crystals == 1 and side.stardust == 0 and side.pending_stardust == 0, "10点星尘应转化为1颗水晶")
	side.crystals = 2
	side.stardust = 8
	game.add_pending_stardust(GameSession.PLAYER, 12)
	game._resolve_stardust(GameSession.PLAYER)
	_expect(side.crystals == 3 and side.stardust == 0 and side.pending_stardust == 0, "水晶达到3时必须清空全部星尘")
	game.add_pending_stardust(GameSession.PLAYER, 6)
	_expect(side.pending_stardust == 0, "水晶满3时不能继续获得星尘")

func _check_death_count() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	game.sides[GameSession.PLAYER].mana = 7
	game.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("eager_rookie")]
	game.play_minion(GameSession.PLAYER, 0)
	game.sides[GameSession.PLAYER].board[0].health = 0
	game._cleanup_deaths()
	_expect(game.sides[GameSession.PLAYER].pending_stardust == 6, "随从死亡方应获得6点待结算星尘")

func _check_spell_cards() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.crystals = 2
	side.hand = [CardCatalog.get_card("flash_of_inspiration")]
	var hand_before: int = side.hand.size()
	game.play_spell(GameSession.PLAYER, 0)
	_expect(side.crystals == 1 and side.mana == 6, "抽牌法术必须消耗1费用和1水晶")
	_expect(side.hand.size() >= hand_before, "灵感迸发应在打出后抽2张牌")
	side.hand = [CardCatalog.get_card("precise_beat")]
	side.board = [{"id": "stage_helper", "name": "舞台助理", "cost": 1, "attack": 1, "health": 2, "max_health": 2, "can_attack": false}]
	side.mana = 7
	side.crystals = 1
	game.play_spell(GameSession.PLAYER, 0, GameSession.PLAYER, 0)
	_expect(side.board.is_empty() and side.pending_stardust == 6, "法术击杀己方随从时，死亡方应获得6点待结算星尘")
	var enemy: Dictionary = game.sides[GameSession.AI]
	enemy.board = [{"id": "balanced_star", "name": "全能之星", "cost": 3, "attack": 4, "health": 4, "max_health": 4, "can_attack": false}]
	side.hand = [CardCatalog.get_card("rhythm_disruption")]
	side.mana = 7
	side.crystals = 1
	game.play_spell(GameSession.PLAYER, 0, GameSession.AI, 0)
	_expect(enemy.board[0].attack == 2, "节奏干扰应使目标永久失去2点攻击")
	side.hand = [CardCatalog.get_card("forced_exit")]
	side.mana = 7
	side.crystals = 1
	var enemy_hand_before: int = enemy.hand.size()
	game.play_spell(GameSession.PLAYER, 0, GameSession.AI, 0)
	_expect(enemy.board.is_empty() and enemy.hand.size() == enemy_hand_before + 1, "强制退场应将随从移回拥有者手牌")

func _check_all_card_interactions() -> void:
	var tested_cards := 0
	for card: Dictionary in CardCatalog.all_cards():
		var hero_id := String(card.get("class_id", "eli"))
		var opponent_id := "yoshiko" if hero_id == "eli" else "eli"
		var game := _make_session_for(hero_id, opponent_id)
		game.phase = "battle"
		game.current_side = GameSession.PLAYER
		var side: Dictionary = game.sides[GameSession.PLAYER]
		var enemy: Dictionary = game.sides[GameSession.AI]
		side.health = 20
		side.mana = 7
		side.mana_max = 7
		side.crystals = 3
		side.hand = [card]
		side.board = [_damaged_test_unit("healing_lead", 4, 2, 8)]
		enemy.board = [_test_unit("balanced_star", 4, 8)]
		var mana_before := int(side.mana)
		var crystals_before := int(side.crystals)
		var played := false
		if String(card.type) == "minion":
			played = game.play_minion(GameSession.PLAYER, 0, 1)
			_expect(played, "%s必须能够从手牌召唤" % card.name)
			_expect(_board_has_card(side.board, String(card.id)), "%s召唤后必须进入指定战场位置" % card.name)
		else:
			var target := _valid_test_spell_target(card)
			played = game.play_spell(GameSession.PLAYER, 0, int(target.side), int(target.index))
			_expect(played, "%s必须能够使用合法目标施放" % card.name)
			_expect(int(side.crystals) == crystals_before - int(card.crystal_cost), "%s必须正确消耗水晶" % card.name)
		_expect(int(side.mana) == mana_before - int(card.cost), "%s必须正确消耗费用" % card.name)
		_expect(int(side.stats.played_by_card.get(String(card.id), 0)) == 1, "%s成功使用后必须记录为已打出" % card.name)
		tested_cards += 1
		if String(card.type) == "spell" and String(card.target) != "none":
			_check_invalid_spell_target_preserves_card(card, hero_id, opponent_id)
	_expect(tested_cards == CardCatalog.all_cards().size(), "逐卡交互回归必须覆盖完整卡池")

func _valid_test_spell_target(card: Dictionary) -> Dictionary:
	match String(card.target):
		"friendly_minion", "friendly_character":
			return {"side": GameSession.PLAYER, "index": 0}
		"friendly_hero":
			return {"side": GameSession.PLAYER, "index": -1}
		"any_minion":
			return {"side": GameSession.AI, "index": 0}
	return {"side": -1, "index": -1}

func _check_invalid_spell_target_preserves_card(card: Dictionary, hero_id: String, opponent_id: String) -> void:
	var game := _make_session_for(hero_id, opponent_id)
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.crystals = 3
	side.hand = [card]
	side.board = [_damaged_test_unit("healing_lead", 4, 2, 8)]
	game.sides[GameSession.AI].board = [_test_unit("balanced_star", 4, 8)]
	var mana_before := int(side.mana)
	var crystals_before := int(side.crystals)
	var invalid_side := GameSession.AI
	var invalid_index := 99
	if String(card.target) == "any_minion":
		invalid_side = GameSession.AI
		invalid_index = 99
	_expect(not game.play_spell(GameSession.PLAYER, 0, invalid_side, invalid_index), "%s必须拒绝非法目标" % card.name)
	_expect(int(side.mana) == mana_before and int(side.crystals) == crystals_before and side.hand.size() == 1, "%s目标非法时不能消耗任何资源" % card.name)

func _check_all_hero_power_interactions() -> void:
	for hero_id in ["eli", "yoshiko", "kotori"]:
		var opponent_id := "yoshiko" if hero_id == "eli" else "eli"
		var game := _make_session_for(hero_id, opponent_id)
		game.phase = "battle"
		game.current_side = GameSession.PLAYER
		var side: Dictionary = game.sides[GameSession.PLAYER]
		side.health = 20
		side.mana = 1
		side.board = [_damaged_test_unit("healing_lead", 4, 2, 8)]
		game.sides[GameSession.AI].board = [_test_unit("balanced_star", 4, 4)]
		var target_side := GameSession.PLAYER
		var target_index := 0
		if hero_id == "yoshiko":
			target_side = GameSession.AI
		_expect(game.use_hero_power(GameSession.PLAYER, target_side, target_index), "%s英雄技能必须能对合法目标使用" % hero_id)
		_expect(int(side.mana) == 0 and bool(side.power_used), "%s英雄技能必须消耗1费用且每回合限用一次" % hero_id)
		var invalid_game := _make_session_for(hero_id, opponent_id)
		invalid_game.phase = "battle"
		invalid_game.current_side = GameSession.PLAYER
		var invalid_side: Dictionary = invalid_game.sides[GameSession.PLAYER]
		invalid_side.mana = 1
		invalid_side.board = [_test_unit("steady_performer", 2, 3)]
		invalid_game.sides[GameSession.AI].board = [_test_unit("balanced_star", 4, 4)]
		var invalid_target_side := GameSession.AI if hero_id != "yoshiko" else GameSession.PLAYER
		var invalid_target_index := 99
		_expect(not invalid_game.use_hero_power(GameSession.PLAYER, invalid_target_side, invalid_target_index), "%s英雄技能必须拒绝非法目标" % hero_id)
		_expect(int(invalid_side.mana) == 1 and not bool(invalid_side.power_used), "%s英雄技能目标非法时不能消耗费用" % hero_id)

func _board_has_card(board: Array, card_id: String) -> bool:
	for unit: Dictionary in board:
		if String(unit.id) == card_id:
			return true
	return false

func _damaged_test_unit(card_id: String, attack: int, health: int, max_health: int) -> Dictionary:
	var unit := _test_unit(card_id, attack, health)
	unit.max_health = max_health
	unit.trigger = String(CardCatalog.get_card(card_id).get("trigger", ""))
	unit.trigger_amount = int(CardCatalog.get_card(card_id).get("trigger_amount", 0))
	return unit

func _check_mana_cap() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.sides[GameSession.PLAYER].mana_max = 7
	game._start_turn(GameSession.PLAYER)
	_expect(game.sides[GameSession.PLAYER].mana_max == 7 and game.sides[GameSession.PLAYER].mana == 7, "费用必须在7点封顶并回满")

func _check_playability_guards() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.crystals = 3
	side.board.clear()
	game.sides[GameSession.AI].board.clear()
	side.hand = [CardCatalog.get_card("strict_training")]
	var no_friendly_target := game.card_playability(GameSession.PLAYER, 0)
	_expect(not bool(no_friendly_target.playable) and String(no_friendly_target.reason) == "没有可选的友方随从", "没有友方随从时不能把单体强化显示为可用")
	side.hand = [CardCatalog.get_card("precise_beat")]
	var no_minion_target := game.card_playability(GameSession.PLAYER, 0)
	_expect(not bool(no_minion_target.playable) and String(no_minion_target.reason) == "场上没有可选随从", "双方空场时不能把单体随从法术显示为可用")
	_expect(not bool(game.hero_power_playability(GameSession.PLAYER).playable), "绘里没有友方随从时英雄技能必须不可用")
	var kotori_game := _make_session_for("kotori", "eli")
	kotori_game.phase = "battle"
	kotori_game.current_side = GameSession.PLAYER
	kotori_game.sides[GameSession.PLAYER].mana = 1
	kotori_game.sides[GameSession.PLAYER].board.clear()
	kotori_game.sides[GameSession.PLAYER].health = GameSession.MAX_HEALTH
	_expect(not bool(kotori_game.hero_power_playability(GameSession.PLAYER).playable), "小鸟没有受伤目标时英雄技能必须不可用")
	kotori_game.sides[GameSession.PLAYER].health = GameSession.MAX_HEALTH - 1
	_expect(bool(kotori_game.hero_power_playability(GameSession.PLAYER).playable), "小鸟存在受伤目标时英雄技能必须可用")

func _check_fatigue_death_log() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.deck.clear()
	side.health = 1
	side.fatigue = 0
	game.log.clear()
	game._start_turn(GameSession.PLAYER)
	_expect(game.is_game_over() and game.winner == GameSession.AI, "回合开始的疲劳伤害必须能够结束对局")
	var contains_false_turn_start := false
	for entry: String in game.log:
		if "回合开始" in entry:
			contains_false_turn_start = true
	_expect(not contains_false_turn_start, "疲劳致死后不能再记录该角色回合开始")

func _check_core_limits_and_draw() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.hand.clear()
	for index in GameSession.MAX_HAND:
		side.hand.append(CardCatalog.get_card(CardCatalog.MINION_CARDS[index].id))
	side.deck = [CardCatalog.get_card("balanced_star")]
	game._draw_card(GameSession.PLAYER)
	_expect(side.hand.size() == GameSession.MAX_HAND and side.deck.is_empty(), "满手牌抽牌时必须保持8张手牌并消耗牌库顶牌")
	_expect("手牌已满" in game.log.back(), "爆牌必须写入战斗日志")
	side.hand = [CardCatalog.get_card("stage_helper")]
	side.board.clear()
	for index in GameSession.MAX_BOARD:
		side.board.append({"id": "board_%d" % index, "name": "测试随从", "cost": 1, "attack": 1, "health": 1, "max_health": 1, "can_attack": false, "trigger": "", "trigger_amount": 0})
	side.mana = 7
	var mana_before: int = side.mana
	_expect(not bool(game.card_playability(GameSession.PLAYER, 0).playable), "战场满5个随从时手牌随从必须不可用")
	_expect(not game.play_minion(GameSession.PLAYER, 0) and side.mana == mana_before and side.hand.size() == 1, "满战场召唤失败时不能扣费或移除手牌")
	side.deck.clear()
	side.health = 30
	side.fatigue = 0
	game._draw_card(GameSession.PLAYER)
	game._draw_card(GameSession.PLAYER)
	game._draw_card(GameSession.PLAYER)
	_expect(side.health == 24 and side.fatigue == 3, "连续疲劳伤害必须按1、2、3点递增")
	var draw_game := _make_session_for("yoshiko", "eli")
	draw_game.phase = "battle"
	draw_game.current_side = GameSession.PLAYER
	draw_game.sides[GameSession.PLAYER].health = 1
	draw_game.sides[GameSession.AI].health = 1
	draw_game.sides[GameSession.PLAYER].mana = 1
	draw_game.sides[GameSession.PLAYER].crystals = 1
	draw_game.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("fallen_spark")]
	_expect(draw_game.play_spell(GameSession.PLAYER, 0), "双方1血时堕天火花必须能够正常结算")
	_expect(draw_game.is_game_over() and draw_game.winner == -1, "双方英雄同时死亡必须判定为平局")

func _check_minion_placement() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.board = [
		{"id": "eager_rookie", "name": "热情新人", "cost": 1, "attack": 2, "health": 1, "max_health": 1, "can_attack": false, "trigger": "", "trigger_amount": 0},
		{"id": "steady_performer", "name": "稳健表演者", "cost": 2, "attack": 2, "health": 3, "max_health": 3, "can_attack": false, "trigger": "", "trigger_amount": 0},
	]
	side.hand = [CardCatalog.get_card("stage_helper")]
	_expect(game.play_minion(GameSession.PLAYER, 0, 1), "玩家必须能够指定随从的战场放置位置")
	_expect(side.board[0].id == "eager_rookie" and side.board[1].id == "stage_helper" and side.board[2].id == "steady_performer", "随从必须插入玩家指定的位置")
	side.hand = [CardCatalog.get_card("practice_guard")]
	var board_size_before: int = side.board.size()
	_expect(not game.play_minion(GameSession.PLAYER, 0, board_size_before + 1), "越界的随从放置位置必须被拒绝")
	_expect(side.board.size() == board_size_before and side.hand.size() == 1, "无效放置不能扣费、移除手牌或改变战场")

func _check_combat_resolution() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	game.sides[GameSession.PLAYER].board = [{"id": "test_attacker", "name": "测试攻击者", "cost": 1, "attack": 2, "health": 2, "max_health": 2, "can_attack": true, "trigger": "", "trigger_amount": 0}]
	game.sides[GameSession.AI].board = [{"id": "test_defender", "name": "测试防守者", "cost": 1, "attack": 2, "health": 2, "max_health": 2, "can_attack": false, "trigger": "", "trigger_amount": 0}]
	_expect(game.attack(GameSession.PLAYER, 0, GameSession.AI, 0), "可攻击随从必须能够攻击合法的敌方随从")
	_expect(game.sides[GameSession.PLAYER].board.is_empty() and game.sides[GameSession.AI].board.is_empty(), "同归于尽时双方随从都必须退场")
	_expect(game.sides[GameSession.PLAYER].pending_stardust == 6 and game.sides[GameSession.AI].pending_stardust == 6, "双方随从同时死亡时双方都必须获得待结算星尘")

func _check_staged_ai_turn() -> void:
	var game := _make_session_for("eli", "yoshiko")
	game.phase = "battle"
	game.current_side = GameSession.AI
	game.sides[GameSession.AI].mana = 1
	game.sides[GameSession.AI].mana_max = 1
	game.sides[GameSession.AI].hand = [CardCatalog.get_card("stage_helper")]
	game.sides[GameSession.AI].board = [{"id": "eager_rookie", "name": "热情新人", "cost": 1, "attack": 2, "health": 1, "max_health": 1, "can_attack": true, "trigger": "", "trigger_amount": 0}]
	game.sides[GameSession.PLAYER].board.clear()
	game.begin_auto_turn(GameSession.AI)
	var action_types: Array[String] = []
	var action_texts: Array[String] = []
	var attack_has_animation_metadata := false
	var steps := 0
	while game.current_side == GameSession.AI and steps < 10:
		var action := game.auto_play_next_action()
		_expect(bool(action.get("performed", false)), "AI单步执行器每一步都必须产生动作")
		action_types.append(String(action.get("type", "")))
		action_texts.append(String(action.get("text", "")))
		if String(action.get("type", "")) == "attack":
			attack_has_animation_metadata = action.has("attacker_side") and action.has("attacker_index") and action.has("target_side") and action.has("target_index")
		steps += 1
	_expect(game.current_side == GameSession.PLAYER, "AI单步动作完成后必须把回合交还玩家")
	_expect(action_types.has("summon") and action_types.has("attack") and action_types.has("end_turn"), "AI回合必须拆分展示召唤、攻击与结束回合")
	_expect(attack_has_animation_metadata, "AI攻击动作必须携带攻击者与目标位置信息")
	_expect(steps >= 3, "AI回合不能在单个步骤中一次性结算")
	_expect("召唤" in " ".join(action_texts) and "结束回合" in " ".join(action_texts), "AI动作说明必须包含主要动作而不是只显示最后一个附带效果")

func _check_class_mulligans() -> void:
	var eli := _make_session_for("eli", "yoshiko")
	eli.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("perfect_conductor"), CardCatalog.get_card("stage_helper"), CardCatalog.get_card("ace_coaching"), CardCatalog.get_card("balanced_star")]
	_expect(eli.recommended_mulligan_indices(GameSession.PLAYER) == [2, 3], "绘里起手应保留低费铺场组件")
	var yoshiko := _make_session_for("yoshiko", "eli")
	yoshiko.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("black_feather_mage"), CardCatalog.get_card("eager_rookie"), CardCatalog.get_card("fallen_spark"), CardCatalog.get_card("fallen_finale")]
	_expect(yoshiko.recommended_mulligan_indices(GameSession.PLAYER) == [2, 3], "善子有低费随从时应保留黑羽术士并换走法术和高费牌")
	var kotori := _make_session_for("kotori", "eli")
	kotori.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("healing_lead"), CardCatalog.get_card("healing_melody"), CardCatalog.get_card("steady_performer"), CardCatalog.get_card("gentle_center")]
	_expect(kotori.recommended_mulligan_indices(GameSession.PLAYER) == [1, 3], "小鸟起手应保留治愈系领唱和低费站场随从")

func _check_class_ai_sequences() -> void:
	var eli := _make_session_for("eli", "yoshiko")
	_prepare_ai_turn(eli, "eli", 5, 0, ["perfect_conductor", "stage_helper", "steady_performer"])
	eli.auto_play_current_side()
	_expect(int(eli.sides[GameSession.PLAYER].stats.core_combo_count) == 2, "绘里AI应先打出完美指挥并连续强化低费随从")
	var yoshiko := _make_session_for("yoshiko", "eli")
	_prepare_ai_turn(yoshiko, "yoshiko", 5, 1, ["black_feather_mage", "fallen_spark"])
	var enemy_health_before := int(yoshiko.sides[GameSession.AI].health)
	yoshiko.auto_play_current_side()
	_expect(int(yoshiko.sides[GameSession.AI].health) == enemy_health_before - 2, "善子AI应先下黑羽术士再施放堕天火花")
	_expect(int(yoshiko.sides[GameSession.PLAYER].stats.core_combo_count) == 1, "善子法术联动应记录核心组合成功")
	var kotori := _make_session_for("kotori", "eli")
	_prepare_ai_turn(kotori, "kotori", 4, 1, ["healing_lead", "healing_melody"])
	kotori.auto_play_current_side()
	_expect(not kotori.sides[GameSession.PLAYER].board.is_empty() and int(kotori.sides[GameSession.PLAYER].board[0].attack) == 5, "小鸟AI应先建立治愈系领唱再进行治疗")
	_expect(int(kotori.sides[GameSession.PLAYER].stats.core_combo_count) >= 1, "小鸟治疗成长应记录核心组合成功")

func _prepare_ai_turn(game: GameSession, hero_id: String, mana: int, crystals: int, card_ids: Array[String]) -> void:
	game.phase = "battle"
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.hero = HeroCatalog.get_hero(hero_id)
	side.mana = mana
	side.mana_max = mana
	side.crystals = crystals
	side.board.clear()
	side.hand.clear()
	for card_id: String in card_ids:
		side.hand.append(CardCatalog.get_card(card_id))
	game.sides[GameSession.AI].board.clear()

func _check_full_hand_draw_and_bounce() -> void:
	var draw_game := _make_session()
	var draw_side: Dictionary = draw_game.sides[GameSession.PLAYER]
	draw_side.hand.clear()
	for index in GameSession.MAX_HAND:
		draw_side.hand.append(CardCatalog.get_card("stage_helper"))
	draw_side.deck = [CardCatalog.get_card("balanced_star")]
	draw_game._draw_card(GameSession.PLAYER)
	_expect(draw_side.hand.size() == GameSession.MAX_HAND and draw_side.deck.is_empty(), "满手牌抽牌应烧毁抽到的牌且不超过手牌上限")
	var bounce_game := _make_session()
	bounce_game.current_side = GameSession.PLAYER
	var caster: Dictionary = bounce_game.sides[GameSession.PLAYER]
	var owner: Dictionary = bounce_game.sides[GameSession.AI]
	caster.hand = [CardCatalog.get_card("forced_exit")]
	caster.mana = 7
	caster.crystals = 1
	owner.hand.clear()
	for index in GameSession.MAX_HAND:
		owner.hand.append(CardCatalog.get_card("stage_helper"))
	owner.board = [_test_unit("balanced_star", 4, 4)]
	_expect(bounce_game.play_spell(GameSession.PLAYER, 0, GameSession.AI, 0), "满手牌时仍应允许合法回手法术结算")
	_expect(owner.hand.size() == GameSession.MAX_HAND and owner.board.is_empty(), "满手牌回手的随从应被丢弃")

func _check_simultaneous_self_damage_death() -> void:
	var game := _make_session_for("yoshiko", "eli")
	game.current_side = GameSession.PLAYER
	game.sides[GameSession.PLAYER].health = 1
	game.sides[GameSession.AI].health = 1
	game.sides[GameSession.PLAYER].mana = 1
	game.sides[GameSession.PLAYER].crystals = 1
	game.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("fallen_spark")]
	game.play_spell(GameSession.PLAYER, 0)
	_expect(game.winner == -1, "自伤法术同时击杀双方英雄时应判定平局")
	_expect(int(game.sides[GameSession.PLAYER].stats.self_damage_deaths) == 1, "自伤导致的己方英雄死亡必须被统计")

func _check_simultaneous_area_clear() -> void:
	var game := _make_session()
	game.current_side = GameSession.PLAYER
	game.sides[GameSession.PLAYER].mana = 4
	game.sides[GameSession.PLAYER].crystals = 2
	game.sides[GameSession.PLAYER].hand = [CardCatalog.get_card("curtain_call_aftershock")]
	game.sides[GameSession.PLAYER].board = [_test_unit("stage_helper", 1, 2)]
	game.sides[GameSession.AI].board = [_test_unit("steady_performer", 2, 2)]
	game.play_spell(GameSession.PLAYER, 0)
	_expect(game.sides[GameSession.PLAYER].board.is_empty() and game.sides[GameSession.AI].board.is_empty(), "群体伤害应同时清理双方死亡随从")
	_expect(int(game.sides[GameSession.PLAYER].pending_stardust) == 6 and int(game.sides[GameSession.AI].pending_stardust) == 6, "同时清场应分别为双方记录死亡星尘")

func _check_full_board_rejects_summon() -> void:
	var game := _make_session()
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.hand = [CardCatalog.get_card("stage_helper")]
	side.board.clear()
	for index in GameSession.MAX_BOARD:
		side.board.append(_test_unit("steady_performer", 2, 3))
	_expect(not game.play_minion(GameSession.PLAYER, 0), "满场时不能继续召唤随从")
	_expect(int(side.mana) == 7 and side.hand.size() == 1, "满场召唤失败时不能消耗费用或手牌")

func _check_invalid_target_preserves_resources() -> void:
	var game := _make_session()
	game.current_side = GameSession.PLAYER
	var side: Dictionary = game.sides[GameSession.PLAYER]
	side.mana = 7
	side.crystals = 1
	side.hand = [CardCatalog.get_card("precise_beat")]
	game.sides[GameSession.AI].board.clear()
	_expect(not game.play_spell(GameSession.PLAYER, 0, GameSession.AI, 0), "没有合法目标时法术不能结算")
	_expect(int(side.mana) == 7 and int(side.crystals) == 1 and side.hand.size() == 1, "无合法目标时不能消耗费用、水晶或手牌")

func _check_duplicate_mulligan_integrity() -> void:
	var game := GameSession.new()
	game.setup("eli", "yoshiko", CardCatalog.recommended_deck("eli"), 314159)
	var before := _side_card_counts(game.sides[GameSession.PLAYER])
	game._mulligan(GameSession.PLAYER, [0, 1])
	var after := _side_card_counts(game.sides[GameSession.PLAYER])
	_expect(before == after, "重复卡在换牌与洗牌后必须保持完整数量")
	_expect(game.sides[GameSession.PLAYER].hand.size() == 4 and game.sides[GameSession.PLAYER].deck.size() == 16, "换牌后手牌和牌库数量必须保持不变")

func _side_card_counts(side: Dictionary) -> Dictionary:
	var counts := {}
	for zone_name in ["hand", "deck"]:
		for card: Dictionary in side[zone_name]:
			counts[card.id] = int(counts.get(card.id, 0)) + 1
	return counts

func _test_unit(card_id: String, attack: int, health: int) -> Dictionary:
	var card := CardCatalog.get_card(card_id)
	return {"id": card_id, "name": card.name, "cost": card.cost, "attack": attack, "health": health, "max_health": health, "can_attack": false, "trigger": "", "trigger_amount": 0, "text": ""}

func _check_full_simulation() -> void:
	var game := _make_session()
	var actions := 0
	while not game.is_game_over() and actions < 100:
		game.auto_play_current_side()
		actions += 1
	_expect(game.is_game_over(), "双方自动操作必须能在100个回合内结束")
	_expect(game.winner in [GameSession.PLAYER, GameSession.AI, -1], "完整对局必须产生合法结果")

func _check_all_class_simulations() -> void:
	for ai_hero_id in ["eli", "yoshiko", "kotori"]:
		var game := _make_session_for("eli" if ai_hero_id != "eli" else "kotori", ai_hero_id)
		var actions := 0
		while not game.is_game_over() and actions < 100:
			game.auto_play_current_side()
			actions += 1
		_expect(game.is_game_over(), "%s职业AI必须能完成整局对战" % ai_hero_id)
