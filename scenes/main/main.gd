extends Control

const CARD_BACK_PATHS := {
	"eli": "res://assets/cards/backs/eli.png",
	"yoshiko": "res://assets/cards/backs/yoshiko.png",
	"kotori": "res://assets/cards/backs/kotori.png",
}
const AI_TURN_INTRO_DELAY := 0.75
const AI_ACTION_DELAY := 0.65
const BOARD_ROW_WIDTH := 720.0
const BOARD_MINION_WIDTH := 112.0
const BOARD_MINION_HEIGHT := 154.0
const HAND_CARD_SIZE := Vector2(96, 150)

var selected_hero_id := ""
var selected_card_ids: Array[String] = []
var card_buttons: Dictionary = {}
var card_copy_labels: Dictionary = {}
var selection_label: Label
var confirm_deck_button: Button
var session: GameSession
var mulligan_indices: Array[int] = []
var selected_attacker := -1
var selected_spell_hand_index := -1
var selected_minion_hand_index := -1
var selected_instant_spell_hand_index := -1
var power_targeting := false
var draw_event_cursor := 0
var deck_anchors: Dictionary = {}
var hand_anchors: Dictionary = {}
var board_anchors: Dictionary = {}
var hero_anchors: Dictionary = {}
var battle_root: Control
var deck_scope_filter := "all"
var deck_type_filter := "all"
var deck_cost_filter := -1
var deck_preview_card_id := ""
var deck_detail_box: VBoxContainer
var selected_strip: HBoxContainer
var selected_strip_title: Label
var ai_turn_running := false
var battle_message := ""
var battle_message_is_error := false
var end_turn_armed := false
var result_transition_running := false
var action_animation_running := false
var battle_focus_key := ""
var battle_focus_controls: Dictionary = {}
var test_mode_enabled := false
var test_ai_paused := true
var test_player_hero_id := "kotori"
var test_ai_hero_id := "eli"
var test_current_side := GameSession.PLAYER
var test_player_hand_ids: Array[String] = ["mutual_support", "healing_melody"]
var test_ai_hand_ids: Array[String] = ["perfect_conductor", "stage_helper"]
var test_player_board_specs: Array[Dictionary] = [{"id": "healing_lead", "health": 4}]
var test_ai_board_specs: Array[Dictionary] = [{"id": "steady_performer", "health": 3}]
var test_player_resources := {"health": 30, "mana": 7, "mana_max": 7, "crystals": 3, "stardust": 0, "pending_stardust": 0}
var test_ai_resources := {"health": 30, "mana": 7, "mana_max": 7, "crystals": 3, "stardust": 0, "pending_stardust": 0}

func _ready() -> void:
	var app_theme := Theme.new()
	app_theme.default_font_size = 18
	theme = app_theme
	_show_hero_selection()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _has_active_selection():
		_cancel_selection()

func _clear_screen() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

func _screen_box() -> VBoxContainer:
	_clear_screen()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box

func _title(text_value: String, size: int = 30) -> Label:
	var label := Label.new()
	label.text = text_value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	return label

func _show_hero_selection() -> void:
	test_mode_enabled = false
	var box := _screen_box()
	box.add_child(_title("学园偶像卡牌对战", 36))
	box.add_child(_title("选择角色", 24))
	var heroes_row := HBoxContainer.new()
	heroes_row.alignment = BoxContainer.ALIGNMENT_CENTER
	heroes_row.add_theme_constant_override("separation", 36)
	box.add_child(heroes_row)
	for hero: Dictionary in HeroCatalog.all_heroes():
		var panel := VBoxContainer.new()
		panel.custom_minimum_size = Vector2(260, 0)
		var portrait := TextureRect.new()
		portrait.texture = load(hero.portrait)
		portrait.custom_minimum_size = Vector2(220, 220)
		portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panel.add_child(portrait)
		var choose := Button.new()
		choose.text = "%s\n%s\n%s" % [hero.name, hero.role, hero.power_text]
		choose.custom_minimum_size = Vector2(250, 100)
		choose.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		choose.pressed.connect(_choose_hero.bind(String(hero.id)))
		panel.add_child(choose)
		heroes_row.add_child(panel)
	var rules := Label.new()
	rules.text = "30生命 · 费用1至7 · 随从死亡获得6点待结算星尘 · 10星尘转化1颗水晶"
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(rules)
	var test_mode := Button.new()
	test_mode.text = "战斗测试模式"
	test_mode.tooltip_text = "直接配置职业、手牌、战场、资源和当前回合"
	test_mode.custom_minimum_size = Vector2(260, 52)
	test_mode.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	test_mode.pressed.connect(_show_battle_test_setup)
	box.add_child(test_mode)

func _show_battle_test_setup() -> void:
	_clear_screen()
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var background := TextureRect.new()
	background.texture = load("res://assets/ui/battle-board.png")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color("#596270")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)
	var back := Button.new()
	back.text = "← 返回角色选择"
	back.pressed.connect(_show_hero_selection)
	_place_control(back, 0.015, 0.02, 0.17, 0.085)
	root.add_child(back)
	var heading := _title("战斗测试模式", 30)
	_place_control(heading, 0.34, 0.015, 0.66, 0.08)
	root.add_child(heading)
	var start := Button.new()
	start.text = "直接进入战斗"
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(_start_test_battle)
	_place_control(start, 0.82, 0.02, 0.985, 0.09)
	root.add_child(start)
	var scroll := ScrollContainer.new()
	_place_control(scroll, 0.015, 0.10, 0.985, 0.985)
	root.add_child(scroll)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 1210
	content.add_theme_constant_override("separation", 12)
	scroll.add_child(content)
	var match_panel := PanelContainer.new()
	match_panel.add_theme_stylebox_override("panel", _panel_style(Color("#101620ee"), Color("#8a734e"), 2, 8))
	content.add_child(match_panel)
	var match_row := HBoxContainer.new()
	match_row.add_theme_constant_override("separation", 16)
	match_panel.add_child(match_row)
	match_row.add_child(_test_labeled_hero_selector("玩家职业", test_player_hero_id, GameSession.PLAYER))
	match_row.add_child(_test_labeled_hero_selector("AI职业", test_ai_hero_id, GameSession.AI))
	var turn_box := VBoxContainer.new()
	turn_box.add_child(_filter_heading("当前回合"))
	var turn_selector := OptionButton.new()
	turn_selector.add_item("玩家回合")
	turn_selector.set_item_metadata(0, GameSession.PLAYER)
	turn_selector.add_item("AI回合")
	turn_selector.set_item_metadata(1, GameSession.AI)
	turn_selector.select(0 if test_current_side == GameSession.PLAYER else 1)
	turn_selector.item_selected.connect(_set_test_current_side.bind(turn_selector))
	turn_box.add_child(turn_selector)
	match_row.add_child(turn_box)
	var pause_box := VBoxContainer.new()
	pause_box.add_child(_filter_heading("AI控制"))
	var pause_ai := CheckBox.new()
	pause_ai.text = "暂停AI（可单步执行）"
	pause_ai.button_pressed = test_ai_paused
	pause_ai.toggled.connect(_set_test_ai_paused)
	pause_box.add_child(pause_ai)
	match_row.add_child(pause_box)
	var resource_row := HBoxContainer.new()
	resource_row.add_theme_constant_override("separation", 12)
	content.add_child(resource_row)
	resource_row.add_child(_make_test_resource_panel("玩家资源", GameSession.PLAYER))
	resource_row.add_child(_make_test_resource_panel("AI资源", GameSession.AI))
	var zone_row := HBoxContainer.new()
	zone_row.add_theme_constant_override("separation", 10)
	content.add_child(zone_row)
	zone_row.add_child(_make_test_hand_panel("玩家手牌", GameSession.PLAYER))
	zone_row.add_child(_make_test_board_panel("玩家战场", GameSession.PLAYER))
	zone_row.add_child(_make_test_hand_panel("AI手牌", GameSession.AI))
	zone_row.add_child(_make_test_board_panel("AI战场", GameSession.AI))

func _test_labeled_hero_selector(title_text: String, hero_id: String, side_index: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 220
	box.add_child(_filter_heading(title_text))
	var selector := OptionButton.new()
	var selected_index := 0
	for hero: Dictionary in HeroCatalog.all_heroes():
		selector.add_item(String(hero.name))
		selector.set_item_metadata(selector.item_count - 1, String(hero.id))
		if String(hero.id) == hero_id:
			selected_index = selector.item_count - 1
	selector.select(selected_index)
	selector.item_selected.connect(_set_test_hero.bind(selector, side_index))
	box.add_child(selector)
	return box

func _make_test_resource_panel(title_text: String, side_index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 590
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#111923e8"), Color("#587792" if side_index == GameSession.AI else "#745a82"), 2, 8))
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(_filter_heading(title_text))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	column.add_child(grid)
	var settings: Dictionary = test_player_resources if side_index == GameSession.PLAYER else test_ai_resources
	for entry in [["生命", "health", 1, 30], ["当前费用", "mana", 0, 7], ["费用上限", "mana_max", 0, 7], ["水晶", "crystals", 0, 3], ["星尘", "stardust", 0, 20], ["待结算", "pending_stardust", 0, 30]]:
		var label := Label.new()
		label.text = String(entry[0])
		grid.add_child(label)
		var spin := SpinBox.new()
		spin.min_value = float(entry[2])
		spin.max_value = float(entry[3])
		spin.value = float(settings[String(entry[1])])
		spin.custom_minimum_size.x = 78
		spin.value_changed.connect(_set_test_resource.bind(side_index, String(entry[1])))
		grid.add_child(spin)
	return panel

func _make_test_hand_panel(title_text: String, side_index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(290, 330)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#111720ed"), Color("#8a734e"), 2, 8))
	var column := VBoxContainer.new()
	panel.add_child(column)
	var ids: Array[String] = test_player_hand_ids if side_index == GameSession.PLAYER else test_ai_hand_ids
	column.add_child(_filter_heading("%s（%d/%d）" % [title_text, ids.size(), GameSession.MAX_HAND]))
	var selector := _make_test_card_selector(side_index, false)
	column.add_child(selector)
	var add := Button.new()
	add.text = "加入手牌"
	add.disabled = ids.size() >= GameSession.MAX_HAND
	add.pressed.connect(_test_add_hand_card.bind(side_index, selector))
	column.add_child(add)
	var list := VBoxContainer.new()
	column.add_child(list)
	for index in ids.size():
		var card := CardCatalog.get_card(ids[index])
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%d. %s" % [index + 1, card.name]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var remove := Button.new()
		remove.text = "移除"
		remove.pressed.connect(_test_remove_hand_card.bind(side_index, index))
		row.add_child(remove)
		list.add_child(row)
	return panel

func _make_test_board_panel(title_text: String, side_index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(290, 330)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#111720ed"), Color("#8a734e"), 2, 8))
	var column := VBoxContainer.new()
	panel.add_child(column)
	var specs: Array[Dictionary] = test_player_board_specs if side_index == GameSession.PLAYER else test_ai_board_specs
	column.add_child(_filter_heading("%s（%d/%d）" % [title_text, specs.size(), GameSession.MAX_BOARD]))
	var selector := _make_test_card_selector(side_index, true)
	column.add_child(selector)
	var add_row := HBoxContainer.new()
	var health := SpinBox.new()
	health.min_value = 1
	health.max_value = 30
	health.value = 1
	health.tooltip_text = "加入战场时的当前生命"
	add_row.add_child(health)
	var add := Button.new()
	add.text = "加入战场"
	add.disabled = specs.size() >= GameSession.MAX_BOARD
	add.pressed.connect(_test_add_board_unit.bind(side_index, selector, health))
	add_row.add_child(add)
	column.add_child(add_row)
	for index in specs.size():
		var spec: Dictionary = specs[index]
		var card := CardCatalog.get_card(String(spec.id))
		var row := HBoxContainer.new()
		var label := Label.new()
		label.text = "%d. %s" % [index + 1, card.name]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var hp := SpinBox.new()
		hp.min_value = 1
		hp.max_value = int(card.health)
		hp.value = clampi(int(spec.health), 1, int(card.health))
		hp.custom_minimum_size.x = 72
		hp.value_changed.connect(_set_test_board_health.bind(side_index, index))
		row.add_child(hp)
		var remove := Button.new()
		remove.text = "移除"
		remove.pressed.connect(_test_remove_board_unit.bind(side_index, index))
		row.add_child(remove)
		column.add_child(row)
	return panel

func _make_test_card_selector(side_index: int, minions_only: bool) -> OptionButton:
	var selector := OptionButton.new()
	var hero_id := test_player_hero_id if side_index == GameSession.PLAYER else test_ai_hero_id
	for card: Dictionary in CardCatalog.available_cards(hero_id):
		if minions_only and String(card.type) != "minion":
			continue
		selector.add_item("%d费 · %s" % [card.cost, card.name])
		selector.set_item_metadata(selector.item_count - 1, String(card.id))
	return selector

func _set_test_hero(index: int, selector: OptionButton, side_index: int) -> void:
	var hero_id := String(selector.get_item_metadata(index))
	if side_index == GameSession.PLAYER:
		test_player_hero_id = hero_id
		test_player_hand_ids.clear()
		test_player_board_specs.clear()
	else:
		test_ai_hero_id = hero_id
		test_ai_hand_ids.clear()
		test_ai_board_specs.clear()
	_show_battle_test_setup()

func _set_test_current_side(index: int, selector: OptionButton) -> void:
	test_current_side = int(selector.get_item_metadata(index))

func _set_test_ai_paused(value: bool) -> void:
	test_ai_paused = value

func _set_test_resource(value: float, side_index: int, key: String) -> void:
	var settings: Dictionary = test_player_resources if side_index == GameSession.PLAYER else test_ai_resources
	settings[key] = int(value)
	if key == "mana_max" and int(settings.mana) > int(settings.mana_max):
		settings.mana = int(settings.mana_max)

func _test_add_hand_card(side_index: int, selector: OptionButton) -> void:
	if selector.item_count == 0:
		return
	var card_id := String(selector.get_item_metadata(selector.selected))
	if side_index == GameSession.PLAYER:
		if test_player_hand_ids.size() < GameSession.MAX_HAND:
			test_player_hand_ids.append(card_id)
	else:
		if test_ai_hand_ids.size() < GameSession.MAX_HAND:
			test_ai_hand_ids.append(card_id)
	_show_battle_test_setup()

func _test_remove_hand_card(side_index: int, index: int) -> void:
	var ids: Array[String] = test_player_hand_ids if side_index == GameSession.PLAYER else test_ai_hand_ids
	if index >= 0 and index < ids.size():
		ids.remove_at(index)
	_show_battle_test_setup()

func _test_add_board_unit(side_index: int, selector: OptionButton, health: SpinBox) -> void:
	if selector.item_count == 0:
		return
	var card_id := String(selector.get_item_metadata(selector.selected))
	var card := CardCatalog.get_card(card_id)
	var spec := {"id": card_id, "health": clampi(int(health.value), 1, int(card.health))}
	if side_index == GameSession.PLAYER:
		if test_player_board_specs.size() < GameSession.MAX_BOARD:
			test_player_board_specs.append(spec)
	else:
		if test_ai_board_specs.size() < GameSession.MAX_BOARD:
			test_ai_board_specs.append(spec)
	_show_battle_test_setup()

func _set_test_board_health(value: float, side_index: int, index: int) -> void:
	var specs: Array[Dictionary] = test_player_board_specs if side_index == GameSession.PLAYER else test_ai_board_specs
	if index >= 0 and index < specs.size():
		specs[index].health = int(value)

func _test_remove_board_unit(side_index: int, index: int) -> void:
	var specs: Array[Dictionary] = test_player_board_specs if side_index == GameSession.PLAYER else test_ai_board_specs
	if index >= 0 and index < specs.size():
		specs.remove_at(index)
	_show_battle_test_setup()

func _start_test_battle() -> void:
	test_mode_enabled = true
	selected_hero_id = test_player_hero_id
	selected_card_ids = CardCatalog.recommended_deck(test_player_hero_id)
	session = GameSession.new()
	session.setup(test_player_hero_id, test_ai_hero_id, selected_card_ids, 20260720)
	session.phase = "battle"
	session.current_side = test_current_side
	session.log.clear()
	session.log.append("战斗测试模式：已载入自定义局面。")
	_apply_test_side(GameSession.PLAYER, test_player_hand_ids, test_player_board_specs, test_player_resources)
	_apply_test_side(GameSession.AI, test_ai_hand_ids, test_ai_board_specs, test_ai_resources)
	draw_event_cursor = session.draw_events.size()
	_clear_targeting_state()
	end_turn_armed = false
	battle_message = "测试局面已载入"
	battle_message_is_error = false
	_render_battle()
	await _run_ai_if_needed()

func _apply_test_side(side_index: int, hand_ids: Array[String], board_specs: Array[Dictionary], settings: Dictionary) -> void:
	var side: Dictionary = session.sides[side_index]
	side.health = int(settings.health)
	side.mana_max = int(settings.mana_max)
	side.mana = mini(int(settings.mana), int(settings.mana_max))
	side.crystals = int(settings.crystals)
	side.stardust = int(settings.stardust)
	side.pending_stardust = int(settings.pending_stardust)
	side.power_used = false
	side.fatigue = 0
	side.hand.clear()
	for card_id: String in hand_ids:
		side.hand.append(CardCatalog.get_card(card_id))
	side.deck.clear()
	for card_id: String in CardCatalog.recommended_deck(String(side.hero.id)):
		side.deck.append(CardCatalog.get_card(card_id))
	side.board.clear()
	for spec: Dictionary in board_specs:
		var card := CardCatalog.get_card(String(spec.id))
		if card.is_empty() or String(card.type) != "minion":
			continue
		side.board.append({
			"id": card.id,
			"name": card.name,
			"cost": card.cost,
			"attack": card.attack,
			"health": clampi(int(spec.health), 1, int(card.health)),
			"max_health": card.health,
			"can_attack": side_index == test_current_side,
			"trigger": String(card.get("trigger", "")),
			"trigger_amount": int(card.get("trigger_amount", card.get("amount", 0))),
			"text": String(card.get("text", "")),
		})

func _choose_hero(hero_id: String) -> void:
	selected_hero_id = hero_id
	selected_card_ids.clear()
	deck_scope_filter = "all"
	deck_type_filter = "all"
	deck_cost_filter = -1
	deck_preview_card_id = ""
	_show_deck_builder()

func _show_deck_builder() -> void:
	_clear_screen()
	var hero := HeroCatalog.get_hero(selected_hero_id)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var background := TextureRect.new()
	background.texture = load("res://assets/ui/battle-board.png")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color("#667080")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(background)
	var back := Button.new()
	back.text = "← 返回角色选择"
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(_show_hero_selection)
	_place_control(back, 0.015, 0.025, 0.17, 0.095)
	root.add_child(back)
	var heading := _title("%s的20张测试牌组" % hero.name, 30)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place_control(heading, 0.28, 0.015, 0.72, 0.075)
	root.add_child(heading)
	selection_label = _title("已选择 %d/%d · 同名最多%d张" % [selected_card_ids.size(), CardCatalog.DECK_SIZE, CardCatalog.MAX_COPIES_PER_CARD], 22)
	_place_control(selection_label, 0.38, 0.075, 0.62, 0.13)
	root.add_child(selection_label)
	var sidebar := PanelContainer.new()
	sidebar.add_theme_stylebox_override("panel", _panel_style(Color("#101620e8"), Color("#8a734e"), 2, 8))
	_place_control(sidebar, 0.012, 0.15, 0.18, 0.88)
	root.add_child(sidebar)
	var filters := VBoxContainer.new()
	filters.add_theme_constant_override("separation", 9)
	sidebar.add_child(filters)
	filters.add_child(_filter_heading("按费用筛选"))
	var cost_grid := GridContainer.new()
	cost_grid.columns = 4
	cost_grid.add_theme_constant_override("h_separation", 5)
	cost_grid.add_theme_constant_override("v_separation", 5)
	filters.add_child(cost_grid)
	for cost_value in [-1, 1, 2, 3, 4, 5, 6, 7]:
		var cost_button := Button.new()
		cost_button.text = "全部" if cost_value == -1 else ("7+" if cost_value == 7 else str(cost_value))
		cost_button.toggle_mode = true
		cost_button.button_pressed = deck_cost_filter == cost_value
		cost_button.custom_minimum_size = Vector2(42, 38)
		cost_button.pressed.connect(_set_deck_cost_filter.bind(cost_value))
		cost_grid.add_child(cost_button)
	filters.add_child(HSeparator.new())
	filters.add_child(_filter_heading("按类型筛选"))
	for type_entry in [["all", "全部"], ["minion", "随从"], ["spell", "法术"]]:
		var type_button := Button.new()
		type_button.text = String(type_entry[1])
		type_button.toggle_mode = true
		type_button.button_pressed = deck_type_filter == String(type_entry[0])
		type_button.pressed.connect(_set_deck_type_filter.bind(String(type_entry[0])))
		filters.add_child(type_button)
	filters.add_child(HSeparator.new())
	filters.add_child(_filter_heading("按来源筛选"))
	for scope_entry in [["all", "全部"], ["public", "公共卡"], ["class", "职业卡"]]:
		var scope_button := Button.new()
		scope_button.text = String(scope_entry[1])
		scope_button.toggle_mode = true
		scope_button.button_pressed = deck_scope_filter == String(scope_entry[0])
		scope_button.pressed.connect(_set_deck_scope_filter.bind(String(scope_entry[0])))
		filters.add_child(scope_button)
	var reset := Button.new()
	reset.text = "重置筛选"
	reset.pressed.connect(_reset_deck_filters)
	filters.add_child(reset)
	var recommended := Button.new()
	recommended.text = "一键使用推荐牌组"
	recommended.tooltip_text = "载入与AI平衡测试相同的20张推荐牌组"
	recommended.pressed.connect(_use_recommended_deck)
	filters.add_child(recommended)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 0)
	_place_control(tabs, 0.195, 0.15, 0.80, 0.225)
	root.add_child(tabs)
	for tab_entry in [["all", "全部卡牌"], ["public", "公共卡牌"], ["class", "职业卡牌"]]:
		var tab := Button.new()
		tab.text = String(tab_entry[1])
		tab.toggle_mode = true
		tab.button_pressed = deck_scope_filter == String(tab_entry[0])
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(_set_deck_scope_filter.bind(String(tab_entry[0])))
		tabs.add_child(tab)
	var card_pool := PanelContainer.new()
	card_pool.add_theme_stylebox_override("panel", _panel_style(Color("#0d1420e6"), Color("#796747"), 2, 8))
	_place_control(card_pool, 0.19, 0.225, 0.80, 0.835)
	root.add_child(card_pool)
	var scroll := ScrollContainer.new()
	card_pool.add_child(scroll)
	var grouped_cards := VBoxContainer.new()
	grouped_cards.custom_minimum_size.x = 690
	grouped_cards.add_theme_constant_override("separation", 8)
	scroll.add_child(grouped_cards)
	card_buttons.clear()
	var visible_cards := _filtered_deck_cards()
	card_copy_labels.clear()
	for cost in range(1, 8):
		var cost_cards: Array[Dictionary] = []
		for card: Dictionary in visible_cards:
			if int(card.cost) == cost:
				cost_cards.append(card)
		if cost_cards.is_empty():
			continue
		var cost_label := Label.new()
		cost_label.text = "◆ %d费用（%d）" % [cost, cost_cards.size()]
		cost_label.add_theme_font_size_override("font_size", 18)
		grouped_cards.add_child(cost_label)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		grouped_cards.add_child(grid)
		for card: Dictionary in cost_cards:
			var button := Button.new()
			_configure_card_button(button, card, selected_hero_id, Vector2(132, 198))
			button.pressed.connect(_on_card_added.bind(String(card.id)))
			button.mouse_entered.connect(_show_deck_card_detail.bind(String(card.id)))
			var copy_badge := _make_stat_badge("", Color("#1b3f2b"), Color("#bce3c5"), 13)
			copy_badge.visible = false
			button.add_child(copy_badge)
			_place_control(copy_badge, 0.36, 0.015, 0.64, 0.16)
			card_buttons[card.id] = button
			card_copy_labels[card.id] = copy_badge
			grid.add_child(button)
	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", _panel_style(Color("#101620ef"), Color("#8a734e"), 2, 8))
	_place_control(detail_panel, 0.81, 0.15, 0.985, 0.835)
	root.add_child(detail_panel)
	deck_detail_box = VBoxContainer.new()
	deck_detail_box.alignment = BoxContainer.ALIGNMENT_CENTER
	deck_detail_box.add_theme_constant_override("separation", 10)
	detail_panel.add_child(deck_detail_box)
	_refresh_deck_detail()
	var selected_panel := PanelContainer.new()
	selected_panel.add_theme_stylebox_override("panel", _panel_style(Color("#101620ef"), Color("#8a734e"), 2, 8))
	_place_control(selected_panel, 0.19, 0.85, 0.73, 0.985)
	root.add_child(selected_panel)
	var selected_box := VBoxContainer.new()
	selected_panel.add_child(selected_box)
	selected_strip_title = Label.new()
	selected_strip_title.text = "已选卡牌  %d/%d（点击下方已选牌可移除）" % [selected_card_ids.size(), CardCatalog.DECK_SIZE]
	selected_box.add_child(selected_strip_title)
	selected_strip = HBoxContainer.new()
	selected_strip.add_theme_constant_override("separation", 5)
	selected_box.add_child(selected_strip)
	_refresh_selected_strip()
	confirm_deck_button = Button.new()
	confirm_deck_button.text = "确认并开始测试"
	confirm_deck_button.add_theme_font_size_override("font_size", 20)
	confirm_deck_button.disabled = selected_card_ids.size() != CardCatalog.DECK_SIZE
	confirm_deck_button.pressed.connect(_start_match)
	_place_control(confirm_deck_button, 0.81, 0.85, 0.985, 0.985)
	root.add_child(confirm_deck_button)
	_refresh_card_selection_state()

func _filter_heading(text_value: String) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", 18)
	return label

func _filtered_deck_cards() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for card: Dictionary in CardCatalog.available_cards(selected_hero_id):
		var is_class_card := card.has("class_id")
		if deck_scope_filter == "public" and is_class_card:
			continue
		if deck_scope_filter == "class" and not is_class_card:
			continue
		if deck_type_filter != "all" and String(card.type) != deck_type_filter:
			continue
		if deck_cost_filter >= 0 and int(card.cost) != deck_cost_filter:
			continue
		result.append(card)
	return result

func _set_deck_cost_filter(value: int) -> void:
	deck_cost_filter = value
	_show_deck_builder()

func _set_deck_type_filter(value: String) -> void:
	deck_type_filter = value
	_show_deck_builder()

func _set_deck_scope_filter(value: String) -> void:
	deck_scope_filter = value
	_show_deck_builder()

func _reset_deck_filters() -> void:
	deck_cost_filter = -1
	deck_type_filter = "all"
	deck_scope_filter = "all"
	_show_deck_builder()

func _use_recommended_deck() -> void:
	selected_card_ids = CardCatalog.recommended_deck(selected_hero_id)
	deck_preview_card_id = ""
	_refresh_card_selection_state()
	_refresh_deck_detail()

func _show_deck_card_detail(card_id: String) -> void:
	deck_preview_card_id = card_id
	_refresh_deck_detail()

func _refresh_deck_detail() -> void:
	if deck_detail_box == null or not is_instance_valid(deck_detail_box):
		return
	for child in deck_detail_box.get_children():
		deck_detail_box.remove_child(child)
		child.queue_free()
	var card := CardCatalog.get_card(deck_preview_card_id)
	if card.is_empty():
		var placeholder := PanelContainer.new()
		placeholder.custom_minimum_size = Vector2(165, 250)
		placeholder.add_theme_stylebox_override("panel", _panel_style(Color.BLACK, Color("#665a48"), 2, 8))
		var prompt := Label.new()
		prompt.text = "选择一张卡牌\n查看详情"
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt.add_theme_font_size_override("font_size", 20)
		placeholder.add_child(prompt)
		deck_detail_box.add_child(placeholder)
		return
	var preview := Button.new()
	preview.disabled = true
	_configure_card_button(preview, card, selected_hero_id, Vector2(165, 248))
	deck_detail_box.add_child(preview)
	var details := Label.new()
	details.text = "%s\n%s" % ["职业卡" if card.has("class_id") else "公共卡", "法术" if card.type == "spell" else "随从"]
	details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	deck_detail_box.add_child(details)

func _refresh_selected_strip() -> void:
	if selected_strip == null or not is_instance_valid(selected_strip):
		return
	if selected_strip_title != null and is_instance_valid(selected_strip_title):
		selected_strip_title.text = "已选卡牌  %d/%d（点击下方已选牌可移除）" % [selected_card_ids.size(), CardCatalog.DECK_SIZE]
	for child in selected_strip.get_children():
		selected_strip.remove_child(child)
		child.queue_free()
	for index in CardCatalog.DECK_SIZE:
		var slot := Button.new()
		slot.custom_minimum_size = Vector2(26, 28)
		slot.add_theme_font_size_override("font_size", 13)
		if index < selected_card_ids.size():
			var card := CardCatalog.get_card(selected_card_ids[index])
			slot.text = str(card.cost)
			slot.tooltip_text = String(card.name)
			slot.pressed.connect(_remove_selected_card.bind(index))
		else:
			slot.text = str(index + 1)
			slot.disabled = true
		slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		selected_strip.add_child(slot)

func _on_card_added(card_id: String) -> void:
	deck_preview_card_id = card_id
	if selected_card_ids.size() >= CardCatalog.DECK_SIZE:
		return
	if selected_card_ids.count(card_id) >= CardCatalog.MAX_COPIES_PER_CARD:
		return
	selected_card_ids.append(card_id)
	_refresh_card_selection_state()
	_refresh_deck_detail()

func _remove_selected_card(index: int) -> void:
	if index < 0 or index >= selected_card_ids.size():
		return
	selected_card_ids.remove_at(index)
	_refresh_card_selection_state()

func _refresh_card_selection_state() -> void:
	if selection_label == null:
		return
	selection_label.text = "已选择 %d/%d · 同名最多%d张" % [selected_card_ids.size(), CardCatalog.DECK_SIZE, CardCatalog.MAX_COPIES_PER_CARD]
	confirm_deck_button.disabled = selected_card_ids.size() != CardCatalog.DECK_SIZE
	_refresh_selected_strip()
	for card_id: String in card_buttons:
		var button: Button = card_buttons[card_id]
		var copies := selected_card_ids.count(card_id)
		button.disabled = selected_card_ids.size() >= CardCatalog.DECK_SIZE or copies >= CardCatalog.MAX_COPIES_PER_CARD
		button.modulate = Color(0.55, 0.55, 0.58, 0.82) if button.disabled else Color.WHITE
		var copy_badge: Label = card_copy_labels.get(card_id)
		if copy_badge != null:
			copy_badge.text = "×%d" % copies
			copy_badge.visible = copies > 0

func _start_match() -> void:
	if not CardCatalog.validate_selection(selected_card_ids, selected_hero_id).is_empty():
		return
	test_mode_enabled = false
	_clear_targeting_state()
	end_turn_armed = false
	result_transition_running = false
	battle_message = ""
	battle_message_is_error = false
	var opponents: Array[String] = []
	for hero: Dictionary in HeroCatalog.all_heroes():
		if hero.id != selected_hero_id:
			opponents.append(hero.id)
	var ai_hero_id := opponents[randi() % opponents.size()]
	session = GameSession.new()
	session.setup(selected_hero_id, ai_hero_id, selected_card_ids)
	draw_event_cursor = 0
	mulligan_indices.clear()
	_show_mulligan()

func _show_mulligan() -> void:
	var box := _screen_box()
	box.add_child(_title("更换起手牌", 30))
	box.add_child(_title("选择任意卡牌换回牌库", 18))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(row)
	for index in session.sides[GameSession.PLAYER].hand.size():
		var card: Dictionary = session.sides[GameSession.PLAYER].hand[index]
		var button := Button.new()
		button.toggle_mode = true
		_configure_card_button(button, card, selected_hero_id, Vector2(150, 225))
		button.toggled.connect(_toggle_mulligan.bind(index))
		row.add_child(button)
	var confirm := Button.new()
	confirm.text = "确认起手"
	confirm.custom_minimum_size.y = 52
	confirm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	confirm.pressed.connect(_confirm_mulligan)
	box.add_child(confirm)

func _toggle_mulligan(pressed: bool, index: int) -> void:
	if pressed and not mulligan_indices.has(index):
		mulligan_indices.append(index)
	elif not pressed:
		mulligan_indices.erase(index)

func _confirm_mulligan() -> void:
	draw_event_cursor = session.draw_events.size()
	session.confirm_player_mulligan(mulligan_indices)
	_render_battle()
	await _run_ai_if_needed()

func _run_ai_if_needed() -> void:
	if session == null or session.phase != "battle" or session.current_side != GameSession.AI or ai_turn_running:
		return
	if test_mode_enabled and test_ai_paused:
		return
	ai_turn_running = true
	_clear_targeting_state()
	battle_message = "对方回合开始"
	battle_message_is_error = false
	session.begin_auto_turn(GameSession.AI)
	_render_battle()
	await get_tree().create_timer(AI_TURN_INTRO_DELAY).timeout
	while session.phase == "battle" and session.current_side == GameSession.AI:
		var action := session.auto_play_next_action()
		if not bool(action.get("performed", false)):
			break
		if String(action.get("type", "")) == "attack":
			await _animate_attack_action(action)
		battle_message = String(action.get("text", "对方正在行动"))
		battle_message_is_error = false
		if session.is_game_over():
			_render_battle(true)
			await get_tree().create_timer(AI_ACTION_DELAY).timeout
			break
		_render_battle()
		await get_tree().create_timer(AI_ACTION_DELAY).timeout
	ai_turn_running = false
	if session != null and not session.is_game_over():
		battle_message = "轮到你行动"
		battle_message_is_error = false
		_render_battle()
	elif session != null and session.is_game_over():
		_show_result()

func _test_step_ai() -> void:
	if not test_mode_enabled or not test_ai_paused or session == null or session.phase != "battle" or session.current_side != GameSession.AI:
		return
	if session.auto_side != GameSession.AI:
		session.begin_auto_turn(GameSession.AI)
	var action := session.auto_play_next_action()
	if bool(action.get("performed", false)):
		battle_message = String(action.get("text", "AI已执行一步"))
		battle_message_is_error = false
	else:
		battle_message = "AI当前没有可执行动作"
		battle_message_is_error = true
	_render_battle()

func _render_battle(force_battle_view: bool = false) -> void:
	if session.is_game_over() and not force_battle_view:
		if not ai_turn_running and not result_transition_running:
			result_transition_running = true
			_render_battle(true)
			_show_result_after_delay()
		return
	_remember_battle_focus()
	_clear_screen()
	var battle := Control.new()
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle.gui_input.connect(_battle_background_input)
	add_child(battle)
	battle_root = battle
	var background := TextureRect.new()
	background.texture = load("res://assets/ui/battle-board.png")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(background)
	if test_mode_enabled:
		var test_toolbar := HBoxContainer.new()
		test_toolbar.alignment = BoxContainer.ALIGNMENT_END
		test_toolbar.add_theme_constant_override("separation", 6)
		_place_control(test_toolbar, 0.70, 0.015, 0.985, 0.085)
		battle.add_child(test_toolbar)
		var configure := Button.new()
		configure.text = "测试配置"
		configure.pressed.connect(_show_battle_test_setup)
		test_toolbar.add_child(configure)
		if test_ai_paused and session.current_side == GameSession.AI:
			var step_ai := Button.new()
			step_ai.text = "执行AI一步"
			step_ai.pressed.connect(_test_step_ai)
			test_toolbar.add_child(step_ai)
	var ai_side: Dictionary = session.sides[GameSession.AI]
	var player_side: Dictionary = session.sides[GameSession.PLAYER]
	deck_anchors.clear()
	hand_anchors.clear()
	board_anchors.clear()
	hero_anchors.clear()
	battle_focus_controls.clear()
	var ai_hand := _make_hidden_hand(ai_side.hand.size(), String(ai_side.hero.id), GameSession.AI)
	_place_control(ai_hand, 0.34, -0.025, 0.72, 0.13)
	battle.add_child(ai_hand)
	var ai_hero_panel := _make_hero_panel(GameSession.AI)
	_place_control(ai_hero_panel, 0.025, 0.025, 0.235, 0.285)
	battle.add_child(ai_hero_panel)
	var ai_deck := _make_deck_pile(String(ai_side.hero.id), ai_side.deck.size(), GameSession.AI)
	_place_control(ai_deck, 0.79, 0.29, 0.85, 0.47)
	battle.add_child(ai_deck)
	var ai_board := _make_board(GameSession.AI)
	_place_control(ai_board, 0.245, 0.145, 0.835, 0.475)
	battle.add_child(ai_board)
	var player_board := _make_board(GameSession.PLAYER)
	_place_control(player_board, 0.245, 0.505, 0.835, 0.755)
	battle.add_child(player_board)
	var prompt_text := _battle_prompt()
	if not battle_message.is_empty() or not _selection_instruction().is_empty():
		var prompt_panel := PanelContainer.new()
		prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prompt_panel.z_index = 20
		prompt_panel.add_theme_stylebox_override("panel", _panel_style(Color("#111720e8"), Color("#b79a67"), 2, 12))
		var prompt_label := Label.new()
		prompt_label.text = prompt_text
		prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		prompt_label.add_theme_font_size_override("font_size", 14)
		if battle_message_is_error:
			prompt_label.add_theme_color_override("font_color", Color("#ffb1a8"))
		prompt_panel.add_child(prompt_label)
		_place_control(prompt_panel, 0.31, 0.42, 0.77, 0.49)
		battle.add_child(prompt_panel)
	var player_hero_panel := _make_hero_panel(GameSession.PLAYER)
	_place_control(player_hero_panel, 0.025, 0.69, 0.235, 0.965)
	battle.add_child(player_hero_panel)
	var player_deck := _make_deck_pile(String(player_side.hero.id), player_side.deck.size(), GameSession.PLAYER)
	_place_control(player_deck, 0.79, 0.53, 0.85, 0.71)
	battle.add_child(player_deck)
	var hand_row := HBoxContainer.new()
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.add_theme_constant_override("separation", 5)
	hand_anchors[GameSession.PLAYER] = hand_row
	_place_control(hand_row, 0.245, 0.775, 0.79, 0.995)
	battle.add_child(hand_row)
	var hand_card_width := HAND_CARD_SIZE.x
	if not player_side.hand.is_empty():
		hand_card_width = minf(hand_card_width, floor((696.0 - 5.0 * float(player_side.hand.size() - 1)) / float(player_side.hand.size())))
	var hand_card_size := Vector2(maxf(72.0, hand_card_width), HAND_CARD_SIZE.y)
	for index in player_side.hand.size():
		var card: Dictionary = player_side.hand[index]
		var card_button := Button.new()
		_configure_card_button(card_button, card, String(player_side.hero.id), hand_card_size)
		_register_battle_focus(card_button, "hand:%d" % index)
		var playability := session.card_playability(GameSession.PLAYER, index)
		card_button.disabled = not bool(playability.playable)
		card_button.toggle_mode = true
		card_button.button_pressed = index == selected_spell_hand_index or index == selected_minion_hand_index or index == selected_instant_spell_hand_index
		if card_button.disabled:
			card_button.modulate = Color(0.55, 0.55, 0.58, 0.82)
			var unavailable_reason := String(playability.reason)
			card_button.tooltip_text += "\n不可使用：%s" % unavailable_reason
			card_button.accessibility_description = "%s。当前不可使用：%s" % [_card_text(card), unavailable_reason]
			_add_unavailable_badge(card_button, unavailable_reason)
		card_button.pressed.connect(_play_card.bind(index))
		hand_row.add_child(card_button)
		card_button.rotation_degrees = float(index) * 1.4 - float(player_side.hand.size() - 1) * 0.7
	var left_log := PanelContainer.new()
	left_log.add_theme_stylebox_override("panel", _panel_style(Color("#17171dcc"), Color("#8b7255"), 2, 8))
	left_log.clip_contents = true
	var log_column := VBoxContainer.new()
	log_column.add_theme_constant_override("separation", 5)
	var log_title := Label.new()
	log_title.text = "战斗记录"
	log_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_title.add_theme_font_size_override("font_size", 15)
	log_title.add_theme_color_override("font_color", Color("#d8c5a5"))
	log_column.add_child(log_title)
	var log_scroll := ScrollContainer.new()
	log_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	log_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	log_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var log_label := Label.new()
	log_label.text = "\n".join(session.log.slice(maxi(0, session.log.size() - 12)))
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("font_size", 13)
	log_label.add_theme_constant_override("line_spacing", 4)
	log_scroll.add_child(log_label)
	log_column.add_child(log_scroll)
	left_log.add_child(log_column)
	_place_control(left_log, 0.04, 0.37, 0.225, 0.665)
	battle.add_child(left_log)
	log_scroll.set_deferred("scroll_vertical", 1000000)
	var right_bar := Control.new()
	_place_control(right_bar, 0.86, 0.12, 0.975, 0.92)
	battle.add_child(right_bar)
	var ai_resource_panel := PanelContainer.new()
	ai_resource_panel.add_theme_stylebox_override("panel", _panel_style(Color("#111923dd"), Color("#587792"), 2, 10))
	var ai_resource_label := Label.new()
	ai_resource_label.text = "对方资源\n费用  %d/%d\n水晶  %d/3\n星尘  %d\n待结算  +%d" % [ai_side.mana, ai_side.mana_max, ai_side.crystals, ai_side.stardust, ai_side.pending_stardust]
	ai_resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ai_resource_label.add_theme_font_size_override("font_size", 16)
	ai_resource_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ai_resource_panel.add_child(ai_resource_label)
	right_bar.add_child(ai_resource_panel)
	_place_control(ai_resource_panel, 0.0, 0.0, 1.0, 0.22)
	var turn_status := Label.new()
	turn_status.text = "AI已暂停" if test_mode_enabled and test_ai_paused and session.current_side == GameSession.AI else ("对方行动中" if ai_turn_running else ("你的回合" if session.current_side == GameSession.PLAYER else "敌方回合"))
	turn_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_status.custom_minimum_size.y = 92
	turn_status.add_theme_font_size_override("font_size", 22)
	turn_status.add_theme_stylebox_override("normal", _panel_style(Color("#10263bdd"), Color("#b79a67"), 3, 46))
	right_bar.add_child(turn_status)
	_place_control(turn_status, 0.0, 0.24, 1.0, 0.40)
	var end_turn := Button.new()
	end_turn.text = "确认结束回合" if end_turn_armed else "结束回合"
	end_turn.custom_minimum_size = Vector2(0, 60)
	end_turn.add_theme_font_size_override("font_size", 22)
	end_turn.disabled = session.current_side != GameSession.PLAYER
	end_turn.accessibility_name = end_turn.text
	end_turn.pressed.connect(_end_player_turn)
	right_bar.add_child(end_turn)
	_register_battle_focus(end_turn, "end_turn")
	_place_control(end_turn, 0.0, 0.42, 1.0, 0.53)
	var resource_panel := PanelContainer.new()
	resource_panel.add_theme_stylebox_override("panel", _panel_style(Color("#16131dcc"), Color("#745a82"), 2, 10))
	var resource_label := Label.new()
	resource_label.text = "己方资源\n费用  %d/%d\n水晶  %d/3\n星尘  %d\n待结算  +%d" % [player_side.mana, player_side.mana_max, player_side.crystals, player_side.stardust, player_side.pending_stardust]
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resource_label.add_theme_font_size_override("font_size", 16)
	resource_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resource_panel.add_child(resource_label)
	right_bar.add_child(resource_panel)
	_place_control(resource_panel, 0.0, 0.55, 1.0, 0.77)
	if selected_instant_spell_hand_index >= 0:
		var confirm_spell := Button.new()
		confirm_spell.text = "确认施放"
		confirm_spell.accessibility_name = confirm_spell.text
		confirm_spell.pressed.connect(_confirm_instant_spell)
		right_bar.add_child(confirm_spell)
		_register_battle_focus(confirm_spell, "confirm_spell")
		_place_control(confirm_spell, 0.0, 0.80, 1.0, 0.89)
	if _has_active_selection():
		var cancel := Button.new()
		cancel.text = "取消选择（Esc）"
		cancel.accessibility_name = "取消当前选择"
		cancel.pressed.connect(_cancel_selection)
		right_bar.add_child(cancel)
		_register_battle_focus(cancel, "cancel")
		_place_control(cancel, 0.0, 0.91, 1.0, 1.0)
	call_deferred("_restore_battle_focus")
	call_deferred("_animate_pending_draws")

func _configure_card_button(button: Button, card: Dictionary, hero_id: String, card_size: Vector2) -> void:
	button.text = ""
	button.accessibility_name = String(card.name)
	button.accessibility_description = _card_text(card)
	button.custom_minimum_size = card_size
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.clip_contents = true
	button.tooltip_text = _card_text(card)
	var accent := _hero_accent(hero_id)
	var card_style := _panel_style(Color("#17171b"), accent, 2, maxi(5, int(card_size.x * 0.05)))
	var hover_style := _panel_style(Color("#22232a"), accent.lightened(0.22), 4, maxi(5, int(card_size.x * 0.05)))
	var pressed_style := _panel_style(Color("#30291b"), Color("#ffe08a"), 5, maxi(5, int(card_size.x * 0.05)))
	var disabled_style := _panel_style(Color("#0c0c0f"), Color("#494952"), 2, maxi(5, int(card_size.x * 0.05)))
	button.add_theme_stylebox_override("normal", card_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("hover_pressed", pressed_style.duplicate())
	button.add_theme_stylebox_override("disabled", disabled_style)
	var focus_style := hover_style.duplicate()
	focus_style.border_color = Color("#fff2a8")
	focus_style.set_border_width_all(5)
	button.add_theme_stylebox_override("focus", focus_style)
	var art_panel := PanelContainer.new()
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_theme_stylebox_override("panel", _panel_style(Color.BLACK, Color("#55515a"), 1, 2))
	button.add_child(art_panel)
	_place_control(art_panel, 0.035, 0.025, 0.965, 0.50)
	var art_placeholder := Label.new()
	art_placeholder.text = "图片待制作"
	art_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_placeholder.add_theme_color_override("font_color", Color.WHITE)
	art_placeholder.add_theme_font_size_override("font_size", maxi(10, int(card_size.x * 0.085)))
	art_panel.add_child(art_placeholder)
	var is_minion := String(card.type) != "spell"
	var text_panel := PanelContainer.new()
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_panel.add_theme_stylebox_override("panel", _panel_style(Color("#ded5c7"), Color("#675d52"), 1, 3))
	button.add_child(text_panel)
	_place_control(text_panel, 0.035, 0.47, 0.965, 0.975)
	var title := Label.new()
	title.text = String(card.name)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#231f1b"))
	title.add_theme_font_size_override("font_size", maxi(11, int(card_size.x * 0.10)))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	_place_control(title, 0.10, 0.49, 0.90, 0.60)
	var body := Label.new()
	var body_text := _card_body_text(card)
	body.text = body_text
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color("#342e28"))
	var body_font_size := maxi(9, int(card_size.x * 0.075))
	if body_text.length() > 26:
		body_font_size = maxi(8, body_font_size - 1)
	body.add_theme_font_size_override("font_size", body_font_size)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(body)
	_place_control(body, 0.08, 0.61, 0.92, 0.79 if is_minion else 0.95)
	var cost_badge := _make_stat_badge(str(card.cost), Color("#173f78"), Color("#b5d7ff"), maxi(12, int(card_size.x * 0.12)))
	button.add_child(cost_badge)
	_place_control(cost_badge, 0.0, 0.0, 0.27, 0.20)
	if not is_minion:
		var crystal_badge := _make_stat_badge(str(card.crystal_cost), Color("#54357b"), Color("#e3c8ff"), maxi(12, int(card_size.x * 0.12)))
		button.add_child(crystal_badge)
		_place_control(crystal_badge, 0.73, 0.0, 1.0, 0.20)
	else:
		var stat_font_size := maxi(11, int(card_size.x * 0.12))
		var attack_badge := _make_stat_badge(str(card.attack), Color("#5c4816"), Color("#ffe79a"), stat_font_size)
		button.add_child(attack_badge)
		_place_control(attack_badge, 0.02, 0.80, 0.26, 0.97)
		var health_badge := _make_stat_badge(str(card.health), Color("#742929"), Color("#ffd0ca"), stat_font_size)
		button.add_child(health_badge)
		_place_control(health_badge, 0.74, 0.80, 0.98, 0.97)

func _add_unavailable_badge(button: Button, reason: String) -> void:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 8
	badge.add_theme_stylebox_override("panel", _panel_style(Color("#321719ee"), Color("#e17a75"), 2, 6))
	var label := Label.new()
	label.text = reason
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", Color("#ffe2dd"))
	badge.add_child(label)
	button.add_child(badge)
	_place_control(badge, 0.05, 0.30, 0.95, 0.48)

func _configure_board_minion(button: Button, unit: Dictionary, hero_id: String, minion_width: float = BOARD_MINION_WIDTH) -> void:
	button.text = ""
	button.accessibility_name = String(unit.name)
	button.accessibility_description = "%d攻击，%d生命。%s" % [unit.attack, unit.health, "可以攻击" if bool(unit.can_attack) else "本回合不能攻击"]
	button.custom_minimum_size = Vector2(minion_width, BOARD_MINION_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.clip_contents = true
	var accent := _hero_accent(hero_id)
	var minion_style := _panel_style(Color("#18191d"), accent, 3, 18)
	minion_style.corner_radius_top_left = 52
	minion_style.corner_radius_top_right = 52
	var minion_hover := minion_style.duplicate()
	minion_hover.bg_color = Color("#252832")
	minion_hover.border_color = accent.lightened(0.25)
	minion_hover.set_border_width_all(5)
	var minion_pressed := minion_style.duplicate()
	minion_pressed.bg_color = Color("#332b18")
	minion_pressed.border_color = Color("#ffe08a")
	minion_pressed.set_border_width_all(6)
	button.add_theme_stylebox_override("normal", minion_style)
	button.add_theme_stylebox_override("hover", minion_hover)
	button.add_theme_stylebox_override("pressed", minion_pressed)
	button.add_theme_stylebox_override("hover_pressed", minion_pressed.duplicate())
	var minion_focus := minion_hover.duplicate()
	minion_focus.border_color = Color("#fff2a8")
	minion_focus.set_border_width_all(6)
	button.add_theme_stylebox_override("focus", minion_focus)
	var art_panel := PanelContainer.new()
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_theme_stylebox_override("panel", _panel_style(Color.BLACK, Color("#55515a"), 1, 8))
	button.add_child(art_panel)
	_place_control(art_panel, 0.08, 0.06, 0.92, 0.86)
	var art_placeholder := Label.new()
	art_placeholder.text = "图片待制作"
	art_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_placeholder.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	art_placeholder.add_theme_color_override("font_color", Color.WHITE)
	art_placeholder.add_theme_font_size_override("font_size", 13)
	art_panel.add_child(art_placeholder)
	var name_label := Label.new()
	name_label.text = String(unit.name)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 12)
	name_label.add_theme_color_override("font_color", Color.WHITE)
	name_label.add_theme_color_override("font_shadow_color", Color.BLACK)
	name_label.add_theme_constant_override("shadow_offset_x", 1)
	name_label.add_theme_constant_override("shadow_offset_y", 1)
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(name_label)
	_place_control(name_label, 0.08, 0.60, 0.92, 0.74)
	var cost_badge := _make_stat_badge(str(unit.cost), Color("#173f78"), Color("#b5d7ff"), 18)
	button.add_child(cost_badge)
	_place_control(cost_badge, 0.0, 0.0, 0.30, 0.22)
	var attack_badge := _make_stat_badge(str(unit.attack), Color("#5c4816"), Color("#ffe79a"), 20)
	button.add_child(attack_badge)
	_place_control(attack_badge, 0.02, 0.75, 0.32, 0.98)
	var health_badge := _make_stat_badge(str(unit.health), Color("#742929"), Color("#ffd0ca"), 20)
	button.add_child(health_badge)
	_place_control(health_badge, 0.68, 0.75, 0.98, 0.98)
	button.tooltip_text = "%s\n%d攻击 / %d生命\n%s" % [unit.name, unit.attack, unit.health, "可攻击" if bool(unit.can_attack) else "等待"]

func _make_stat_badge(value: String, background: Color, border: Color, font_size: int) -> Label:
	var badge := Label.new()
	badge.text = value
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", font_size)
	badge.add_theme_color_override("font_color", Color.WHITE)
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = background
	badge_style.border_color = border
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(999)
	badge_style.content_margin_left = 2
	badge_style.content_margin_right = 2
	badge_style.content_margin_top = 1
	badge_style.content_margin_bottom = 1
	badge.add_theme_stylebox_override("normal", badge_style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.z_index = 5
	return badge

func _hero_accent(hero_id: String) -> Color:
	match hero_id:
		"eli":
			return Color("#7fc8ee")
		"yoshiko":
			return Color("#77737f")
		_:
			return Color("#c8c3bd")

func _card_body_text(card: Dictionary) -> String:
	return String(card.get("text", ""))

func _place_control(control: Control, left: float, top: float, right: float, bottom: float) -> void:
	control.set_anchor(SIDE_LEFT, left)
	control.set_anchor(SIDE_TOP, top)
	control.set_anchor(SIDE_RIGHT, right)
	control.set_anchor(SIDE_BOTTOM, bottom)
	control.offset_left = 0
	control.offset_top = 0
	control.offset_right = 0
	control.offset_bottom = 0

func _register_battle_focus(control: Control, key: String) -> void:
	control.set_meta("battle_focus_key", key)
	battle_focus_controls[key] = control

func _remember_battle_focus() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and focus_owner.has_meta("battle_focus_key"):
		battle_focus_key = String(focus_owner.get_meta("battle_focus_key"))

func _restore_battle_focus() -> void:
	var target: Control = battle_focus_controls.get(battle_focus_key)
	if target == null or not is_instance_valid(target) or not target.is_visible_in_tree() or target.focus_mode == Control.FOCUS_NONE or (target is BaseButton and (target as BaseButton).disabled):
		target = battle_focus_controls.get("end_turn")
	if target != null and is_instance_valid(target) and target.is_visible_in_tree() and target.focus_mode != Control.FOCUS_NONE:
		target.grab_focus()

func _panel_style(background: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style

func _make_hero_panel(side_index: int) -> PanelContainer:
	var side: Dictionary = session.sides[side_index]
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#10131acc"), Color("#9d8158"), 3, 12))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var portrait := Button.new()
	portrait.accessibility_name = "%s英雄" % side.hero.name
	portrait.accessibility_description = "%d生命。选择该英雄为目标。" % side.health
	portrait.icon = load(String(side.hero.portrait))
	portrait.expand_icon = true
	portrait.custom_minimum_size = Vector2(88, 100)
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	portrait.tooltip_text = "选择%s为目标" % side.hero.name
	portrait.disabled = _player_input_locked() or not _is_hero_target_valid(side_index)
	if side_index == GameSession.PLAYER:
		portrait.pressed.connect(_target_player_hero)
	else:
		portrait.pressed.connect(_target_enemy_hero)
	hero_anchors[side_index] = portrait
	_register_battle_focus(portrait, "hero:%d" % side_index)
	if _is_hero_target_valid(side_index):
		var hero_target_style := _panel_style(Color("#16302288"), Color("#8dffad"), 5, 10)
		portrait.add_theme_stylebox_override("normal", hero_target_style)
		portrait.add_theme_stylebox_override("hover", hero_target_style.duplicate())
	elif _is_targeting():
		portrait.modulate = Color(0.58, 0.58, 0.60, 0.78)
	row.add_child(portrait)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var name_label := Label.new()
	name_label.text = String(side.hero.name)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override("font_size", 20)
	info.add_child(name_label)
	var health_label := Label.new()
	health_label.text = "%d 生命" % side.health
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.add_theme_color_override("font_color", Color("#fff0df"))
	health_label.add_theme_font_size_override("font_size", 22)
	info.add_child(health_label)
	var power := Button.new()
	power.text = "英雄技能（1费）\n%s\n%s" % [side.hero.power_name, side.hero.power_text]
	power.accessibility_name = "%s英雄技能：%s" % [side.hero.name, side.hero.power_name]
	power.accessibility_description = "消耗1费用。%s" % side.hero.power_text
	power.custom_minimum_size = Vector2(0, 60)
	power.add_theme_font_size_override("font_size", 12)
	power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	power.tooltip_text = "%s：%s" % [side.hero.power_name, side.hero.power_text]
	power.add_theme_color_override("font_disabled_color", Color("#ddd6ca"))
	if side_index == GameSession.PLAYER:
		var power_playability := session.hero_power_playability(GameSession.PLAYER)
		power.disabled = not bool(power_playability.playable)
		if power.disabled:
			power.tooltip_text += "\n不可使用：%s" % String(power_playability.reason)
		power.toggle_mode = true
		power.button_pressed = power_targeting
		power.pressed.connect(_begin_power_targeting)
		_register_battle_focus(power, "hero_power")
	else:
		power.disabled = true
	info.add_child(power)
	return panel

func _make_card_back(hero_id: String, minimum_size: Vector2) -> TextureRect:
	var back := TextureRect.new()
	back.texture = load(String(CARD_BACK_PATHS.get(hero_id, CARD_BACK_PATHS["eli"])))
	back.custom_minimum_size = minimum_size
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return back

func _make_deck_pile(hero_id: String, card_count: int, side_index: int) -> VBoxContainer:
	var pile := VBoxContainer.new()
	pile.alignment = BoxContainer.ALIGNMENT_CENTER
	var back := _make_card_back(hero_id, Vector2(50, 75))
	pile.add_child(back)
	deck_anchors[side_index] = back
	var count_label := Label.new()
	count_label.text = "牌库 %d" % card_count
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pile.add_child(count_label)
	return pile

func _make_hidden_hand(card_count: int, hero_id: String, side_index: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", -24)
	row.custom_minimum_size.y = 96
	hand_anchors[side_index] = row
	for index in mini(card_count, GameSession.MAX_HAND):
		var back := _make_card_back(hero_id, Vector2(66, 96))
		row.add_child(back)
		back.rotation_degrees = float(index) * 2.0 - float(mini(card_count, GameSession.MAX_HAND) - 1)
	return row

func _animate_pending_draws() -> void:
	if session == null:
		return
	var animation_index := 0
	while draw_event_cursor < session.draw_events.size():
		var event: Dictionary = session.draw_events[draw_event_cursor]
		draw_event_cursor += 1
		var side_index := int(event.side)
		if not deck_anchors.has(side_index) or not hand_anchors.has(side_index):
			continue
		_animate_draw_card(side_index, String(event.hero_id), animation_index)
		animation_index += 1

func _animate_draw_card(side_index: int, hero_id: String, animation_index: int) -> void:
	var source: Control = deck_anchors[side_index]
	var destination: Control = hand_anchors[side_index]
	if not is_instance_valid(source) or not is_instance_valid(destination):
		return
	var flying_card := _make_card_back(hero_id, Vector2(62, 92))
	flying_card.size = Vector2(62, 92)
	flying_card.position = source.get_global_rect().get_center() - flying_card.size * 0.5
	flying_card.z_index = 100
	add_child(flying_card)
	var target_position := destination.get_global_rect().get_center() - flying_card.size * 0.5
	var tween := create_tween()
	if animation_index > 0:
		tween.tween_interval(float(animation_index) * 0.08)
	tween.tween_property(flying_card, "position", target_position, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(flying_card, "modulate:a", 0.0, 0.10)
	tween.tween_callback(flying_card.queue_free)

func _animate_attack_action(action: Dictionary) -> void:
	await _animate_attack_between(
		int(action.get("attacker_side", -1)),
		int(action.get("attacker_index", -1)),
		int(action.get("target_side", -1)),
		int(action.get("target_index", -1))
	)

func _animate_attack_between(attacker_side: int, attacker_index: int, target_side: int, target_index: int) -> void:
	if battle_root == null or not is_instance_valid(battle_root):
		return
	var source_key := "%d:%d" % [attacker_side, attacker_index]
	var source: Control = board_anchors.get(source_key)
	var target: Control
	if target_index == -1:
		target = hero_anchors.get(target_side)
	else:
		target = board_anchors.get("%d:%d" % [target_side, target_index])
	if source == null or target == null or not is_instance_valid(source) or not is_instance_valid(target):
		return
	action_animation_running = true
	var ghost := source.duplicate() as Control
	battle_root.add_child(ghost)
	ghost.global_position = source.global_position
	ghost.size = source.size
	ghost.pivot_offset = ghost.size * 0.5
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ghost.z_index = 100
	source.modulate = Color(1.0, 1.0, 1.0, 0.28)
	var start_position := ghost.global_position
	var target_position := target.global_position + (target.size - ghost.size) * 0.5
	var direction := target_position - start_position
	var windup_position := start_position
	if direction.length() > 0.01:
		windup_position -= direction.normalized() * 22.0
	var tween := create_tween()
	tween.tween_property(ghost, "global_position", windup_position, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "global_position", target_position, 0.20).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if is_instance_valid(target):
			target.modulate = Color("#ff7777")
	)
	tween.tween_property(ghost, "scale", Vector2(1.08, 1.08), 0.06)
	tween.tween_callback(func() -> void:
		if is_instance_valid(target):
			target.modulate = Color.WHITE
	)
	tween.tween_property(ghost, "scale", Vector2.ONE, 0.05)
	tween.tween_property(ghost, "global_position", start_position, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	if is_instance_valid(source):
		source.modulate = Color.WHITE
	ghost.queue_free()
	action_animation_running = false

func _make_board(side_index: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8 if selected_minion_hand_index >= 0 and side_index == GameSession.PLAYER else 12)
	var board: Array = session.sides[side_index].board
	if selected_minion_hand_index >= 0 and side_index == GameSession.PLAYER:
		var item_count := board.size() * 2 + 1
		var placement_width: float = floor((BOARD_ROW_WIDTH - 8.0 * float(item_count - 1)) / float(item_count))
		placement_width = clampf(placement_width, 72.0, BOARD_MINION_WIDTH)
		for placement_index in board.size() + 1:
			row.add_child(_make_placement_slot(placement_index, board.is_empty(), placement_width))
			if placement_index < board.size():
				row.add_child(_make_board_minion_button(side_index, placement_index, placement_width))
		return row
	if board.is_empty():
		var empty := Label.new()
		empty.text = "— 空场 —"
		row.add_child(empty)
		return row
	for index in board.size():
		row.add_child(_make_board_minion_button(side_index, index))
	return row

func _make_board_minion_button(side_index: int, index: int, minion_width: float = BOARD_MINION_WIDTH) -> Button:
	var unit: Dictionary = session.sides[side_index].board[index]
	var button := Button.new()
	_configure_board_minion(button, unit, String(session.sides[side_index].hero.id), minion_width)
	if not String(unit.get("text", "")).is_empty():
		button.tooltip_text = unit.text
	_apply_board_button_state(button, side_index, index)
	button.disabled = _player_input_locked() or not _board_button_interactable(side_index, index)
	if side_index == GameSession.PLAYER:
		button.pressed.connect(_click_player_unit.bind(index))
	else:
		button.pressed.connect(_click_enemy_unit.bind(index))
	board_anchors["%d:%d" % [side_index, index]] = button
	_register_battle_focus(button, "board:%d:%d" % [side_index, index])
	return button

func _make_placement_slot(board_index: int, expanded: bool, slot_width: float) -> Button:
	var slot := Button.new()
	slot.text = "＋ 放置于此" if expanded or slot_width >= 100.0 else "＋"
	slot.accessibility_name = "将随从放在第%d个位置" % (board_index + 1)
	slot.tooltip_text = "将选中的随从放在第%d个位置" % (board_index + 1)
	slot.custom_minimum_size = Vector2(slot_width, BOARD_MINION_HEIGHT)
	slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slot.add_theme_font_size_override("font_size", 18 if expanded else 24)
	var normal_style := _panel_style(Color("#173222bb"), Color("#79e99d"), 3, 12)
	var hover_style := _panel_style(Color("#24583aee"), Color("#b7ffca"), 5, 12)
	slot.add_theme_stylebox_override("normal", normal_style)
	slot.add_theme_stylebox_override("hover", hover_style)
	slot.add_theme_stylebox_override("pressed", hover_style.duplicate())
	slot.pressed.connect(_place_selected_minion.bind(board_index))
	_register_battle_focus(slot, "placement:%d" % board_index)
	return slot

func _place_selected_minion(board_index: int) -> void:
	if _player_input_locked() or selected_minion_hand_index < 0:
		return
	end_turn_armed = false
	var hand_index := selected_minion_hand_index
	var log_before := session.log.size()
	if session.play_minion(GameSession.PLAYER, hand_index, board_index):
		selected_minion_hand_index = -1
		_set_action_message_since(log_before)
	else:
		_set_error_message("无法把随从放在这个位置")
	_render_battle()

func _apply_board_button_state(button: Button, side_index: int, unit_index: int) -> void:
	var selected := side_index == GameSession.PLAYER and unit_index == selected_attacker
	button.toggle_mode = true
	button.button_pressed = selected
	if selected:
		button.tooltip_text = "已选择攻击者；请选择敌方随从或英雄"
		return
	if _is_board_target_valid(side_index, unit_index):
		var target_style := _panel_style(Color("#153021"), Color("#8dffad"), 6, 18)
		target_style.corner_radius_top_left = 52
		target_style.corner_radius_top_right = 52
		button.add_theme_stylebox_override("normal", target_style)
		button.add_theme_stylebox_override("hover", target_style.duplicate())
		button.tooltip_text = "合法目标"
	elif _is_targeting():
		button.modulate = Color(0.52, 0.52, 0.55, 0.72)
	elif side_index == GameSession.PLAYER and session.current_side == GameSession.PLAYER and bool(session.sides[side_index].board[unit_index].can_attack):
		var ready_style := _panel_style(Color("#172538"), Color("#78c9ff"), 5, 18)
		ready_style.corner_radius_top_left = 52
		ready_style.corner_radius_top_right = 52
		button.add_theme_stylebox_override("normal", ready_style)

func _is_board_target_valid(side_index: int, unit_index: int) -> bool:
	if selected_spell_hand_index >= 0 and selected_spell_hand_index < session.sides[GameSession.PLAYER].hand.size():
		var card: Dictionary = session.sides[GameSession.PLAYER].hand[selected_spell_hand_index]
		return session._valid_spell_target(card, GameSession.PLAYER, side_index, unit_index)
	if power_targeting:
		var hero_id: String = session.sides[GameSession.PLAYER].hero.id
		if hero_id == "eli":
			return side_index == GameSession.PLAYER
		if hero_id == "yoshiko":
			return true
		if hero_id == "kotori" and side_index == GameSession.PLAYER:
			var unit: Dictionary = session.sides[side_index].board[unit_index]
			return int(unit.health) < int(unit.max_health)
	if selected_attacker >= 0:
		return side_index == GameSession.AI
	return false

func _board_button_interactable(side_index: int, unit_index: int) -> bool:
	if _player_input_locked():
		return false
	if side_index == GameSession.PLAYER and selected_attacker == unit_index:
		return true
	if _is_targeting():
		return _is_board_target_valid(side_index, unit_index)
	if selected_instant_spell_hand_index >= 0 or end_turn_armed:
		return false
	return side_index == GameSession.PLAYER and bool(session.sides[side_index].board[unit_index].can_attack)

func _is_hero_target_valid(side_index: int) -> bool:
	if session == null or not _is_targeting():
		return false
	if selected_spell_hand_index >= 0 and selected_spell_hand_index < session.sides[GameSession.PLAYER].hand.size():
		var card: Dictionary = session.sides[GameSession.PLAYER].hand[selected_spell_hand_index]
		return session._valid_spell_target(card, GameSession.PLAYER, side_index, -1)
	if power_targeting:
		return side_index == GameSession.PLAYER and session.sides[GameSession.PLAYER].hero.id == "kotori" and int(session.sides[GameSession.PLAYER].health) < GameSession.MAX_HEALTH
	if selected_attacker >= 0:
		return side_index == GameSession.AI
	return false

func _is_targeting() -> bool:
	return selected_spell_hand_index >= 0 or selected_minion_hand_index >= 0 or selected_attacker >= 0 or power_targeting

func _has_active_selection() -> bool:
	return _is_targeting() or selected_instant_spell_hand_index >= 0 or end_turn_armed

func _clear_targeting_state() -> void:
	selected_attacker = -1
	selected_spell_hand_index = -1
	selected_minion_hand_index = -1
	selected_instant_spell_hand_index = -1
	power_targeting = false

func _cancel_selection() -> void:
	if ai_turn_running:
		return
	_clear_targeting_state()
	end_turn_armed = false
	battle_message = "已取消选择"
	battle_message_is_error = false
	if session != null and session.phase == "battle":
		_render_battle()

func _set_error_message(message: String) -> void:
	battle_message = message
	battle_message_is_error = true

func _set_action_message_since(log_before: int) -> void:
	var entries: Array[String] = []
	for index in range(log_before, session.log.size()):
		entries.append(session.log[index])
	battle_message = "；".join(entries) if not entries.is_empty() else "操作完成"
	battle_message_is_error = false

func _battle_prompt() -> String:
	if not battle_message.is_empty():
		var instruction := _selection_instruction()
		return "%s\n%s" % [battle_message, instruction] if battle_message_is_error and not instruction.is_empty() else battle_message
	var instruction := _selection_instruction()
	if not instruction.is_empty():
		return instruction
	return "你的回合" if session.current_side == GameSession.PLAYER else "对手回合"

func _selection_instruction() -> String:
	if end_turn_armed:
		return "再次点击结束回合进行确认，或取消返回操作"
	if selected_instant_spell_hand_index >= 0:
		return "已选择无目标法术：再次点击该牌或点击右侧按钮确认施放"
	if selected_minion_hand_index >= 0:
		return "已选择随从，请点击战场上的放置位置"
	if selected_spell_hand_index >= 0:
		if selected_spell_hand_index < session.sides[GameSession.PLAYER].hand.size():
			var card: Dictionary = session.sides[GameSession.PLAYER].hand[selected_spell_hand_index]
			match String(card.target):
				"friendly_character":
					return "已选择法术，请选择友方英雄或随从"
				"friendly_minion":
					return "已选择法术，请选择一个友方随从"
				"any_minion":
					return "已选择法术，请选择任意一方随从"
		return "已选择法术，请选择合法目标"
	if power_targeting:
		return "请选择英雄技能目标"
	if selected_attacker >= 0:
		return "已选择攻击者，请选择敌方随从或英雄"
	return ""

func _battle_background_input(event: InputEvent) -> void:
	if _player_input_locked() or not _has_active_selection():
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		_cancel_selection()

func _play_card(hand_index: int) -> void:
	if _player_input_locked():
		return
	end_turn_armed = false
	if selected_instant_spell_hand_index == hand_index:
		_confirm_instant_spell()
		return
	if selected_spell_hand_index == hand_index or selected_minion_hand_index == hand_index:
		_cancel_selection()
		return
	_clear_targeting_state()
	battle_message = ""
	battle_message_is_error = false
	var card: Dictionary = session.sides[GameSession.PLAYER].hand[hand_index]
	if card.type == "minion":
		selected_minion_hand_index = hand_index
	elif card.target == "none":
		selected_instant_spell_hand_index = hand_index
	else:
		selected_spell_hand_index = hand_index
	_render_battle()

func _begin_power_targeting() -> void:
	if _player_input_locked():
		return
	if power_targeting:
		_cancel_selection()
		return
	end_turn_armed = false
	_clear_targeting_state()
	power_targeting = true
	battle_message = ""
	battle_message_is_error = false
	_render_battle()

func _click_player_unit(index: int) -> void:
	if _player_input_locked():
		return
	if selected_attacker == index:
		_cancel_selection()
		return
	end_turn_armed = false
	if selected_minion_hand_index >= 0:
		_set_error_message("请点击随从之间的绿色放置位置")
	elif selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.PLAYER, index)
	elif power_targeting:
		var log_before := session.log.size()
		if session.use_hero_power(GameSession.PLAYER, GameSession.PLAYER, index):
			power_targeting = false
			_set_action_message_since(log_before)
		else:
			_set_error_message("该随从不是英雄技能的合法目标")
	else:
		if bool(session.sides[GameSession.PLAYER].board[index].can_attack):
			selected_attacker = index
			battle_message = ""
			battle_message_is_error = false
		else:
			_set_error_message("这个随从本回合不能攻击")
	_render_battle()

func _click_enemy_unit(index: int) -> void:
	if _player_input_locked():
		return
	end_turn_armed = false
	if selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.AI, index)
	elif power_targeting and session.sides[GameSession.PLAYER].hero.id == "yoshiko":
		var log_before := session.log.size()
		if session.use_hero_power(GameSession.PLAYER, GameSession.AI, index):
			power_targeting = false
			_set_action_message_since(log_before)
		else:
			_set_error_message("该随从不是英雄技能的合法目标")
	elif selected_attacker >= 0:
		var attacker_index := selected_attacker
		var log_before := session.log.size()
		if session.attack(GameSession.PLAYER, attacker_index, GameSession.AI, index):
			selected_attacker = -1
			await _animate_attack_between(GameSession.PLAYER, attacker_index, GameSession.AI, index)
			_set_action_message_since(log_before)
		else:
			_set_error_message("无法攻击这个目标")
			selected_attacker = -1
	elif _is_targeting():
		_set_error_message("该随从不是当前操作的合法目标")
	_render_battle()

func _target_enemy_hero() -> void:
	if _player_input_locked():
		return
	end_turn_armed = false
	if selected_attacker >= 0:
		var attacker_index := selected_attacker
		var log_before := session.log.size()
		if session.attack(GameSession.PLAYER, attacker_index, GameSession.AI, -1):
			selected_attacker = -1
			await _animate_attack_between(GameSession.PLAYER, attacker_index, GameSession.AI, -1)
			_set_action_message_since(log_before)
		else:
			_set_error_message("当前无法攻击敌方英雄")
			selected_attacker = -1
	elif _is_targeting():
		_set_error_message("敌方英雄不是当前操作的合法目标")
	_render_battle()

func _target_player_hero() -> void:
	if _player_input_locked():
		return
	end_turn_armed = false
	if selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.PLAYER, -1)
	elif power_targeting and session.sides[GameSession.PLAYER].hero.id == "kotori":
		var log_before := session.log.size()
		if session.use_hero_power(GameSession.PLAYER, GameSession.PLAYER, -1):
			power_targeting = false
			_set_action_message_since(log_before)
		else:
			_set_error_message("己方英雄当前不能成为技能目标")
	elif _is_targeting():
		_set_error_message("己方英雄不是当前操作的合法目标")
	_render_battle()

func _end_player_turn() -> void:
	if _player_input_locked():
		return
	if not end_turn_armed and _has_remaining_player_action():
		_clear_targeting_state()
		end_turn_armed = true
		battle_message = "仍有可执行操作；再次点击以确认结束回合"
		battle_message_is_error = true
		_render_battle()
		return
	end_turn_armed = false
	_clear_targeting_state()
	battle_message = ""
	battle_message_is_error = false
	session.end_turn(GameSession.PLAYER)
	_render_battle()
	await _run_ai_if_needed()

func _cast_selected_spell(target_side: int, target_index: int) -> void:
	if _player_input_locked() or selected_spell_hand_index < 0:
		return
	var log_before := session.log.size()
	if session.play_spell(GameSession.PLAYER, selected_spell_hand_index, target_side, target_index):
		selected_spell_hand_index = -1
		_set_action_message_since(log_before)
	else:
		_set_error_message("该目标不符合这张法术的要求")

func _confirm_instant_spell() -> void:
	if _player_input_locked() or selected_instant_spell_hand_index < 0:
		return
	var hand_index := selected_instant_spell_hand_index
	selected_instant_spell_hand_index = -1
	end_turn_armed = false
	var log_before := session.log.size()
	if session.play_spell(GameSession.PLAYER, hand_index):
		_set_action_message_since(log_before)
	else:
		_set_error_message("当前无法施放这张法术牌")
	_render_battle()

func _player_input_locked() -> bool:
	return session == null or ai_turn_running or action_animation_running or session.phase != "battle" or session.current_side != GameSession.PLAYER

func _has_remaining_player_action() -> bool:
	var side: Dictionary = session.sides[GameSession.PLAYER]
	for unit: Dictionary in side.board:
		if bool(unit.can_attack):
			return true
	if bool(session.hero_power_playability(GameSession.PLAYER).playable):
		return true
	for hand_index in side.hand.size():
		if bool(session.card_playability(GameSession.PLAYER, hand_index).playable):
			return true
	return false

func _card_text(card: Dictionary, compact: bool = false) -> String:
	if card.type == "spell":
		var header := "%d费用 + %d水晶 · %s" % [card.cost, card.crystal_cost, card.name]
		return "%s\n%s" % [header, card.text]
	var header := "%d费用 · %s" % [card.cost, card.name]
	var body := "%s\n%d-%d" % [header, card.attack, card.health]
	if card.has("text"):
		body += "\n%s" % card.text
	return body

func _show_result_after_delay() -> void:
	await get_tree().create_timer(AI_ACTION_DELAY).timeout
	if session != null and session.is_game_over():
		_show_result()

func _show_result() -> void:
	result_transition_running = false
	var box := _screen_box()
	var result_text := "平局"
	if session.winner == GameSession.PLAYER:
		result_text = "胜利"
	elif session.winner == GameSession.AI:
		result_text = "失败"
	box.add_child(_title(result_text, 46))
	var summary_panel := PanelContainer.new()
	summary_panel.custom_minimum_size = Vector2(720, 220)
	summary_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	summary_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	summary_panel.clip_contents = true
	summary_panel.add_theme_stylebox_override("panel", _panel_style(Color("#121720e8"), Color("#8b7255"), 2, 10))
	var summary_scroll := ScrollContainer.new()
	summary_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	summary_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	summary_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var summary := Label.new()
	summary.text = "\n".join(session.log.slice(maxi(0, session.log.size() - 10)))
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	summary.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary.add_theme_constant_override("line_spacing", 4)
	summary_scroll.add_child(summary)
	summary_panel.add_child(summary_scroll)
	box.add_child(summary_panel)
	summary_scroll.set_deferred("scroll_vertical", 1000000)
	var retry := Button.new()
	retry.text = "返回测试配置" if test_mode_enabled else "重新选择20张牌"
	retry.custom_minimum_size.y = 48
	retry.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	retry.pressed.connect(_show_battle_test_setup if test_mode_enabled else _show_deck_builder)
	box.add_child(retry)
	var heroes := Button.new()
	heroes.text = "更换角色"
	heroes.custom_minimum_size.y = 48
	heroes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heroes.pressed.connect(_show_hero_selection)
	box.add_child(heroes)
