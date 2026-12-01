class_name OrderUI
extends PanelContainer
## Comanda do cliente (painel retrátil) com checklist em tempo real.

const COLOR_DONE := "#3e9d4f"
const COLOR_TODO := "#8a6a72"
const COLOR_BAD := "#d23c4f"

@onready var avatar: CustomerAvatar = %CustomerAvatar
@onready var name_label: Label = %CustomerName
@onready var request_label: Label = %RequestLabel
@onready var toggle_button: Button = %ToggleButton
@onready var body: VBoxContainer = %Body
@onready var requirements_label: RichTextLabel = %RequirementsLabel
@onready var reward_label: Label = %RewardLabel

var _order: OrderData
var _collapsed := false


func _ready() -> void:
	toggle_button.pressed.connect(func() -> void: set_collapsed(not _collapsed))


func show_order(order: OrderData) -> void:
	_order = order
	avatar.skin_color = order.skin_color
	avatar.hair_color = order.hair_color
	avatar.mood = CustomerAvatar.Mood.NEUTRAL
	name_label.text = order.customer_name
	request_label.text = "\"%s\"" % order.request_text
	reward_label.text = "Pagamento: até %d moedas" % order.base_reward
	set_collapsed(false)
	# Animação de chegada do cliente
	modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, 0.35)


## Atualiza o checklist a partir de uma avaliação parcial do bolo atual.
func update_progress(result: EvaluationSystem.Result) -> void:
	if result == null:
		requirements_label.text = ""
		return
	var lines: PackedStringArray = []
	for check: Dictionary in result.checks:
		var is_forbidden: bool = check["forbidden"]
		var done: bool = check["done"]
		var color := COLOR_DONE if done else (COLOR_BAD if is_forbidden else COLOR_TODO)
		# [lb]/[rb] = colchetes literais no BBCode
		var mark := "[lb]OK[rb]" if done else ("[lb]!![rb]" if is_forbidden else "[lb]  [rb]")
		var progress: String = check["progress"]
		var suffix := "  (%s)" % progress if progress != "" else ""
		lines.append("[color=%s]%s %s%s[/color]" % [color, mark, check["text"], suffix])
	requirements_label.text = "\n".join(lines)


func set_collapsed(value: bool) -> void:
	_collapsed = value
	body.visible = not value
	toggle_button.text = "Abrir" if value else "Fechar"
	# Encolhe o painel para o tamanho mínimo do conteúdo.
	reset_size()
