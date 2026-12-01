class_name DecorationItem
extends Node2D
## Uma decoração posicionada (ou sendo arrastada) sobre o bolo.
## O desenho é feito por código (placeholder) a partir de IngredientData.shape.
## O input é tratado centralmente pelo Main (drag controller) para suportar toque.

const BASE_RADIUS := 32.0
## Área de toque maior que o desenho (ergonomia mobile).
const TOUCH_SLOP := 1.35
const SPRINKLE_EXTRA_COLORS: Array[Color] = [
	Color(1, 0.95, 0.4), Color(1, 1, 1), Color(0.6, 1, 0.6), Color(0.75, 0.55, 1),
]

var data: IngredientData: set = set_data
## Semente para variações visuais (granulado), salva no estado do bolo.
var visual_seed: int = 0: set = set_visual_seed

var _dragging := false
var _valid := true


func set_data(value: IngredientData) -> void:
	data = value
	queue_redraw()


func set_visual_seed(value: int) -> void:
	visual_seed = value
	queue_redraw()


func set_dragging(value: bool) -> void:
	_dragging = value
	scale = Vector2.ONE * (1.2 if value else 1.0)
	z_index = 10 if value else 0
	if not value:
		set_valid(true)
	queue_redraw()


## Feedback visual: vermelho translúcido quando fora da área válida.
func set_valid(value: bool) -> void:
	_valid = value
	modulate = Color.WHITE if value else Color(1.0, 0.45, 0.45, 0.7)


func get_radius() -> float:
	return BASE_RADIUS * (data.size_scale if data else 1.0)


func contains_global_point(global_point: Vector2) -> bool:
	var local := get_global_transform_with_canvas().affine_inverse() * global_point
	return local.length() <= get_radius() * TOUCH_SLOP


func _draw() -> void:
	if data == null:
		return
	if _dragging:
		draw_circle(Vector2(6, 12), get_radius() * 0.9, Color(0, 0, 0, 0.18))
	draw_decoration(self, data, Vector2.ZERO, get_radius(), visual_seed)


# --- Desenho estático (reutilizado pelos botões da barra inferior) -------------

static func draw_decoration(ci: CanvasItem, d: IngredientData, c: Vector2, r: float, seed_value: int) -> void:
	match d.shape:
		IngredientData.Shape.BERRY:
			_draw_berry(ci, d, c, r)
		IngredientData.Shape.CANDLE:
			_draw_candle(ci, d, c, r)
		IngredientData.Shape.SPRINKLES:
			_draw_sprinkles(ci, d, c, r, seed_value)
		IngredientData.Shape.FLOWER:
			_draw_flower(ci, d, c, r)
		IngredientData.Shape.STAR:
			var pts := star_points(c, r, r * 0.45)
			ci.draw_colored_polygon(pts, d.color)
			pts.append(pts[0])
			ci.draw_polyline(pts, d.secondary_color, 3.0, true)
		IngredientData.Shape.CHERRY:
			ci.draw_line(c + Vector2(0, -r * 0.2), c + Vector2(r * 0.35, -r * 1.0), d.secondary_color, 4.0, true)
			ci.draw_circle(c + Vector2(0, r * 0.2), r * 0.62, d.color)
			ci.draw_circle(c + Vector2(-r * 0.2, 0), r * 0.15, Color(1, 1, 1, 0.6))


static func _draw_berry(ci: CanvasItem, d: IngredientData, c: Vector2, r: float) -> void:
	ci.draw_circle(c + Vector2(0, -r * 0.15), r * 0.78, d.color)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.76, -r * 0.0), c + Vector2(r * 0.76, -r * 0.0), c + Vector2(0, r * 0.95),
	]), d.color)
	for seed_pos: Vector2 in [Vector2(-0.35, -0.2), Vector2(0.3, -0.3), Vector2(0, 0.1), Vector2(-0.2, 0.45), Vector2(0.25, 0.35)]:
		ci.draw_circle(c + seed_pos * r, r * 0.07, Color(1, 0.9, 0.5))
	ci.draw_colored_polygon(star_points(c + Vector2(0, -r * 0.82), r * 0.42, r * 0.15), d.secondary_color)


static func _draw_candle(ci: CanvasItem, d: IngredientData, c: Vector2, r: float) -> void:
	var body := Rect2(c.x - r * 0.22, c.y - r * 0.6, r * 0.44, r * 1.5)
	ci.draw_rect(body, d.color)
	for i in 3:
		var y := body.position.y + body.size.y * (0.2 + 0.3 * i)
		ci.draw_line(Vector2(body.position.x, y + r * 0.12), Vector2(body.end.x, y - r * 0.12), d.secondary_color, 4.0)
	ci.draw_line(c + Vector2(0, -r * 0.6), c + Vector2(0, -r * 0.78), Color(0.2, 0.2, 0.2), 3.0)
	# Chama (gota)
	var flame_c := c + Vector2(0, -r * 0.98)
	ci.draw_circle(flame_c, r * 0.2, Color(1, 0.55, 0.1))
	ci.draw_colored_polygon(PackedVector2Array([
		flame_c + Vector2(-r * 0.19, -r * 0.05), flame_c + Vector2(r * 0.19, -r * 0.05), flame_c + Vector2(0, -r * 0.45),
	]), Color(1, 0.55, 0.1))
	ci.draw_circle(flame_c + Vector2(0, r * 0.03), r * 0.1, Color(1, 0.95, 0.4))


static func _draw_sprinkles(ci: CanvasItem, d: IngredientData, c: Vector2, r: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var colors: Array[Color] = [d.color, d.secondary_color]
	colors.append_array(SPRINKLE_EXTRA_COLORS)
	for i in 11:
		var angle := rng.randf() * TAU
		var dist := sqrt(rng.randf()) * r * 0.85
		var pos := c + Vector2(cos(angle), sin(angle)) * dist
		var pts := _rotated_rect(pos, Vector2(r * 0.2, r * 0.06), rng.randf() * TAU)
		ci.draw_colored_polygon(pts, colors[rng.randi_range(0, colors.size() - 1)])


static func _draw_flower(ci: CanvasItem, d: IngredientData, c: Vector2, r: float) -> void:
	for i in 5:
		var angle := -PI / 2.0 + i * TAU / 5.0
		ci.draw_circle(c + Vector2(cos(angle), sin(angle)) * r * 0.5, r * 0.42, d.color)
	ci.draw_circle(c, r * 0.32, d.secondary_color)


static func star_points(c: Vector2, outer: float, inner: float, tips: int = 5) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in tips * 2:
		var radius := outer if i % 2 == 0 else inner
		var angle := -PI / 2.0 + i * PI / tips
		pts.append(c + Vector2(cos(angle), sin(angle)) * radius)
	return pts


static func _rotated_rect(center: Vector2, half: Vector2, angle: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		pts.append(center + (corner * half).rotated(angle))
	return pts
