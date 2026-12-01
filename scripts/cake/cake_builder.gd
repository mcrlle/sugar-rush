class_name CakeBuilder
extends Control
## Área de montagem: guarda e desenha o estado do bolo (camadas, cobertura,
## decorações) e oferece a API usada pelo Main (adicionar, trocar, desfazer...).
##
## Coordenadas "do bolo": origem no centro da base do bolo (sobre o prato),
## eixo Y para cima negativo. O nó $Decorations fica nessa origem, então a
## posição das decorações já está nesse sistema.

signal cake_changed
signal layer_selection_changed(index: int)

enum MoveResult { UNCHANGED, MOVED, REMOVED }

const DECORATION_SCENE: PackedScene = preload("res://scenes/DecorationItem.tscn")
const MAX_LAYERS := 5
const MAX_UNDO := 40
const PLATE_MARGIN := 70.0
const MAX_LAYER_HEIGHT := 86.0
const MAX_LAYER_WIDTH := 620.0
const TOPPING_THICKNESS := 26.0
## Quanto acima do topo do bolo uma decoração ainda pode ficar (velas, cerejas).
const AREA_TOP_PADDING := 30.0
const FILLING_COLOR := Color(1, 0.97, 0.9)
const PLATE_COLOR := Color(1, 1, 1)
const PLATE_SHADOW := Color(0.85, 0.78, 0.8)
const SELECT_COLOR := Color(1, 0.8, 0.1)

@onready var decorations_root: Node2D = $Decorations
@onready var hint_label: Label = $HintLabel

var layers: Array[IngredientData] = []
var topping: IngredientData = null
var selected_layer: int = -1: set = set_selected_layer

var _undo_stack: Array[Dictionary] = []
var _move_snapshot: Dictionary = {}
var _move_origin := Vector2.ZERO
var _style := StyleBoxFlat.new()
var _bounce_tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)
	_style.set_corner_radius_all(16)
	_on_resized()
	_update_hint()


func _on_resized() -> void:
	decorations_root.position = _anchor()
	pivot_offset = _anchor()
	_clamp_decorations()
	queue_redraw()


# --- Geometria -----------------------------------------------------------------

func _anchor() -> Vector2:
	return Vector2(size.x * 0.5, size.y - PLATE_MARGIN)


func _layer_size() -> Vector2:
	var w := minf(MAX_LAYER_WIDTH, size.x * 0.75)
	var h := minf(MAX_LAYER_HEIGHT, maxf(30.0, (size.y - PLATE_MARGIN - 70.0) / MAX_LAYERS))
	return Vector2(w, h)


## Retângulo da camada i (0 = base) em coordenadas do bolo.
func _layer_rect(index: int) -> Rect2:
	var s := _layer_size()
	return Rect2(-s.x * 0.5, -(index + 1) * s.y, s.x, s.y)


## Área válida para decorações (frente + topo do bolo). Vazia se não há camadas.
func get_valid_area() -> Rect2:
	if layers.is_empty():
		return Rect2()
	var s := _layer_size()
	var height := layers.size() * s.y + AREA_TOP_PADDING
	return Rect2(-s.x * 0.5, -height, s.x, height)


func global_to_cake(global_point: Vector2) -> Vector2:
	return decorations_root.get_global_transform_with_canvas().affine_inverse() * global_point


func is_cake_point_valid(cake_point: Vector2) -> bool:
	var area := get_valid_area()
	return area.has_area() and area.has_point(cake_point)


func is_global_point_valid(global_point: Vector2) -> bool:
	return is_cake_point_valid(global_to_cake(global_point))


func get_layer_index_at(global_point: Vector2) -> int:
	var p := global_to_cake(global_point)
	for i in range(layers.size() - 1, -1, -1):
		if _layer_rect(i).has_point(p):
			return i
	return -1


# --- Camadas e cobertura -------------------------------------------------------

func can_decorate() -> bool:
	return not layers.is_empty()


func is_full() -> bool:
	return layers.size() >= MAX_LAYERS


func add_layer(data: IngredientData) -> bool:
	if data == null or is_full():
		return false
	_push_undo()
	layers.append(data)
	_after_change()
	return true


## Troca o sabor de uma camada existente.
func replace_layer(index: int, data: IngredientData) -> bool:
	if index < 0 or index >= layers.size() or layers[index] == data:
		return false
	_push_undo()
	layers[index] = data
	_after_change()
	return true


## Aplica a cobertura. Tocar na mesma cobertura novamente a remove.
func set_topping(data: IngredientData) -> bool:
	if layers.is_empty():
		return false
	_push_undo()
	topping = null if topping == data else data
	_after_change()
	return true


func set_selected_layer(value: int) -> void:
	var new_value := value if value >= 0 and value < layers.size() else -1
	if new_value == selected_layer:
		return
	selected_layer = new_value
	queue_redraw()
	_update_hint()
	layer_selection_changed.emit(selected_layer)


# --- Decorações ----------------------------------------------------------------

func get_decorations() -> Array[DecorationItem]:
	var result: Array[DecorationItem] = []
	for child in decorations_root.get_children():
		if child is DecorationItem:
			result.append(child as DecorationItem)
	return result


func place_new_decoration(data: IngredientData, global_point: Vector2, seed_value: int = 0) -> bool:
	var p := global_to_cake(global_point)
	if not is_cake_point_valid(p):
		return false
	_push_undo()
	_spawn_decoration(data, p, randf_range(-0.35, 0.35), seed_value)
	_after_change()
	return true


## Toque rápido no botão: coloca a decoração em um ponto aleatório válido.
func place_decoration_random(data: IngredientData, seed_value: int = 0) -> bool:
	var area := get_valid_area().grow(-24.0)
	if not area.has_area():
		return false
	var p := Vector2(randf_range(area.position.x, area.end.x), randf_range(area.position.y, area.end.y))
	_push_undo()
	_spawn_decoration(data, p, randf_range(-0.35, 0.35), seed_value)
	_after_change()
	return true


func get_decoration_at(global_point: Vector2) -> DecorationItem:
	var children := decorations_root.get_children()
	for i in range(children.size() - 1, -1, -1):
		var item := children[i] as DecorationItem
		if item and item.contains_global_point(global_point):
			return item
	return null


func begin_move(item: DecorationItem) -> void:
	_move_snapshot = _snapshot()
	_move_origin = item.position
	decorations_root.move_child(item, decorations_root.get_child_count() - 1)
	item.set_dragging(true)


## Move a decoração seguindo o dedo. Retorna se a posição é válida.
func move_item_to(item: DecorationItem, global_point: Vector2, offset: Vector2) -> bool:
	item.position = global_to_cake(global_point) + offset
	var valid := is_cake_point_valid(item.position)
	item.set_valid(valid)
	return valid


## Solta a decoração: fica no novo lugar ou é removida se estiver fora do bolo.
func end_move(item: DecorationItem) -> MoveResult:
	item.set_dragging(false)
	if item.position.distance_to(_move_origin) < 1.0:
		item.position = _move_origin
		return MoveResult.UNCHANGED
	_push_snapshot(_move_snapshot)
	if is_cake_point_valid(item.position):
		_after_change()
		return MoveResult.MOVED
	_free_decoration(item)
	_after_change()
	return MoveResult.REMOVED


func cancel_move(item: DecorationItem) -> void:
	item.position = _move_origin
	item.set_dragging(false)


func remove_decoration(item: DecorationItem) -> void:
	_push_undo()
	_free_decoration(item)
	_after_change()


func _spawn_decoration(data: IngredientData, cake_pos: Vector2, rot: float, seed_value: int) -> DecorationItem:
	var item := DECORATION_SCENE.instantiate() as DecorationItem
	item.data = data
	item.visual_seed = seed_value
	item.position = cake_pos
	# Velas ficam sempre em pé.
	item.rotation = 0.0 if data.shape == IngredientData.Shape.CANDLE else rot
	decorations_root.add_child(item)
	return item


func _free_decoration(item: DecorationItem) -> void:
	if item.get_parent() == decorations_root:
		decorations_root.remove_child(item)
	item.queue_free()


func _clamp_decorations() -> void:
	if not is_node_ready():
		return
	var area := get_valid_area()
	if not area.has_area():
		return
	for item in get_decorations():
		item.position = item.position.clamp(area.position, area.end)


# --- Consultas usadas pela avaliação ---------------------------------------------

## { id: quantidade } das camadas.
func get_layer_counts() -> Dictionary:
	var counts: Dictionary = {}
	for layer in layers:
		counts[layer.id] = int(counts.get(layer.id, 0)) + 1
	return counts


## { id: quantidade } das decorações.
func get_decoration_counts() -> Dictionary:
	var counts: Dictionary = {}
	for item in get_decorations():
		if item.data:
			counts[item.data.id] = int(counts.get(item.data.id, 0)) + 1
	return counts


# --- Desfazer / limpar ---------------------------------------------------------

func can_undo() -> bool:
	return not _undo_stack.is_empty()


func undo() -> bool:
	if _undo_stack.is_empty():
		return false
	_restore(_undo_stack.pop_back())
	_after_change()
	return true


func clear_cake() -> void:
	if layers.is_empty() and topping == null and get_decorations().is_empty():
		return
	_push_undo()
	_restore({"layers": [], "topping": null, "decorations": []})
	_after_change()


## Bolo novo para o próximo cliente (sem histórico de desfazer).
func reset() -> void:
	_undo_stack.clear()
	_restore({"layers": [], "topping": null, "decorations": []})
	_after_change()


func _snapshot() -> Dictionary:
	var decos: Array = []
	for item in get_decorations():
		decos.append({"data": item.data, "pos": item.position, "rot": item.rotation, "seed": item.visual_seed})
	return {"layers": layers.duplicate(), "topping": topping, "decorations": decos}


func _push_undo() -> void:
	_push_snapshot(_snapshot())


func _push_snapshot(snapshot: Dictionary) -> void:
	_undo_stack.append(snapshot)
	if _undo_stack.size() > MAX_UNDO:
		_undo_stack.pop_front()


func _restore(snapshot: Dictionary) -> void:
	layers.assign(snapshot["layers"])
	topping = snapshot["topping"]
	for item in get_decorations():
		_free_decoration(item)
	for d: Dictionary in snapshot["decorations"]:
		_spawn_decoration(d["data"], d["pos"], d["rot"], d["seed"])


func _after_change() -> void:
	if selected_layer >= layers.size():
		selected_layer = -1
	_update_hint()
	queue_redraw()
	_bounce()
	cake_changed.emit()


func _update_hint() -> void:
	if not is_node_ready():
		return
	if layers.is_empty():
		hint_label.text = "Toque em uma MASSA para começar o bolo"
	elif selected_layer >= 0:
		hint_label.text = "Camada %d selecionada: toque em outra massa para trocar" % (selected_layer + 1)
	else:
		hint_label.text = ""


func _bounce() -> void:
	if not is_inside_tree():
		return
	if _bounce_tween:
		_bounce_tween.kill()
	scale = Vector2(1.03, 0.97)
	_bounce_tween = create_tween()
	_bounce_tween.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Desenho -------------------------------------------------------------------

func _draw() -> void:
	var anchor := _anchor()
	var s := _layer_size()

	# Prato (elipse achatada)
	draw_set_transform(anchor + Vector2(0, 14), 0.0, Vector2(1.0, 0.2))
	draw_circle(Vector2(0, 30), s.x * 0.68, PLATE_SHADOW)
	draw_circle(Vector2.ZERO, s.x * 0.68, PLATE_COLOR)
	draw_set_transform(anchor, 0.0, Vector2.ONE)

	if layers.is_empty():
		_draw_dashed_rect(_layer_rect(0), Color(0.7, 0.45, 0.55, 0.8))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	for i in layers.size():
		var rect := _layer_rect(i)
		_style.bg_color = layers[i].color
		_style.border_color = layers[i].color.darkened(0.25)
		_style.border_width_bottom = 8
		draw_style_box(_style, rect)
		if i > 0:
			# Recheio entre camadas
			draw_rect(Rect2(rect.position.x + 6, rect.end.y - 7, rect.size.x - 12, 12), FILLING_COLOR)
	_style.border_width_bottom = 0

	if topping:
		_draw_topping(s)

	if selected_layer >= 0:
		draw_rect(_layer_rect(selected_layer).grow(6), SELECT_COLOR, false, 6.0)

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_topping(s: Vector2) -> void:
	var top_y := -layers.size() * s.y
	var band := Rect2(-s.x * 0.5 - 8, top_y - 12, s.x + 16, TOPPING_THICKNESS + 12)
	_style.bg_color = topping.color
	_style.border_color = topping.secondary_color
	draw_style_box(_style, band)
	# Escorridos da calda (comprimentos fixos para não "piscar" a cada redraw)
	var drip_lengths: Array[float] = [26.0, 44.0, 18.0, 36.0, 52.0, 22.0, 40.0, 30.0, 48.0]
	var w := 18.0
	for k in drip_lengths.size():
		var x := lerpf(-s.x * 0.5 + 24.0, s.x * 0.5 - 24.0, k / float(drip_lengths.size() - 1))
		var length: float = minf(drip_lengths[k], s.y * layers.size() - 20.0)
		draw_rect(Rect2(x - w * 0.5, band.end.y - 6, w, length), topping.color)
		draw_circle(Vector2(x, band.end.y - 6 + length), w * 0.5, topping.color)
	# Brilho
	draw_line(Vector2(band.position.x + 30, band.position.y + 8), Vector2(band.position.x + band.size.x * 0.4, band.position.y + 8),
			Color(1, 1, 1, 0.45), 5.0)


func _draw_dashed_rect(rect: Rect2, color: Color) -> void:
	var corners := [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]
	for i in 4:
		draw_dashed_line(corners[i], corners[(i + 1) % 4], color, 4.0, 14.0)
