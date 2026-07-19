extends SceneTree

const OUTPUT_PATH := "res://design-qa-battle.png"

func _init() -> void:
	call_deferred("_capture")

func _capture() -> void:
	var main := preload("res://scenes/main/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.selected_hero_id = "kotori"
	main.session = GameSession.new()
	main.selected_card_ids = main.session._make_ai_deck("kotori")
	main.session.setup("kotori", "eli", main.selected_card_ids, 20260718)
	var mulligan: Array[int] = []
	main.session.confirm_player_mulligan(mulligan)
	main.session.current_side = GameSession.PLAYER
	main.session.sides[GameSession.PLAYER].health = 27
	main.session.sides[GameSession.PLAYER].mana_max = 3
	main.session.sides[GameSession.PLAYER].mana = 3
	main.session.sides[GameSession.PLAYER].crystals = 1
	main.session.sides[GameSession.PLAYER].board = [_unit("steady_performer", true), _unit("caring_accompanist", true), _unit("healing_lead", false)]
	main.session.sides[GameSession.AI].mana_max = 4
	main.session.sides[GameSession.AI].mana = 4
	main.session.sides[GameSession.AI].board = [_unit("discipline_committee", true), _unit("perfect_conductor", true), _unit("lead_performer", true)]
	main.draw_event_cursor = main.session.draw_events.size()
	main._render_battle()
	await process_frame
	await process_frame
	var image := root.get_texture().get_image()
	var error := image.save_png(OUTPUT_PATH)
	if error != OK:
		push_error("Failed to save battle capture: %s" % error_string(error))
		quit(1)
		return
	print("CAPTURED: %s" % OUTPUT_PATH)
	quit(0)

func _unit(card_id: String, can_attack: bool) -> Dictionary:
	var card := CardCatalog.get_card(card_id)
	return {
		"id": card.id,
		"name": card.name,
		"cost": card.cost,
		"attack": card.attack,
		"health": card.health,
		"max_health": card.health,
		"can_attack": can_attack,
		"text": String(card.get("text", "")),
		"trigger": String(card.get("trigger", "")),
		"trigger_amount": int(card.get("trigger_amount", 0)),
	}
