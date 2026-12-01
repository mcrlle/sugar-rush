class_name OrderManager
extends Node
## Gera comandas procedurais com base nos ingredientes desbloqueados e na dificuldade.

signal order_generated(order: OrderData)

const CUSTOMER_NAMES: Array[String] = [
	"Ana", "Bruno", "Carla", "Diego", "Elisa", "Fábio", "Gabi", "Heitor",
	"Isis", "João", "Lara", "Miguel", "Nina", "Otávio", "Paula", "Rafa",
	"Sofia", "Tiago", "Vera", "Yuri",
]
const GREETINGS: Array[String] = [
	"Oi! Preciso de um bolo para a festa de hoje!",
	"É aniversário da minha avó, capricha!",
	"Quero surpreender alguém especial...",
	"Vi seus bolos na internet, quero um!",
	"Festa no escritório! Pode ser assim?",
	"Meu filho escolheu tudo, olha só:",
	"Estou com pressa, mas quero bonito!",
]
const HAIR_COLORS: Array[Color] = [
	Color(0.2, 0.12, 0.08), Color(0.45, 0.28, 0.12), Color(0.95, 0.8, 0.4),
	Color(0.75, 0.3, 0.15), Color(0.15, 0.15, 0.18), Color(0.85, 0.85, 0.85),
]
const SKIN_COLORS: Array[Color] = [
	Color(1.0, 0.87, 0.74), Color(0.93, 0.75, 0.6), Color(0.78, 0.57, 0.42),
	Color(0.6, 0.42, 0.3), Color(0.45, 0.3, 0.22),
]

@export var min_layers: int = 1
@export var max_layers: int = 4
## Chance de a cobertura ser obrigatória (senão fica "à escolha").
@export_range(0.0, 1.0) var required_topping_chance: float = 0.85
## Chance de o pedido proibir uma decoração (a partir da dificuldade 1).
@export_range(0.0, 1.0) var forbidden_chance: float = 0.3

var current_order: OrderData

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func generate_order() -> OrderData:
	var difficulty := GameState.get_difficulty()
	var bases := GameData.get_by_category(IngredientData.Category.BASE, true)
	var toppings := GameData.get_by_category(IngredientData.Category.TOPPING, true)
	var decorations := GameData.get_by_category(IngredientData.Category.DECORATION, true)

	var order := OrderData.new()
	order.customer_name = _pick(CUSTOMER_NAMES)
	order.request_text = _pick(GREETINGS)
	order.skin_color = _pick(SKIN_COLORS)
	order.hair_color = _pick(HAIR_COLORS)

	# 1) Camadas: mais camadas e mais sabores diferentes conforme a dificuldade.
	if not bases.is_empty():
		var layer_count := clampi(_rng.randi_range(1, 2 + difficulty), min_layers, max_layers)
		var flavor_variety := clampi(_rng.randi_range(1, 1 + int(difficulty / 2.0) + 1), 1, mini(layer_count, bases.size()))
		var flavors := _pick_distinct(bases, flavor_variety)
		# Garante que todos os sabores sorteados apareçam pelo menos uma vez.
		for i in layer_count:
			var flavor: IngredientData = flavors[i] if i < flavors.size() else flavors[_rng.randi_range(0, flavors.size() - 1)]
			order.layers.append(flavor)

	# 2) Cobertura.
	if not toppings.is_empty() and _rng.randf() < required_topping_chance:
		order.topping = _pick(toppings)

	# 3) Decorações obrigatórias.
	var chosen: Array = []
	if not decorations.is_empty():
		var kinds := clampi(_rng.randi_range(1, 1 + difficulty), 1, mini(3, decorations.size()))
		chosen = _pick_distinct(decorations, kinds)
		for deco: IngredientData in chosen:
			var req := DecorationRequirement.new()
			req.decoration = deco
			req.min_count = _rng.randi_range(1, 3 + difficulty)
			order.decorations.append(req)

	# 4) Decoração proibida (opcional).
	var remaining := decorations.filter(func(d: IngredientData) -> bool: return not chosen.has(d))
	if difficulty >= 1 and not remaining.is_empty() and _rng.randf() < forbidden_chance:
		order.forbidden.append(_pick(remaining))

	order.base_reward = 15 + order.layers.size() * 5 + order.decorations.size() * 5 + difficulty * 5

	current_order = order
	order_generated.emit(order)
	return order


func _pick(arr: Array) -> Variant:
	return arr[_rng.randi_range(0, arr.size() - 1)]


func _pick_distinct(arr: Array, amount: int) -> Array:
	var pool := arr.duplicate()
	# Fisher-Yates com o RNG próprio (permite seed fixa para testes).
	for i in range(pool.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp: Variant = pool[i]
		pool[i] = pool[j]
		pool[j] = tmp
	return pool.slice(0, mini(amount, pool.size()))
