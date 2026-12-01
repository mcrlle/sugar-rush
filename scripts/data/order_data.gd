class_name OrderData
extends Resource
## Comanda de um cliente. Pode ser gerada pelo OrderManager ou criada à mão
## no Inspector (ex.: pedidos especiais de história/tutorial).

@export var customer_name: String = "Cliente"
@export var skin_color: Color = Color(1.0, 0.85, 0.7)
@export var hair_color: Color = Color(0.35, 0.22, 0.12)
@export_multiline var request_text: String = ""

## Massas exigidas (a ordem não importa; conta a quantidade de cada sabor).
@export var layers: Array[IngredientData] = []
## Cobertura exigida. Nulo = "à escolha do confeiteiro".
@export var topping: IngredientData
## Decorações mínimas exigidas.
@export var decorations: Array[DecorationRequirement] = []
## Decorações que o cliente NÃO quer.
@export var forbidden: Array[IngredientData] = []
## Moedas pagas por um bolo perfeito (antes de bônus).
@export var base_reward: int = 20


## Agrupa as camadas por sabor: [{ "data": IngredientData, "count": int }, ...]
func get_layer_requirements() -> Array[Dictionary]:
	var by_id: Dictionary = {}
	var ordered_ids: Array[StringName] = []
	for layer: IngredientData in layers:
		if layer == null:
			continue
		if not by_id.has(layer.id):
			by_id[layer.id] = {"data": layer, "count": 0}
			ordered_ids.append(layer.id)
		by_id[layer.id]["count"] += 1
	var result: Array[Dictionary] = []
	for layer_id: StringName in ordered_ids:
		result.append(by_id[layer_id])
	return result
