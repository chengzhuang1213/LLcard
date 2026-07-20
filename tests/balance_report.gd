extends SceneTree

const HERO_IDS := ["eli", "yoshiko", "kotori"]
const GAMES_PER_MATCHUP := 100
const MAX_ACTIONS := 60

var hero_totals: Dictionary = {}
var hero_metrics: Dictionary = {}
var card_metrics: Dictionary = {}
var unfinished := 0

func _init() -> void:
	for hero_id: String in HERO_IDS:
		hero_totals[hero_id] = {"wins": 0, "losses": 0}
		hero_metrics[hero_id] = {"games": 0, "turns": 0, "mana_unspent": 0, "crystals_unspent": 0, "hero_power_uses": 0, "healing_uses": 0, "zero_heal_uses": 0, "overheal_amount": 0, "self_damage_deaths": 0, "core_combo_count": 0, "core_combo_games": 0, "fatigue_games": 0, "fatigue_damage": 0}
		card_metrics[hero_id] = {}
	print("BALANCE_BASELINE games_per_matchup=%d" % GAMES_PER_MATCHUP)
	for player_hero: String in HERO_IDS:
		for ai_hero: String in HERO_IDS:
			_run_matchup(player_hero, ai_hero)
	for hero_id: String in HERO_IDS:
		var total: Dictionary = hero_totals[hero_id]
		var games := int(total.wins) + int(total.losses)
		var rate := 0.0 if games == 0 else float(total.wins) / games
		print("HERO hero=%s games=%d wins=%d losses=%d win_rate=%.4f" % [hero_id, games, total.wins, total.losses, rate])
		_print_hero_metrics(hero_id)
		_print_card_metrics(hero_id)
	print("UNFINISHED games=%d" % unfinished)
	quit(0 if unfinished == 0 else 1)

func _run_matchup(player_hero: String, ai_hero: String) -> void:
	var player_wins := 0
	var ai_wins := 0
	var draws := 0
	var first_wins := 0
	var total_actions := 0
	var total_spells := 0
	var fatigue_games := 0
	var total_fatigue_draws := 0
	var player_core_games := 0
	var ai_core_games := 0
	for game_index in GAMES_PER_MATCHUP:
		var game := GameSession.new()
		var player_deck: Array[String] = game._make_ai_deck(player_hero)
		game.setup(player_hero, ai_hero, player_deck, 100000 + game_index * 31 + _hero_offset(player_hero) * 7 + _hero_offset(ai_hero))
		game.confirm_player_mulligan(game.recommended_mulligan_indices(GameSession.PLAYER))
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
		_collect_side_metrics(game, GameSession.PLAYER)
		_collect_side_metrics(game, GameSession.AI)
		var game_fatigue_draws := int(game.sides[GameSession.PLAYER].fatigue) + int(game.sides[GameSession.AI].fatigue)
		if game_fatigue_draws > 0:
			fatigue_games += 1
			total_fatigue_draws += game_fatigue_draws
		if player_hero != ai_hero and game.winner in [GameSession.PLAYER, GameSession.AI]:
			var winning_hero := player_hero if game.winner == GameSession.PLAYER else ai_hero
			var losing_hero := ai_hero if game.winner == GameSession.PLAYER else player_hero
			hero_totals[winning_hero].wins += 1
			hero_totals[losing_hero].losses += 1
		total_spells += _played_spell_count(game.sides[GameSession.PLAYER]) + _played_spell_count(game.sides[GameSession.AI])
		player_core_games += int(game.sides[GameSession.PLAYER].stats.core_combo_achieved)
		ai_core_games += int(game.sides[GameSession.AI].stats.core_combo_achieved)
	var completed := player_wins + ai_wins + draws
	var player_rate := 0.0 if completed == 0 else float(player_wins) / completed
	var first_rate := 0.0 if completed == 0 else float(first_wins) / completed
	var avg_actions := 0.0 if completed == 0 else float(total_actions) / completed
	var avg_spells := 0.0 if completed == 0 else float(total_spells) / completed
	var fatigue_rate := 0.0 if completed == 0 else float(fatigue_games) / completed
	var avg_fatigue_draws := 0.0 if completed == 0 else float(total_fatigue_draws) / completed
	print("MATCHUP player=%s ai=%s games=%d player_wins=%d ai_wins=%d draws=%d player_rate=%.4f first_rate=%.4f avg_actions=%.2f avg_spells=%.2f fatigue_rate=%.4f avg_fatigue_draws=%.2f player_core_rate=%.4f ai_core_rate=%.4f" % [player_hero, ai_hero, completed, player_wins, ai_wins, draws, player_rate, first_rate, avg_actions, avg_spells, fatigue_rate, avg_fatigue_draws, float(player_core_games) / maxi(1, completed), float(ai_core_games) / maxi(1, completed)])

func _hero_offset(hero_id: String) -> int:
	return HERO_IDS.find(hero_id) + 1

func _played_spell_count(side: Dictionary) -> int:
	var total := 0
	for card_id: String in side.stats.played_by_card:
		if CardCatalog.get_card(card_id).type == "spell":
			total += int(side.stats.played_by_card[card_id])
	return total

func _collect_side_metrics(game: GameSession, side_index: int) -> void:
	var side: Dictionary = game.sides[side_index]
	var hero_id := String(side.hero.id)
	var metrics: Dictionary = hero_metrics[hero_id]
	metrics.games += 1
	metrics.turns += int(side.stats.turns_ended)
	metrics.mana_unspent += int(side.stats.mana_unspent)
	metrics.crystals_unspent += int(side.stats.crystals_unspent)
	metrics.hero_power_uses += int(side.stats.hero_power_uses)
	metrics.healing_uses += int(side.stats.healing_uses)
	metrics.zero_heal_uses += int(side.stats.zero_heal_uses)
	metrics.overheal_amount += int(side.stats.overheal_amount)
	metrics.self_damage_deaths += int(side.stats.self_damage_deaths)
	metrics.core_combo_count += int(side.stats.core_combo_count)
	metrics.core_combo_games += int(side.stats.core_combo_achieved)
	metrics.fatigue_games += int(int(side.fatigue) > 0)
	metrics.fatigue_damage += int(side.stats.fatigue_damage)
	for card_id: String in side.stats.drawn_by_card:
		_add_card_metric(hero_id, card_id, "drawn", int(side.stats.drawn_by_card[card_id]))
	for card_id: String in side.stats.drawn_card_seen:
		_add_card_metric(hero_id, card_id, "drawn_games", 1)
	for card_id: String in side.stats.played_by_card:
		_add_card_metric(hero_id, card_id, "played", int(side.stats.played_by_card[card_id]))
	for card: Dictionary in side.hand:
		_add_card_metric(hero_id, String(card.id), "ending_hand", 1)

func _add_card_metric(hero_id: String, card_id: String, field: String, amount: int) -> void:
	var cards: Dictionary = card_metrics[hero_id]
	if not cards.has(card_id):
		cards[card_id] = {"drawn": 0, "drawn_games": 0, "played": 0, "ending_hand": 0}
	cards[card_id][field] += amount

func _print_hero_metrics(hero_id: String) -> void:
	var metrics: Dictionary = hero_metrics[hero_id]
	var games := maxi(1, int(metrics.games))
	var turns := maxi(1, int(metrics.turns))
	var healing_uses := maxi(1, int(metrics.healing_uses))
	print("METRICS hero=%s games=%d avg_mana_unspent=%.3f avg_crystals_unspent=%.3f hero_power_turn_rate=%.4f zero_heal_rate=%.4f avg_overheal_per_use=%.3f self_damage_deaths=%d core_combo_game_rate=%.4f avg_core_combos=%.3f fatigue_game_rate=%.4f avg_fatigue_damage=%.3f" % [hero_id, metrics.games, float(metrics.mana_unspent) / turns, float(metrics.crystals_unspent) / turns, float(metrics.hero_power_uses) / turns, float(metrics.zero_heal_uses) / healing_uses, float(metrics.overheal_amount) / healing_uses, metrics.self_damage_deaths, float(metrics.core_combo_games) / games, float(metrics.core_combo_count) / games, float(metrics.fatigue_games) / games, float(metrics.fatigue_damage) / games])

func _print_card_metrics(hero_id: String) -> void:
	var games := maxi(1, int(hero_metrics[hero_id].games))
	var emitted := {}
	for card_id: String in CardCatalog.recommended_deck(hero_id):
		if emitted.has(card_id):
			continue
		emitted[card_id] = true
		var copies := CardCatalog.recommended_deck(hero_id).count(card_id)
		var values: Dictionary = card_metrics[hero_id].get(card_id, {"drawn": 0, "drawn_games": 0, "played": 0, "ending_hand": 0})
		var drawn := int(values.drawn)
		print("CARD hero=%s id=%s name=%s copies=%d drawn=%d played=%d ending_hand=%d draw_game_rate=%.4f avg_draws=%.3f play_rate=%.4f ending_hand_rate=%.4f" % [hero_id, card_id, CardCatalog.get_card(card_id).name, copies, drawn, values.played, values.ending_hand, float(values.drawn_games) / games, float(drawn) / games, float(values.played) / maxi(1, drawn), float(values.ending_hand) / maxi(1, drawn)])
