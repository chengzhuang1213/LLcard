extends SceneTree

const OUTPUT_DIR := "res://test-output/battle-captures"
const VIEWPORT_SIZE := Vector2i(1280, 720)
const SCENARIOS := ["normal", "targeting", "full-hand", "full-board", "ai-turn", "test-config"]

func _init() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Battle screenshots require a rendering display. Run this script without --headless; the old headless path now exits instead of hanging.")
		quit(2)
		return
	root.size = VIEWPORT_SIZE
	call_deferred("_capture_all")

func _capture_all() -> void:
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_DIR)
	var directory_error := DirAccess.make_dir_recursive_absolute(absolute_output)
	if directory_error != OK:
		push_error("Failed to create capture directory: %s" % error_string(directory_error))
		quit(1)
		return
	for scenario: String in SCENARIOS:
		var main := preload("res://scenes/main/main.tscn").instantiate()
		root.add_child(main)
		if scenario == "test-config":
			main._show_battle_test_setup()
		else:
			_configure_scenario(main, scenario)
			main._render_battle()
		await process_frame
		await process_frame
		RenderingServer.force_draw(true)
		await process_frame
		var image := root.get_texture().get_image()
		if image.is_empty():
			push_error("Capture returned an empty image for %s" % scenario)
			quit(1)
			return
		var output_path := "%s/%s.png" % [OUTPUT_DIR, scenario]
		var save_error := image.save_png(output_path)
		if save_error != OK:
			push_error("Failed to save %s: %s" % [output_path, error_string(save_error)])
			quit(1)
			return
		print("CAPTURED: %s" % output_path)
		root.remove_child(main)
		main.queue_free()
		await process_frame
	quit(0)

func _configure_scenario(main: Control, scenario: String) -> void:
	main.test_mode_enabled = true
	main.test_ai_paused = true
	main.selected_hero_id = "kotori"
	main.session = GameSession.new()
	main.session.setup("kotori", "eli", CardCatalog.recommended_deck("kotori"), 20260720)
	main.session.phase = "battle"
	main.session.current_side = GameSession.PLAYER
	main.session.log.clear()
	main.session.log.append("战斗测试模式：自动截图状态。")
	var player: Dictionary = main.session.sides[GameSession.PLAYER]
	var ai: Dictionary = main.session.sides[GameSession.AI]
	player.health = 24
	player.mana_max = 7
	player.mana = 7
	player.crystals = 3
	player.stardust = 6
	player.pending_stardust = 2
	player.hand = [CardCatalog.get_card("mutual_support"), CardCatalog.get_card("healing_melody"), CardCatalog.get_card("healing_rain")]
	player.board = [_unit("healing_lead", 4, true), _unit("caring_accompanist", 1, true)]
	ai.health = 27
	ai.mana_max = 6
	ai.mana = 4
	ai.crystals = 2
	ai.stardust = 3
	ai.pending_stardust = 1
	ai.hand = [CardCatalog.get_card("perfect_conductor"), CardCatalog.get_card("stage_helper")]
	ai.board = [_unit("discipline_committee", 2, true), _unit("steady_performer", 3, true)]
	main.draw_event_cursor = main.session.draw_events.size()
	main.selected_attacker = -1
	main.selected_spell_hand_index = -1
	main.selected_minion_hand_index = -1
	main.selected_instant_spell_hand_index = -1
	main.power_targeting = false
	main.ai_turn_running = false
	main.battle_message = ""
	main.battle_message_is_error = false
	match scenario:
		"targeting":
			main.selected_spell_hand_index = 1
			main.battle_message = "请选择治愈旋律的目标"
		"full-hand":
			player.hand = [
				CardCatalog.get_card("mutual_support"), CardCatalog.get_card("healing_melody"),
				CardCatalog.get_card("healing_rain"), CardCatalog.get_card("regroup"),
				CardCatalog.get_card("short_rest"), CardCatalog.get_card("steady_performer"),
				CardCatalog.get_card("backstage_keeper"), CardCatalog.get_card("gentle_center"),
			]
			main.battle_message = "满手牌状态"
		"full-board":
			player.board = [
				_unit("healing_lead", 4, true), _unit("caring_accompanist", 2, true),
				_unit("steady_performer", 3, true), _unit("backstage_keeper", 4, true),
				_unit("gentle_center", 4, true),
			]
			player.hand = [CardCatalog.get_card("ensemble_anchor")]
			main.battle_message = "满场状态：随从牌不可召唤"
		"ai-turn":
			main.session.current_side = GameSession.AI
			main.ai_turn_running = false
			main.battle_message = "AI已暂停，可检查资源或执行单步动作"
		_:
			main.battle_message = "普通玩家回合"

func _unit(card_id: String, health: int, can_attack: bool) -> Dictionary:
	var card := CardCatalog.get_card(card_id)
	return {
		"id": card.id,
		"name": card.name,
		"cost": card.cost,
		"attack": card.attack,
		"health": clampi(health, 1, int(card.health)),
		"max_health": card.health,
		"can_attack": can_attack,
		"text": String(card.get("text", "")),
		"trigger": String(card.get("trigger", "")),
		"trigger_amount": int(card.get("trigger_amount", card.get("amount", 0))),
	}
