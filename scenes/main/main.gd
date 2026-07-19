extends Control

const CARD_BACK_PATHS := {
	"eli": "res://assets/cards/backs/eli.png",
	"yoshiko": "res://assets/cards/backs/yoshiko.png",
	"kotori": "res://assets/cards/backs/kotori.png",
}

var selected_hero_id := ""
var selected_card_ids: Array[String] = []
var card_buttons: Dictionary = {}
var selection_label: Label
var confirm_deck_button: Button
var session: GameSession
var mulligan_indices: Array[int] = []
var selected_attacker := -1
var selected_spell_hand_index := -1
var power_targeting := false
var draw_event_cursor := 0
var deck_anchors: Dictionary = {}
var hand_anchors: Dictionary = {}
var deck_scope_filter := "all"
var deck_type_filter := "all"
var deck_cost_filter := -1
var deck_preview_card_id := ""
var deck_detail_box: VBoxContainer
var selected_strip: HBoxContainer

func _ready() -> void:
	var app_theme := Theme.new()
	app_theme.default_font_size = 18
	theme = app_theme
	_show_hero_selection()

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
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		panel.add_child(portrait)
		var choose := Button.new()
		choose.text = "%s\n%s\n%s" % [hero.name, hero.role, hero.power_text]
		choose.custom_minimum_size = Vector2(250, 100)
		choose.pressed.connect(_choose_hero.bind(String(hero.id)))
		panel.add_child(choose)
		heroes_row.add_child(panel)
	var rules := Label.new()
	rules.text = "30生命 · 费用1至7 · 随从死亡获得6点待结算星尘 · 10星尘转化1颗水晶"
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(rules)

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
	var heading := _title("%s的测试牌组" % hero.name, 30)
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place_control(heading, 0.28, 0.015, 0.72, 0.075)
	root.add_child(heading)
	selection_label = _title("已选择 %d/10" % selected_card_ids.size(), 22)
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
			button.toggle_mode = true
			button.button_pressed = selected_card_ids.has(String(card.id))
			_configure_card_button(button, card, selected_hero_id, Vector2(132, 198))
			button.toggled.connect(_on_card_toggled.bind(String(card.id)))
			button.mouse_entered.connect(_show_deck_card_detail.bind(String(card.id)))
			card_buttons[card.id] = button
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
	var selected_title := Label.new()
	selected_title.text = "已选卡牌  %d/10" % selected_card_ids.size()
	selected_box.add_child(selected_title)
	selected_strip = HBoxContainer.new()
	selected_strip.add_theme_constant_override("separation", 5)
	selected_box.add_child(selected_strip)
	_refresh_selected_strip()
	confirm_deck_button = Button.new()
	confirm_deck_button.text = "确认并开始测试"
	confirm_deck_button.add_theme_font_size_override("font_size", 20)
	confirm_deck_button.disabled = selected_card_ids.size() != 10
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
	for child in selected_strip.get_children():
		selected_strip.remove_child(child)
		child.queue_free()
	for index in 10:
		var slot := PanelContainer.new()
		slot.custom_minimum_size = Vector2(48, 28)
		slot.add_theme_stylebox_override("panel", _panel_style(Color("#101319"), Color("#786746"), 1, 12))
		var slot_label := Label.new()
		slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if index < selected_card_ids.size():
			var card := CardCatalog.get_card(selected_card_ids[index])
			slot_label.text = str(card.cost)
			slot.tooltip_text = String(card.name)
		else:
			slot_label.text = str(index + 1)
			slot_label.add_theme_color_override("font_color", Color("#777777"))
		slot.add_child(slot_label)
		selected_strip.add_child(slot)

func _on_card_toggled(pressed: bool, card_id: String) -> void:
	deck_preview_card_id = card_id
	if pressed:
		if selected_card_ids.size() >= 10:
			card_buttons[card_id].set_pressed_no_signal(false)
			return
		selected_card_ids.append(card_id)
	else:
		selected_card_ids.erase(card_id)
	_refresh_card_selection_state()
	_refresh_deck_detail()

func _refresh_card_selection_state() -> void:
	if selection_label == null:
		return
	selection_label.text = "已选择 %d/10" % selected_card_ids.size()
	confirm_deck_button.disabled = selected_card_ids.size() != 10
	_refresh_selected_strip()
	for card_id: String in card_buttons:
		var button: Button = card_buttons[card_id]
		button.disabled = selected_card_ids.size() >= 10 and not button.button_pressed

func _start_match() -> void:
	if not CardCatalog.validate_selection(selected_card_ids, selected_hero_id).is_empty():
		return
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
	_run_ai_if_needed()
	_render_battle()

func _run_ai_if_needed() -> void:
	if session != null and session.phase == "battle" and session.current_side == GameSession.AI:
		session.auto_play_current_side()

func _render_battle() -> void:
	if session.is_game_over():
		_show_result()
		return
	_clear_screen()
	var battle := Control.new()
	battle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(battle)
	var background := TextureRect.new()
	background.texture = load("res://assets/ui/battle-board.png")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	battle.add_child(background)
	var ai_side: Dictionary = session.sides[GameSession.AI]
	var player_side: Dictionary = session.sides[GameSession.PLAYER]
	deck_anchors.clear()
	hand_anchors.clear()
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
	var player_hero_panel := _make_hero_panel(GameSession.PLAYER)
	_place_control(player_hero_panel, 0.025, 0.69, 0.235, 0.965)
	battle.add_child(player_hero_panel)
	var player_deck := _make_deck_pile(String(player_side.hero.id), player_side.deck.size(), GameSession.PLAYER)
	_place_control(player_deck, 0.79, 0.53, 0.85, 0.71)
	battle.add_child(player_deck)
	var hand_row := HBoxContainer.new()
	hand_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_row.add_theme_constant_override("separation", 6)
	hand_anchors[GameSession.PLAYER] = hand_row
	_place_control(hand_row, 0.18, 0.755, 0.785, 0.995)
	battle.add_child(hand_row)
	for index in player_side.hand.size():
		var card: Dictionary = player_side.hand[index]
		var card_button := Button.new()
		_configure_card_button(card_button, card, String(player_side.hero.id), Vector2(92, 138))
		card_button.disabled = not session.can_play_card(GameSession.PLAYER, index)
		card_button.pressed.connect(_play_card.bind(index))
		hand_row.add_child(card_button)
		card_button.rotation_degrees = float(index) * 1.4 - float(player_side.hand.size() - 1) * 0.7
	var left_log := PanelContainer.new()
	left_log.add_theme_stylebox_override("panel", _panel_style(Color("#17171dcc"), Color("#8b7255"), 2, 8))
	var log_label := Label.new()
	log_label.text = "\n".join(session.log.slice(maxi(0, session.log.size() - 5)))
	log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	log_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	log_label.add_theme_font_size_override("font_size", 14)
	left_log.add_child(log_label)
	_place_control(left_log, 0.04, 0.37, 0.225, 0.665)
	battle.add_child(left_log)
	var right_bar := VBoxContainer.new()
	right_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	right_bar.add_theme_constant_override("separation", 10)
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
	var turn_status := Label.new()
	turn_status.text = "你的回合" if session.current_side == GameSession.PLAYER else "敌方回合"
	turn_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	turn_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	turn_status.custom_minimum_size.y = 92
	turn_status.add_theme_font_size_override("font_size", 22)
	turn_status.add_theme_stylebox_override("normal", _panel_style(Color("#10263bdd"), Color("#b79a67"), 3, 46))
	right_bar.add_child(turn_status)
	var end_turn := Button.new()
	end_turn.text = "结束回合"
	end_turn.custom_minimum_size = Vector2(0, 60)
	end_turn.add_theme_font_size_override("font_size", 22)
	end_turn.disabled = session.current_side != GameSession.PLAYER
	end_turn.pressed.connect(_end_player_turn)
	right_bar.add_child(end_turn)
	var resource_panel := PanelContainer.new()
	resource_panel.add_theme_stylebox_override("panel", _panel_style(Color("#16131dcc"), Color("#745a82"), 2, 10))
	var resource_label := Label.new()
	resource_label.text = "%s\n费用  %d/%d\n水晶  %d/3\n星尘  %d\n待结算  +%d" % [_battle_prompt(), player_side.mana, player_side.mana_max, player_side.crystals, player_side.stardust, player_side.pending_stardust]
	resource_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	resource_label.add_theme_font_size_override("font_size", 16)
	resource_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resource_panel.add_child(resource_label)
	right_bar.add_child(resource_panel)
	call_deferred("_animate_pending_draws")

func _configure_card_button(button: Button, card: Dictionary, hero_id: String, card_size: Vector2) -> void:
	button.text = ""
	button.custom_minimum_size = card_size
	button.clip_contents = true
	button.tooltip_text = _card_text(card)
	var accent := _hero_accent(hero_id)
	var card_style := _panel_style(Color("#17171b"), accent, 2, maxi(5, int(card_size.x * 0.05)))
	button.add_theme_stylebox_override("normal", card_style)
	button.add_theme_stylebox_override("hover", card_style.duplicate())
	button.add_theme_stylebox_override("pressed", card_style.duplicate())
	button.add_theme_stylebox_override("disabled", card_style.duplicate())
	var art_panel := PanelContainer.new()
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_theme_stylebox_override("panel", _panel_style(Color.BLACK, Color("#55515a"), 1, 2))
	button.add_child(art_panel)
	_place_control(art_panel, 0.035, 0.025, 0.965, 0.59)
	var art_placeholder := Label.new()
	art_placeholder.text = "图片待制作"
	art_placeholder.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	art_placeholder.add_theme_color_override("font_color", Color.WHITE)
	art_placeholder.add_theme_font_size_override("font_size", maxi(10, int(card_size.x * 0.085)))
	art_panel.add_child(art_placeholder)
	var text_panel := PanelContainer.new()
	text_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_panel.add_theme_stylebox_override("panel", _panel_style(Color("#ded5c7"), Color("#675d52"), 1, 3))
	button.add_child(text_panel)
	_place_control(text_panel, 0.035, 0.56, 0.965, 0.975)
	var title := Label.new()
	title.text = String(card.name)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", Color("#231f1b"))
	title.add_theme_font_size_override("font_size", maxi(10, int(card_size.x * 0.09)))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(title)
	_place_control(title, 0.10, 0.575, 0.90, 0.69)
	var body := Label.new()
	body.text = _card_body_text(card)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_color_override("font_color", Color("#342e28"))
	body.add_theme_font_size_override("font_size", maxi(8, int(card_size.x * 0.065)))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(body)
	_place_control(body, 0.09, 0.69, 0.91, 0.955)
	var cost_badge := _make_stat_badge(str(card.cost), Color("#173f78"), Color("#b5d7ff"), maxi(12, int(card_size.x * 0.12)))
	button.add_child(cost_badge)
	_place_control(cost_badge, 0.0, 0.0, 0.27, 0.20)
	if String(card.type) == "spell":
		var crystal_badge := _make_stat_badge(str(card.crystal_cost), Color("#54357b"), Color("#e3c8ff"), maxi(12, int(card_size.x * 0.12)))
		button.add_child(crystal_badge)
		_place_control(crystal_badge, 0.73, 0.0, 1.0, 0.20)
	else:
		var stat_font_size := maxi(14, int(card_size.x * 0.14))
		var attack_badge := _make_stat_badge(str(card.attack), Color("#5c4816"), Color("#ffe79a"), stat_font_size)
		button.add_child(attack_badge)
		_place_control(attack_badge, 0.0, 0.80, 0.29, 1.0)
		var health_badge := _make_stat_badge(str(card.health), Color("#742929"), Color("#ffd0ca"), stat_font_size)
		button.add_child(health_badge)
		_place_control(health_badge, 0.71, 0.80, 1.0, 1.0)

func _configure_board_minion(button: Button, unit: Dictionary, hero_id: String) -> void:
	button.text = ""
	button.custom_minimum_size = Vector2(112, 154)
	button.clip_contents = true
	var accent := _hero_accent(hero_id)
	var minion_style := _panel_style(Color("#18191d"), accent, 3, 18)
	minion_style.corner_radius_top_left = 52
	minion_style.corner_radius_top_right = 52
	button.add_theme_stylebox_override("normal", minion_style)
	button.add_theme_stylebox_override("hover", minion_style.duplicate())
	button.add_theme_stylebox_override("pressed", minion_style.duplicate())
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
	_place_control(name_label, 0.10, 0.70, 0.90, 0.84)
	var cost_badge := _make_stat_badge(str(unit.cost), Color("#173f78"), Color("#b5d7ff"), 18)
	button.add_child(cost_badge)
	_place_control(cost_badge, 0.0, 0.0, 0.30, 0.22)
	var attack_badge := _make_stat_badge(str(unit.attack), Color("#5c4816"), Color("#ffe79a"), 22)
	button.add_child(attack_badge)
	_place_control(attack_badge, 0.0, 0.76, 0.34, 1.0)
	var health_badge := _make_stat_badge(str(unit.health), Color("#742929"), Color("#ffd0ca"), 22)
	button.add_child(health_badge)
	_place_control(health_badge, 0.66, 0.76, 1.0, 1.0)
	button.tooltip_text = "%s\n%d攻击 / %d生命\n%s" % [unit.name, unit.attack, unit.health, "可攻击" if bool(unit.can_attack) else "等待"]

func _make_stat_badge(value: String, background: Color, border: Color, font_size: int) -> Label:
	var badge := Label.new()
	badge.text = value
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", font_size)
	badge.add_theme_color_override("font_color", Color.WHITE)
	badge.add_theme_stylebox_override("normal", _panel_style(background, border, 2, 14))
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
	portrait.icon = load(String(side.hero.portrait))
	portrait.expand_icon = true
	portrait.custom_minimum_size = Vector2(88, 100)
	portrait.tooltip_text = "选择%s为目标" % side.hero.name
	if side_index == GameSession.PLAYER:
		portrait.pressed.connect(_target_player_hero)
	else:
		portrait.pressed.connect(_target_enemy_hero)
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
	power.custom_minimum_size = Vector2(0, 52)
	power.add_theme_font_size_override("font_size", 11)
	power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	power.tooltip_text = "%s：%s" % [side.hero.power_name, side.hero.power_text]
	power.add_theme_color_override("font_disabled_color", Color("#ddd6ca"))
	if side_index == GameSession.PLAYER:
		power.disabled = session.current_side != GameSession.PLAYER or side.power_used or int(side.mana) < 1
		power.pressed.connect(_begin_power_targeting)
	else:
		power.disabled = true
	info.add_child(power)
	return panel

func _make_card_back(hero_id: String, minimum_size: Vector2) -> TextureRect:
	var back := TextureRect.new()
	back.texture = load(String(CARD_BACK_PATHS.get(hero_id, CARD_BACK_PATHS["eli"])))
	back.custom_minimum_size = minimum_size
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

func _make_board(side_index: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	var board: Array = session.sides[side_index].board
	if board.is_empty():
		var empty := Label.new()
		empty.text = "— 空场 —"
		row.add_child(empty)
		return row
	for index in board.size():
		var unit: Dictionary = board[index]
		var button := Button.new()
		_configure_board_minion(button, unit, String(session.sides[side_index].hero.id))
		if not String(unit.get("text", "")).is_empty():
			button.tooltip_text = unit.text
		if side_index == GameSession.PLAYER:
			button.pressed.connect(_click_player_unit.bind(index))
		else:
			button.pressed.connect(_click_enemy_unit.bind(index))
		row.add_child(button)
	return row

func _battle_prompt() -> String:
	if selected_spell_hand_index >= 0:
		return "已选择法术，请选择一个随从目标"
	if power_targeting:
		return "请选择英雄技能目标"
	if selected_attacker >= 0:
		return "已选择攻击者，请选择敌方随从或英雄"
	return "你的回合" if session.current_side == GameSession.PLAYER else "对手回合"

func _play_card(hand_index: int) -> void:
	power_targeting = false
	selected_attacker = -1
	selected_spell_hand_index = -1
	var card: Dictionary = session.sides[GameSession.PLAYER].hand[hand_index]
	if card.type == "minion":
		session.play_minion(GameSession.PLAYER, hand_index)
	elif card.target == "none":
		session.play_spell(GameSession.PLAYER, hand_index)
	else:
		selected_spell_hand_index = hand_index
	_render_battle()

func _begin_power_targeting() -> void:
	power_targeting = true
	selected_attacker = -1
	selected_spell_hand_index = -1
	_render_battle()

func _click_player_unit(index: int) -> void:
	if selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.PLAYER, index)
	elif power_targeting:
		if session.use_hero_power(GameSession.PLAYER, GameSession.PLAYER, index):
			power_targeting = false
	else:
		if bool(session.sides[GameSession.PLAYER].board[index].can_attack):
			selected_attacker = index
	_render_battle()

func _click_enemy_unit(index: int) -> void:
	if selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.AI, index)
	elif power_targeting and session.sides[GameSession.PLAYER].hero.id == "yoshiko":
		if session.use_hero_power(GameSession.PLAYER, GameSession.AI, index):
			power_targeting = false
	elif selected_attacker >= 0:
		session.attack(GameSession.PLAYER, selected_attacker, GameSession.AI, index)
		selected_attacker = -1
	_render_battle()

func _target_enemy_hero() -> void:
	if selected_attacker >= 0:
		session.attack(GameSession.PLAYER, selected_attacker, GameSession.AI, -1)
		selected_attacker = -1
	_render_battle()

func _target_player_hero() -> void:
	if selected_spell_hand_index >= 0:
		_cast_selected_spell(GameSession.PLAYER, -1)
	elif power_targeting and session.sides[GameSession.PLAYER].hero.id == "kotori":
		if session.use_hero_power(GameSession.PLAYER, GameSession.PLAYER, -1):
			power_targeting = false
	_render_battle()

func _end_player_turn() -> void:
	selected_attacker = -1
	selected_spell_hand_index = -1
	power_targeting = false
	session.end_turn(GameSession.PLAYER)
	_run_ai_if_needed()
	_render_battle()

func _cast_selected_spell(target_side: int, target_index: int) -> void:
	if selected_spell_hand_index < 0:
		return
	if session.play_spell(GameSession.PLAYER, selected_spell_hand_index, target_side, target_index):
		selected_spell_hand_index = -1

func _card_text(card: Dictionary, compact: bool = false) -> String:
	if card.type == "spell":
		var header := "%d费用 + %d水晶 · %s" % [card.cost, card.crystal_cost, card.name]
		return "%s\n%s" % [header, card.text]
	var header := "%d费用 · %s" % [card.cost, card.name]
	var body := "%s\n%d-%d" % [header, card.attack, card.health]
	if card.has("text"):
		body += "\n%s" % card.text
	return body

func _show_result() -> void:
	var box := _screen_box()
	var result_text := "平局"
	if session.winner == GameSession.PLAYER:
		result_text = "胜利"
	elif session.winner == GameSession.AI:
		result_text = "失败"
	box.add_child(_title(result_text, 46))
	var summary := Label.new()
	summary.text = "\n".join(session.log.slice(maxi(0, session.log.size() - 10)))
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(summary)
	var retry := Button.new()
	retry.text = "重新选择10张牌"
	retry.pressed.connect(_show_deck_builder)
	box.add_child(retry)
	var heroes := Button.new()
	heroes.text = "更换角色"
	heroes.pressed.connect(_show_hero_selection)
	box.add_child(heroes)
