extends SceneTree

var failures: Array[String] = []

func _init() -> void:
	_check_card_catalog()
	_check_deck_validation()
	_check_class_cards()
	_check_count_conversion()
	_check_death_count()
	_check_spell_cards()
	_check_draw_events()
	_check_mana_cap()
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
	var expected := [[1, 1, 2], [1, 2, 1], [1, 0, 3], [1, 3, 1], [2, 2, 3], [2, 3, 2], [2, 4, 2], [2, 1, 4], [3, 5, 3], [3, 3, 4], [3, 4, 4], [4, 6, 5], [4, 5, 6], [5, 7, 7], [6, 7, 8], [7, 8, 8]]
	for index in expected.size():
		_expect(cards[index].cost == expected[index][0] and cards[index].attack == expected[index][1] and cards[index].health == expected[index][2], "第%d张基础牌数值错误" % (index + 1))

func _check_deck_validation() -> void:
	var ids: Array[String] = []
	for index in 10:
		ids.append(CardCatalog.MINION_CARDS[index].id)
	_expect(CardCatalog.validate_selection(ids).is_empty(), "10张不同基础牌应构成合法测试牌组")
	ids.pop_back()
	_expect(not CardCatalog.validate_selection(ids).is_empty(), "9张牌不能开始测试")

func _check_draw_events() -> void:
	var ids: Array[String] = []
	for index in 10:
		ids.append(CardCatalog.MINION_CARDS[index].id)
	var game := GameSession.new()
	game.setup("eli", "yoshiko", ids, 42)
	var events_before_turn := game.draw_events.size()
	_expect(events_before_turn >= 8, "双方初始手牌与AI换牌应记录抽牌表现事件")
	game.confirm_player_mulligan([])
	_expect(game.draw_events.size() == events_before_turn + 1, "首个回合开始时应新增1个抽牌表现事件")
	var event: Dictionary = game.draw_events.back()
	_expect(int(event.side) == game.first_side, "抽牌表现事件应记录实际抽牌方")

func _check_class_cards() -> void:
	var ids: Array[String] = []
	for index in 9:
		ids.append(CardCatalog.MINION_CARDS[index].id)
	ids.append("healing_melody")
	_expect(not CardCatalog.validate_selection(ids, "eli").is_empty(), "绘里牌组不能加入小鸟职业牌")
	ids[9] = "strict_training"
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
	yoshiko_side.board = [{"id": "reckless_lead", "name": "冒进领舞", "cost": 1, "attack": 3, "health": 1, "max_health": 1, "can_attack": false, "trigger": "", "trigger_amount": 0}]
	yoshiko_side.hand = [CardCatalog.get_card("sacrificial_curse")]
	yoshiko_side.mana = 7
	yoshiko_side.crystals = 1
	var enemy_health_before: int = yoshiko_game.sides[GameSession.AI].health
	yoshiko_game.play_spell(GameSession.PLAYER, 0, GameSession.PLAYER, 0)
	_expect(yoshiko_side.board.is_empty() and yoshiko_side.pending_stardust == 6, "献祭咒文应消灭己方随从并产生6点待结算星尘")
	_expect(yoshiko_game.sides[GameSession.AI].health == enemy_health_before - 3, "献祭咒文应造成等同被献祭随从攻击力的英雄伤害")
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
	var ids: Array[String] = []
	for index in 10:
		ids.append(CardCatalog.MINION_CARDS[index].id)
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

func _check_mana_cap() -> void:
	var game := _make_session()
	game.phase = "battle"
	game.sides[GameSession.PLAYER].mana_max = 7
	game._start_turn(GameSession.PLAYER)
	_expect(game.sides[GameSession.PLAYER].mana_max == 7 and game.sides[GameSession.PLAYER].mana == 7, "费用必须在7点封顶并回满")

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
