extends SceneTree

const HERO_IDS := ["eli", "yoshiko", "kotori"]
const MAX_TURN_BLOCKS := 60
const REPORT_PATH := "res://test-output/recommended-playtest-report.md"

func _init() -> void:
	var lines: Array[String] = [
		"# 推荐牌组自动冒烟测试",
		"",
		"本报告使用与真人测试完全相同的三套推荐牌组。它验证对局能完成并记录风险信号，但不替代真人对操作提示和AI行为的主观判断。",
		"",
		"| 玩家 | 对手 | 结果 | 回合段 | 疲劳伤害 | 玩家核心组合 | AI核心组合 | 风险信号 |",
		"|---|---|---:|---:|---:|---:|---:|---|",
	]
	var failures: Array[String] = []
	var game_number := 0
	for player_hero: String in HERO_IDS:
		for ai_hero: String in HERO_IDS:
			game_number += 1
			var game := GameSession.new()
			game.setup(player_hero, ai_hero, CardCatalog.recommended_deck(player_hero), 20260720 + game_number * 97)
			game.confirm_player_mulligan(game.recommended_mulligan_indices(GameSession.PLAYER))
			var turn_blocks := 0
			while not game.is_game_over() and turn_blocks < MAX_TURN_BLOCKS:
				game.auto_play_current_side()
				turn_blocks += 1
			var flags: Array[String] = []
			if not game.is_game_over():
				flags.append("未在上限内结束")
				failures.append("%s vs %s未结束" % [player_hero, ai_hero])
			var player_stats: Dictionary = game.sides[GameSession.PLAYER].stats
			var ai_stats: Dictionary = game.sides[GameSession.AI].stats
			var self_damage_deaths := int(player_stats.self_damage_deaths) + int(ai_stats.self_damage_deaths)
			if self_damage_deaths > 0:
				flags.append("自伤死亡%d" % self_damage_deaths)
			var zero_heals := int(player_stats.zero_heal_uses) + int(ai_stats.zero_heal_uses)
			if zero_heals > 0:
				flags.append("无效治疗%d" % zero_heals)
			var result := "平局"
			if game.winner == GameSession.PLAYER:
				result = "玩家胜"
			elif game.winner == GameSession.AI:
				result = "AI胜"
			var fatigue_damage := int(player_stats.fatigue_damage) + int(ai_stats.fatigue_damage)
			lines.append("| %s | %s | %s | %d | %d | %d | %d | %s |" % [
				HeroCatalog.get_hero(player_hero).name,
				HeroCatalog.get_hero(ai_hero).name,
				result,
				turn_blocks,
				fatigue_damage,
				int(player_stats.core_combo_count),
				int(ai_stats.core_combo_count),
				"、".join(flags) if not flags.is_empty() else "无",
			])
	var output_dir := ProjectSettings.globalize_path("res://test-output")
	DirAccess.make_dir_recursive_absolute(output_dir)
	var report := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if report == null:
		push_error("无法写入推荐牌组测试报告")
		quit(1)
		return
	report.store_string("\n".join(lines) + "\n")
	report.close()
	print("PLAYTEST_REPORT: %s" % REPORT_PATH)
	if failures.is_empty():
		print("PASS: 9 recommended-deck smoke games")
		quit(0)
	else:
		for failure: String in failures:
			push_error(failure)
		quit(1)
