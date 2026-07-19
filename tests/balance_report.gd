extends SceneTree

const HERO_IDS := ["eli", "yoshiko", "kotori"]
const GAMES_PER_MATCHUP := 100
const MAX_ACTIONS := 60

var hero_totals: Dictionary = {}
var spell_usage: Dictionary = {}
var unfinished := 0

func _init() -> void:
	for hero_id: String in HERO_IDS:
		hero_totals[hero_id] = {"wins": 0, "losses": 0}
	for card: Dictionary in CardCatalog.all_cards():
		if card.type == "spell":
			spell_usage[card.name] = 0
	print("BALANCE_BASELINE games_per_matchup=%d" % GAMES_PER_MATCHUP)
	for player_hero: String in HERO_IDS:
		for ai_hero: String in HERO_IDS:
			_run_matchup(player_hero, ai_hero)
	for hero_id: String in HERO_IDS:
		var total: Dictionary = hero_totals[hero_id]
		var games := int(total.wins) + int(total.losses)
		var rate := 0.0 if games == 0 else float(total.wins) / games
		print("HERO hero=%s games=%d wins=%d losses=%d win_rate=%.4f" % [hero_id, games, total.wins, total.losses, rate])
	for spell_name: String in spell_usage:
		if int(spell_usage[spell_name]) > 0:
			print("SPELL name=%s casts=%d" % [spell_name, spell_usage[spell_name]])
	print("UNFINISHED games=%d" % unfinished)
	quit(0 if unfinished == 0 else 1)

func _run_matchup(player_hero: String, ai_hero: String) -> void:
	var player_wins := 0
	var ai_wins := 0
	var draws := 0
	var first_wins := 0
	var total_actions := 0
	var total_spells := 0
	var player_core_games := 0
	var ai_core_games := 0
	for game_index in GAMES_PER_MATCHUP:
		var game := GameSession.new()
		var player_deck: Array[String] = game._make_ai_deck(player_hero)
		game.setup(player_hero, ai_hero, player_deck, 100000 + game_index * 31 + _hero_offset(player_hero) * 7 + _hero_offset(ai_hero))
		var replace: Array[int] = []
		for hand_index in game.sides[GameSession.PLAYER].hand.size():
			if int(game.sides[GameSession.PLAYER].hand[hand_index].cost) >= 5:
				replace.append(hand_index)
		game.confirm_player_mulligan(replace)
		var actions := 0
		while not game.is_game_over() and actions < MAX_ACTIONS:
			game.auto_play_current_side()
			actions += 1
		if not game.is_game_over():
			unfinished += 1
			continue
		total_actions += actions
		if game.winner == GameSession.PLAYER:
			player_wins += 1
		elif game.winner == GameSession.AI:
			ai_wins += 1
		else:
			draws += 1
		if game.winner == game.first_side:
			first_wins += 1
		if player_hero != ai_hero and game.winner in [GameSession.PLAYER, GameSession.AI]:
			var winning_hero := player_hero if game.winner == GameSession.PLAYER else ai_hero
			var losing_hero := ai_hero if game.winner == GameSession.PLAYER else player_hero
			hero_totals[winning_hero].wins += 1
			hero_totals[losing_hero].losses += 1
		var player_core_name := _core_name(player_hero)
		var ai_core_name := _core_name(ai_hero)
		var player_core_seen := false
		var ai_core_seen := false
		for entry: String in game.log:
			if "施放" in entry:
				total_spells += 1
				for spell_name: String in spell_usage:
					if spell_name in entry:
						spell_usage[spell_name] += 1
			if player_core_name in entry and game.sides[GameSession.PLAYER].hero.name in entry:
				player_core_seen = true
			if ai_core_name in entry and game.sides[GameSession.AI].hero.name in entry:
				ai_core_seen = true
		player_core_games += int(player_core_seen)
		ai_core_games += int(ai_core_seen)
	var completed := player_wins + ai_wins + draws
	var player_rate := 0.0 if completed == 0 else float(player_wins) / completed
	var first_rate := 0.0 if completed == 0 else float(first_wins) / completed
	var avg_actions := 0.0 if completed == 0 else float(total_actions) / completed
	var avg_spells := 0.0 if completed == 0 else float(total_spells) / completed
	print("MATCHUP player=%s ai=%s games=%d player_wins=%d ai_wins=%d draws=%d player_rate=%.4f first_rate=%.4f avg_actions=%.2f avg_spells=%.2f player_core_rate=%.4f ai_core_rate=%.4f" % [player_hero, ai_hero, completed, player_wins, ai_wins, draws, player_rate, first_rate, avg_actions, avg_spells, float(player_core_games) / maxi(1, completed), float(ai_core_games) / maxi(1, completed)])

func _hero_offset(hero_id: String) -> int:
	return HERO_IDS.find(hero_id) + 1

func _core_name(hero_id: String) -> String:
	match hero_id:
		"eli":
			return "完美指挥"
		"yoshiko":
			return "堕天终演者"
		"kotori":
			return "治愈系领唱"
	return ""
