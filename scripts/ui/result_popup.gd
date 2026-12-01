class_name ResultPopup
extends Control
## Tela de avaliação exibida após entregar o bolo.

signal next_requested

@onready var panel: PanelContainer = %Panel
@onready var avatar: CustomerAvatar = %Avatar
@onready var title_label: Label = %TitleLabel
@onready var comment_label: Label = %CommentLabel
@onready var stars: StarRating = %Stars
@onready var score_label: Label = %ScoreLabel
@onready var checks_label: RichTextLabel = %ChecksLabel
@onready var reward_label: Label = %RewardLabel
@onready var next_button: Button = %NextButton


func _ready() -> void:
	hide()
	next_button.pressed.connect(_on_next_pressed)


func show_result(order: OrderData, result: EvaluationSystem.Result) -> void:
	avatar.skin_color = order.skin_color
	avatar.hair_color = order.hair_color
	avatar.mood = CustomerAvatar.mood_from_stars(result.stars)
	title_label.text = "%s avaliou seu bolo" % order.customer_name
	comment_label.text = "\"%s\"" % result.comment

	var lines: PackedStringArray = []
	for check: Dictionary in result.checks:
		var done: bool = check["done"]
		lines.append("[color=%s]%s %s[/color]" % ["#3e9d4f" if done else "#d23c4f", "[lb]OK[rb]" if done else "[lb]X[rb]", check["text"]])
	checks_label.text = "\n".join(lines)

	var reward_text := "+%d moedas" % result.coins
	if result.tip > 0:
		reward_text += "  (gorjeta +%d)" % result.tip
	if result.extra_decorations > 0:
		reward_text += "  (criatividade +%d)" % mini(result.extra_decorations, EvaluationSystem.MAX_CREATIVITY_BONUS)
	reward_text += "\nReputação %s%d" % ["+" if result.reputation_delta >= 0 else "", result.reputation_delta]
	reward_label.text = reward_text

	show()
	stars.animate_to(result.stars)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: score_label.text = "Nota: %d%%" % roundi(v), 0.0, float(result.score), 0.8)

	# Animação "pop" do painel
	await get_tree().process_frame
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.75, 0.75)
	var pop := create_tween()
	pop.tween_property(panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_next_pressed() -> void:
	hide()
	next_requested.emit()
