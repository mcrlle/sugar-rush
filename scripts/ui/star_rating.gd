class_name StarRating
extends Control
## Exibe de 0 a 5 estrelas, com animação de "crescimento".

const FILLED := Color(1, 0.78, 0.15)
const EMPTY := Color(0.85, 0.8, 0.82)

@export var max_stars: int = 5
var value: float = 0.0: set = set_value

var _tween: Tween


func set_value(v: float) -> void:
	value = clampf(v, 0.0, max_stars)
	queue_redraw()


func animate_to(stars: int) -> void:
	if _tween:
		_tween.kill()
	value = 0.0
	_tween = create_tween()
	_tween.tween_property(self, "value", float(stars), 0.25 * stars + 0.2).set_delay(0.25)


func _draw() -> void:
	var spacing := size.x / max_stars
	var r := minf(spacing, size.y) * 0.45
	for i in max_stars:
		var c := Vector2(spacing * (i + 0.5), size.y * 0.5)
		draw_colored_polygon(DecorationItem.star_points(c, r, r * 0.45), EMPTY)
		var fill := clampf(value - i, 0.0, 1.0)
		if fill > 0.01:
			# Estrela "nasce" crescendo e passa um pouco do tamanho (efeito pop).
			var k := fill * (1.0 + 0.15 * sin(fill * PI))
			draw_colored_polygon(DecorationItem.star_points(c, r * k, r * k * 0.45), FILLED)
