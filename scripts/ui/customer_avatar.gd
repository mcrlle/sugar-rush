class_name CustomerAvatar
extends Control
## Rosto placeholder do cliente, desenhado por código. O humor muda a boca.

enum Mood { NEUTRAL, HAPPY, ECSTATIC, SAD }

const INK := Color(0.25, 0.15, 0.15)

var skin_color: Color = Color(1.0, 0.85, 0.7): set = set_skin_color
var hair_color: Color = Color(0.35, 0.22, 0.12): set = set_hair_color
var mood: Mood = Mood.NEUTRAL: set = set_mood


func set_skin_color(value: Color) -> void:
	skin_color = value
	queue_redraw()


func set_hair_color(value: Color) -> void:
	hair_color = value
	queue_redraw()


func set_mood(value: Mood) -> void:
	mood = value
	queue_redraw()


static func mood_from_stars(stars: int) -> Mood:
	if stars >= 5:
		return Mood.ECSTATIC
	if stars >= 4:
		return Mood.HAPPY
	if stars >= 3:
		return Mood.NEUTRAL
	return Mood.SAD


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.42
	var c := size * 0.5 + Vector2(0, r * 0.08)
	# Cabelo atrás + rosto
	draw_circle(c + Vector2(0, -r * 0.3), r * 0.95, hair_color)
	draw_circle(c, r * 0.85, skin_color)
	# Olhos
	for side: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(side * r * 0.32, -r * 0.12), r * 0.09, INK)
	# Bochechas
	for side: float in [-1.0, 1.0]:
		draw_circle(c + Vector2(side * r * 0.5, r * 0.18), r * 0.12, Color(1, 0.5, 0.55, 0.35))
	# Boca
	match mood:
		Mood.HAPPY:
			draw_arc(c + Vector2(0, r * 0.12), r * 0.32, 0.3, PI - 0.3, 18, INK, 4.0, true)
		Mood.ECSTATIC:
			var mouth := PackedVector2Array()
			for i in 13:
				var angle := PI * i / 12.0
				mouth.append(c + Vector2(0, r * 0.15) + Vector2(cos(angle), sin(angle)) * r * 0.36)
			draw_colored_polygon(mouth, INK)
		Mood.SAD:
			draw_arc(c + Vector2(0, r * 0.62), r * 0.3, PI + 0.5, TAU - 0.5, 18, INK, 4.0, true)
		_:
			draw_line(c + Vector2(-r * 0.22, r * 0.38), c + Vector2(r * 0.22, r * 0.38), INK, 4.0, true)
