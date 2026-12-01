class_name DecorationRequirement
extends Resource
## Requisito de decoração de uma comanda: "pelo menos N unidades de X".

@export var decoration: IngredientData
@export_range(1, 20) var min_count: int = 1
