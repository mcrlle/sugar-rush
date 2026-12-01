class_name IngredientData
extends Resource
## Dados de um ingrediente: massa, cobertura ou decoração.
##
## Para adicionar um novo ingrediente: no FileSystem, clique com o botão direito em
## res://data/ingredients/ > Novo Recurso > IngredientData, preencha no Inspector e salve.
## O GameData carrega automaticamente todos os .tres dessa pasta.

enum Category { BASE, TOPPING, DECORATION }

## Formato do desenho temporário da decoração (substitua por `icon` quando houver arte final).
enum Shape { BERRY, CANDLE, SPRINKLES, FLOWER, STAR, CHERRY }

## Identificador único (usado na comparação comanda x bolo e no save).
@export var id: StringName = &""
@export var display_name: String = ""
@export var category: Category = Category.BASE
## Cor principal (massa, calda ou corpo da decoração).
@export var color: Color = Color.WHITE
## Cor secundária (recheio, folhas, chama, centro da flor...).
@export var secondary_color: Color = Color(1, 1, 1, 1)
## Usado só por decorações.
@export var shape: Shape = Shape.BERRY
## Multiplicador do tamanho da decoração.
@export_range(0.5, 2.0, 0.05) var size_scale: float = 1.0
## Arte final opcional (ainda não usada pelos placeholders).
@export var icon: Texture2D
## Reputação mínima para desbloquear o ingrediente (progressão).
@export_range(0, 1000) var unlock_reputation: int = 0
## Ordem de exibição na barra inferior.
@export var sort_order: int = 0


func is_decoration() -> bool:
	return category == Category.DECORATION
