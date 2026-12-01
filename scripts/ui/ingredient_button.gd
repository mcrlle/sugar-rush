class_name IngredientButton
extends Button
## Botão grande da barra inferior com prévia desenhada do ingrediente.
## Massas/coberturas: emitem `ingredient_pressed` ao tocar.
## Decorações: emitem `ingredient_drag_started` ao encostar o dedo (início do arraste).

signal ingredient_pressed(data: IngredientData)
signal ingredient_drag_started(data: IngredientData)

const BUTTON_SIZE := Vector2(200, 168)
const LABEL_HEIGHT := 58.0

var data: IngredientData
var locked: bool = false
var highlighted: bool = false: set = set_highlighted


func setup(ingredient: IngredientData, is_locked: bool) -> void:
	data = ingredient
	locked = is_locked
	custom_minimum_size = BUTTON_SIZE
	focus_mode = Control.FOCUS_NONE
	disabled = is_locked
	text = ""
	tooltip_text = ingredient.display_name

	var label := Label.new()
	label.text = ingredient.display_name if not is_locked else "%s\nReputação %d" % [ingredient.display_name, ingredient.unlock_reputation]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 22 if is_locked else 26)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.anchor_left = 0.0
	label.anchor_right = 1.0
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_left = 6.0
	label.offset_right = -6.0
	label.offset_top = -LABEL_HEIGHT - 6.0
	label.offset_bottom = -6.0

	if ingredient.is_decoration():
		button_down.connect(func() -> void: ingredient_drag_started.emit(data))
	else:
		pressed.connect(func() -> void: ingredient_pressed.emit(data))


func set_highlighted(value: bool) -> void:
	highlighted = value
	queue_redraw()


func _draw() -> void:
	if data == null:
		return
	var area := Rect2(Vector2(0, 8), Vector2(size.x, size.y - LABEL_HEIGHT - 8))
	var c := area.get_center()
	match data.category:
		IngredientData.Category.BASE:
			var slice := Rect2(c - Vector2(62, 30), Vector2(124, 60))
			draw_rect(slice, data.color)
			draw_rect(Rect2(slice.position.x, c.y - 4, slice.size.x, 8), data.secondary_color)
			draw_rect(slice, data.color.darkened(0.3), false, 3.0)
		IngredientData.Category.TOPPING:
			draw_circle(c, 40, data.secondary_color)
			draw_circle(c + Vector2(0, -3), 34, data.color)
			draw_circle(c + Vector2(-12, -14), 8, Color(1, 1, 1, 0.5))
		IngredientData.Category.DECORATION:
			DecorationItem.draw_decoration(self, data, c + Vector2(0, 6), 36.0, 7)
	if locked:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.2, 0.25, 0.45))
	if highlighted:
		draw_rect(Rect2(Vector2(4, 4), size - Vector2(8, 8)), Color(1, 0.75, 0.1), false, 6.0)
