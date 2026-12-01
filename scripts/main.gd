extends Control
## Cena principal: conecta UI, bolo, pedidos e avaliação, e controla o
## arraste das decorações por toque (InputEventScreenTouch / ScreenDrag).
## No desktop o mouse gera eventos de toque (emulate_touch_from_mouse no project.godot).

enum Tab { BASES, TOPPINGS, DECORATIONS }
enum DragSource { NONE, PALETTE, CAKE }

const DECORATION_SCENE: PackedScene = preload("res://scenes/DecorationItem.tscn")
## Movimento máximo (px) para considerar um toque como "tap" e não arraste.
const TAP_MAX_DISTANCE := 28.0
const DOUBLE_TAP_MS := 350

@onready var cake: CakeBuilder = %Cake
@onready var order_ui: OrderUI = %OrderUI
@onready var order_manager: OrderManager = %OrderManager
@onready var result_popup: ResultPopup = %ResultPopup
@onready var palette: HBoxContainer = %Palette
@onready var palette_hint: Label = %PaletteHint
@onready var tab_bases: Button = %BasesTab
@onready var tab_toppings: Button = %ToppingsTab
@onready var tab_decorations: Button = %DecorationsTab
@onready var undo_button: Button = %UndoButton
@onready var clear_button: Button = %ClearButton
@onready var deliver_button: Button = %DeliverButton
@onready var coins_label: Label = %CoinsLabel
@onready var reputation_label: Label = %ReputationLabel
@onready var served_label: Label = %ServedLabel
@onready var toast_label: Label = %Toast
@onready var drag_layer: CanvasLayer = %DragLayer

var _current_tab: Tab = Tab.BASES

# Estado do arraste (um dedo por vez: touch index 0)
var _drag_source: DragSource = DragSource.NONE
var _drag_item: DecorationItem
var _drag_data: IngredientData
var _drag_offset := Vector2.ZERO
var _drag_start := Vector2.ZERO
var _pointer := Vector2.ZERO
var _pointer_frame := -1
var _last_tap_item: DecorationItem
var _last_tap_ms := 0

var _pending_unlocks: Array[IngredientData] = []
var _toast_tween: Tween


func _ready() -> void:
	# Abas com ButtonGroup (só uma ativa)
	var group := ButtonGroup.new()
	for tab_button: Button in [tab_bases, tab_toppings, tab_decorations]:
		tab_button.toggle_mode = true
		tab_button.button_group = group
		tab_button.focus_mode = Control.FOCUS_NONE
	tab_bases.pressed.connect(_select_tab.bind(Tab.BASES))
	tab_toppings.pressed.connect(_select_tab.bind(Tab.TOPPINGS))
	tab_decorations.pressed.connect(_select_tab.bind(Tab.DECORATIONS))

	undo_button.pressed.connect(_on_undo_pressed)
	clear_button.pressed.connect(_on_clear_pressed)
	deliver_button.pressed.connect(_on_deliver_pressed)

	cake.cake_changed.connect(_on_cake_changed)
	cake.layer_selection_changed.connect(_on_layer_selection_changed)
	order_manager.order_generated.connect(_on_order_generated)
	result_popup.next_requested.connect(_next_customer)
	GameState.stats_changed.connect(_update_hud)

	toast_label.modulate.a = 0.0
	_update_hud()
	_select_tab(Tab.BASES)
	_next_customer()


# --- Fluxo do jogo ---------------------------------------------------------------

func _next_customer() -> void:
	cake.reset()
	order_manager.generate_order()
	_rebuild_palette()
	if not _pending_unlocks.is_empty():
		var names: PackedStringArray = []
		for data in _pending_unlocks:
			names.append(data.display_name)
		_toast("Desbloqueado: %s!" % ", ".join(names), 3.0)
		_pending_unlocks.clear()


func _on_order_generated(_order: OrderData) -> void:
	order_ui.show_order(order_manager.current_order)
	_refresh_progress()


func _on_deliver_pressed() -> void:
	if not cake.can_decorate():
		_toast("Monte pelo menos uma camada antes de entregar!")
		return
	_cancel_drag()
	var order := order_manager.current_order
	var result := EvaluationSystem.evaluate(order, cake)
	var old_rep := GameState.reputation
	GameState.register_delivery(result.coins, result.reputation_delta, result.stars)
	_pending_unlocks = GameData.get_unlocked_between(old_rep, GameState.reputation)
	result_popup.show_result(order, result)


func _on_undo_pressed() -> void:
	if _drag_source != DragSource.NONE:
		return
	if not cake.undo():
		_toast("Nada para desfazer")


func _on_clear_pressed() -> void:
	if _drag_source != DragSource.NONE:
		return
	cake.clear_cake()


func _on_cake_changed() -> void:
	_refresh_progress()
	_refresh_palette_highlight()
	undo_button.disabled = not cake.can_undo()
	deliver_button.disabled = not cake.can_decorate()


func _on_layer_selection_changed(index: int) -> void:
	if index >= 0 and _current_tab != Tab.BASES:
		tab_bases.button_pressed = true
		_select_tab(Tab.BASES)


func _refresh_progress() -> void:
	order_ui.update_progress(EvaluationSystem.evaluate(order_manager.current_order, cake))


func _update_hud() -> void:
	coins_label.text = "Moedas: %d" % GameState.coins
	reputation_label.text = "Reputação: %d" % GameState.reputation
	served_label.text = "Clientes: %d  |  Média: %.1f estrelas" % [GameState.customers_served, GameState.get_average_stars()]


# --- Barra inferior ----------------------------------------------------------------

func _select_tab(tab: Tab) -> void:
	_current_tab = tab
	match tab:
		Tab.BASES:
			tab_bases.button_pressed = true
		Tab.TOPPINGS:
			tab_toppings.button_pressed = true
		Tab.DECORATIONS:
			tab_decorations.button_pressed = true
	_rebuild_palette()


func _tab_category() -> IngredientData.Category:
	match _current_tab:
		Tab.TOPPINGS:
			return IngredientData.Category.TOPPING
		Tab.DECORATIONS:
			return IngredientData.Category.DECORATION
	return IngredientData.Category.BASE


func _rebuild_palette() -> void:
	for child in palette.get_children():
		palette.remove_child(child)
		child.queue_free()
	for data in GameData.get_by_category(_tab_category()):
		var button := IngredientButton.new()
		palette.add_child(button)
		button.setup(data, not GameData.is_unlocked(data))
		button.ingredient_pressed.connect(_on_ingredient_pressed)
		button.ingredient_drag_started.connect(_on_decoration_drag_started.bind(button))
	match _current_tab:
		Tab.BASES:
			palette_hint.text = "Toque para empilhar uma camada. Toque numa camada do bolo para trocá-la."
		Tab.TOPPINGS:
			palette_hint.text = "Toque para aplicar a cobertura (toque de novo para remover)."
		Tab.DECORATIONS:
			palette_hint.text = "Arraste até o bolo (ou toque para colocar). Arraste para fora ou toque 2x para remover."
	_refresh_palette_highlight()


func _refresh_palette_highlight() -> void:
	for child in palette.get_children():
		var button := child as IngredientButton
		if button == null:
			continue
		var on := false
		if button.data.category == IngredientData.Category.TOPPING:
			on = cake.topping == button.data
		elif button.data.category == IngredientData.Category.BASE and cake.selected_layer >= 0:
			on = cake.layers[cake.selected_layer] == button.data
		button.highlighted = on


func _on_ingredient_pressed(data: IngredientData) -> void:
	if result_popup.visible:
		return
	match data.category:
		IngredientData.Category.BASE:
			if cake.selected_layer >= 0:
				cake.replace_layer(cake.selected_layer, data)
				cake.selected_layer = -1
			elif not cake.add_layer(data):
				_toast("Máximo de %d camadas!" % CakeBuilder.MAX_LAYERS)
		IngredientData.Category.TOPPING:
			if not cake.set_topping(data):
				_toast("Monte as camadas antes da cobertura!")


# --- Arraste de decorações (toque) -------------------------------------------------

func _on_decoration_drag_started(data: IngredientData, button: IngredientButton) -> void:
	if result_popup.visible or _drag_source != DragSource.NONE:
		return
	if not cake.can_decorate():
		_toast("Monte as camadas antes de decorar!")
		return
	_drag_data = data
	_drag_item = DECORATION_SCENE.instantiate() as DecorationItem
	_drag_item.data = data
	_drag_item.visual_seed = randi()
	drag_layer.add_child(_drag_item)
	_drag_item.set_dragging(true)
	# No desktop o evento de toque chega antes do clique (mesmo frame);
	# no mobile chega logo depois e corrige a posição em _on_pointer_down.
	var start := _pointer if _pointer_frame == Engine.get_process_frames() else button.get_global_rect().get_center()
	_drag_item.global_position = start
	_drag_start = start
	_drag_source = DragSource.PALETTE


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.index != 0:
			return
		_set_pointer(touch.position)
		if touch.pressed:
			_on_pointer_down(touch.position)
		else:
			_on_pointer_up(touch.position)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index != 0:
			return
		_set_pointer(drag.position)
		_on_pointer_move(drag.position)


func _set_pointer(pos: Vector2) -> void:
	_pointer = pos
	_pointer_frame = Engine.get_process_frames()


func _on_pointer_down(pos: Vector2) -> void:
	if result_popup.visible:
		return
	if _drag_source == DragSource.PALETTE:
		_drag_item.global_position = pos
		_drag_start = pos
		return
	if _drag_source != DragSource.NONE:
		return
	# 1) Pegou uma decoração já colocada?
	var item := cake.get_decoration_at(pos)
	if item:
		_drag_source = DragSource.CAKE
		_drag_item = item
		_drag_start = pos
		_drag_offset = item.position - cake.global_to_cake(pos)
		cake.begin_move(item)
		get_viewport().set_input_as_handled()
		return
	# 2) Tocou numa camada? Seleciona para trocar o sabor.
	var layer_index := cake.get_layer_index_at(pos)
	if layer_index >= 0:
		cake.selected_layer = -1 if cake.selected_layer == layer_index else layer_index
		_refresh_palette_highlight()
	elif cake.get_global_rect().has_point(pos):
		cake.selected_layer = -1
		_refresh_palette_highlight()


func _on_pointer_move(pos: Vector2) -> void:
	match _drag_source:
		DragSource.PALETTE:
			_drag_item.global_position = pos
			_drag_item.set_valid(cake.is_global_point_valid(pos))
		DragSource.CAKE:
			cake.move_item_to(_drag_item, pos, _drag_offset)


func _on_pointer_up(pos: Vector2) -> void:
	var moved := pos.distance_to(_drag_start) > TAP_MAX_DISTANCE
	match _drag_source:
		DragSource.PALETTE:
			var placed := false
			if not moved:
				placed = cake.place_decoration_random(_drag_data, _drag_item.visual_seed)
			elif cake.is_global_point_valid(pos):
				placed = cake.place_new_decoration(_drag_data, pos, _drag_item.visual_seed)
			if not placed:
				_toast("Solte a decoração em cima do bolo")
			_drag_item.queue_free()
		DragSource.CAKE:
			if not moved:
				cake.cancel_move(_drag_item)
				_handle_tap_on_decoration(_drag_item)
			elif cake.end_move(_drag_item) == CakeBuilder.MoveResult.REMOVED:
				_toast("Decoração removida")
		_:
			return
	_reset_drag_state()


func _handle_tap_on_decoration(item: DecorationItem) -> void:
	var now := Time.get_ticks_msec()
	if _last_tap_item == item and now - _last_tap_ms <= DOUBLE_TAP_MS:
		cake.remove_decoration(item)
		_toast("Decoração removida")
		_last_tap_item = null
	else:
		_last_tap_item = item
		_last_tap_ms = now


func _cancel_drag() -> void:
	match _drag_source:
		DragSource.PALETTE:
			_drag_item.queue_free()
		DragSource.CAKE:
			cake.cancel_move(_drag_item)
	_reset_drag_state()


func _reset_drag_state() -> void:
	_drag_source = DragSource.NONE
	_drag_item = null
	_drag_data = null


# --- Feedback --------------------------------------------------------------------

func _toast(message: String, duration: float = 1.6) -> void:
	toast_label.text = message
	if _toast_tween:
		_toast_tween.kill()
	toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(duration)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.4)
