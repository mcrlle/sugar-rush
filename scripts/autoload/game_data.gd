extends Node
## Autoload "GameData": catálogo de ingredientes.
## Carrega todos os IngredientData (.tres) de INGREDIENTS_DIR na inicialização.

const INGREDIENTS_DIR := "res://data/ingredients/"

var _ingredients: Array[IngredientData] = []
var _by_id: Dictionary = {}


func _ready() -> void:
	_load_directory(INGREDIENTS_DIR)
	_ingredients.sort_custom(_sort_ingredients)
	if _ingredients.is_empty():
		push_error("GameData: nenhum IngredientData encontrado em %s" % INGREDIENTS_DIR)


func _load_directory(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		push_error("GameData: não foi possível abrir %s" % path)
		return
	dir.list_dir_begin()
	var file_name := dir.get_next()
	while file_name != "":
		if not dir.current_is_dir():
			# Em builds exportados os recursos aparecem como "*.tres.remap".
			var clean_name := file_name.trim_suffix(".remap")
			if clean_name.ends_with(".tres") or clean_name.ends_with(".res"):
				var res: Resource = load(path + clean_name)
				if res is IngredientData:
					register(res as IngredientData)
		file_name = dir.get_next()
	dir.list_dir_end()


func _sort_ingredients(a: IngredientData, b: IngredientData) -> bool:
	if a.category != b.category:
		return a.category < b.category
	if a.unlock_reputation != b.unlock_reputation:
		return a.unlock_reputation < b.unlock_reputation
	return a.sort_order < b.sort_order


## Registra um ingrediente (também pode ser chamado por código, ex.: DLC/eventos).
func register(data: IngredientData) -> void:
	if data.id == &"":
		push_warning("GameData: ingrediente '%s' sem id, ignorado." % data.resource_path)
		return
	if _by_id.has(data.id):
		push_warning("GameData: id duplicado '%s'." % data.id)
		return
	_by_id[data.id] = data
	_ingredients.append(data)


func get_ingredient(ingredient_id: StringName) -> IngredientData:
	return _by_id.get(ingredient_id) as IngredientData


func get_by_category(category: IngredientData.Category, only_unlocked: bool = false) -> Array[IngredientData]:
	var result: Array[IngredientData] = []
	for data: IngredientData in _ingredients:
		if data.category == category and (not only_unlocked or is_unlocked(data)):
			result.append(data)
	return result


func is_unlocked(data: IngredientData) -> bool:
	return GameState.reputation >= data.unlock_reputation


## Ingredientes desbloqueados ao passar de old_rep para new_rep.
func get_unlocked_between(old_rep: int, new_rep: int) -> Array[IngredientData]:
	var result: Array[IngredientData] = []
	for data: IngredientData in _ingredients:
		if data.unlock_reputation > old_rep and data.unlock_reputation <= new_rep:
			result.append(data)
	return result
