class_name EvaluationSystem
extends RefCounted
## Compara o bolo montado com a comanda e calcula nota, estrelas e recompensas.
## Também é usado em tempo real para mostrar o checklist da comanda.
##
## Pesos (somam 100):
##   Quantidade de camadas 15 | Sabores 25 | Cobertura 25 | Decorações 35
##   Decoração proibida: -15 cada. Decorações extras não penalizam: viram bônus de moedas.

const WEIGHT_LAYER_COUNT := 15.0
const WEIGHT_FLAVORS := 25.0
const WEIGHT_TOPPING := 25.0
const WEIGHT_DECORATIONS := 35.0
const FORBIDDEN_PENALTY := 15.0
## Crédito parcial por colocar uma cobertura diferente da pedida.
const WRONG_TOPPING_CREDIT := 0.2
## Crédito quando a cobertura é livre mas o bolo ficou sem cobertura.
const NO_TOPPING_FREE_CREDIT := 0.6
const MAX_CREATIVITY_BONUS := 8
const PERFECT_TIP := 10

const COMMENTS := {
	5: ["PERFEITO! Exatamente como eu sonhei!", "Uau! Vou voltar sempre!", "Obra de arte! Toma uma gorjeta!"],
	4: ["Muito bom! Quase perfeito.", "Adorei, só um detalhe ficou diferente.", "Que capricho! Gostei muito."],
	3: ["Está bom, mas não é bem o que pedi.", "Hmm, dá pro gasto.", "Bonito, mas faltaram umas coisas."],
	2: ["Isso não parece muito com meu pedido...", "Esperava mais, sinceramente.", "Bom... pelo menos é um bolo."],
	1: ["Isso não é o que eu pedi!", "Hã? Você leu a comanda?", "Vou dar outra chance outro dia..."],
}


class Result:
	extends RefCounted
	var score: int = 0              ## 0..100
	var stars: int = 1              ## 1..5
	var coins: int = 0
	var reputation_delta: int = 0
	var extra_decorations: int = 0
	var tip: int = 0
	var comment: String = ""
	## Cada item: { "text": String, "done": bool, "progress": String, "forbidden": bool }
	var checks: Array[Dictionary] = []


static func evaluate(order: OrderData, cake: CakeBuilder) -> Result:
	var result := Result.new()
	if order == null or cake == null:
		return result

	var points := 0.0
	var have_layers := cake.get_layer_counts()
	var have_total := cake.layers.size()
	var need_total := order.layers.size()

	# 1) Quantidade de camadas.
	var diff := absi(have_total - need_total)
	points += maxf(0.0, WEIGHT_LAYER_COUNT * (1.0 - diff / 3.0))
	result.checks.append(_check("%d camada(s) no total" % need_total, diff == 0, "%d/%d" % [have_total, need_total]))

	# 2) Sabores (crédito proporcional às camadas corretas).
	var matched := 0
	for req: Dictionary in order.get_layer_requirements():
		var data: IngredientData = req["data"]
		var need: int = req["count"]
		var have: int = have_layers.get(data.id, 0)
		matched += mini(need, have)
		result.checks.append(_check("%dx massa %s" % [need, data.display_name], have >= need, "%d/%d" % [mini(have, need), need]))
	if need_total > 0:
		points += WEIGHT_FLAVORS * float(matched) / float(need_total)

	# 3) Cobertura.
	if order.topping != null:
		var ok := cake.topping != null and cake.topping.id == order.topping.id
		if ok:
			points += WEIGHT_TOPPING
		elif cake.topping != null:
			points += WEIGHT_TOPPING * WRONG_TOPPING_CREDIT
		result.checks.append(_check("Cobertura de %s" % order.topping.display_name, ok, ""))
	else:
		points += WEIGHT_TOPPING if cake.topping != null else WEIGHT_TOPPING * NO_TOPPING_FREE_CREDIT
		result.checks.append(_check("Cobertura à sua escolha", cake.topping != null, ""))

	# 4) Decorações mínimas.
	var deco_counts := cake.get_decoration_counts()
	var required_ids: Dictionary = {}
	var valid_reqs: Array[DecorationRequirement] = []
	for req: DecorationRequirement in order.decorations:
		if req != null and req.decoration != null:
			valid_reqs.append(req)
	if valid_reqs.is_empty():
		points += WEIGHT_DECORATIONS
	else:
		var weight_each := WEIGHT_DECORATIONS / valid_reqs.size()
		for req: DecorationRequirement in valid_reqs:
			var have: int = deco_counts.get(req.decoration.id, 0)
			required_ids[req.decoration.id] = req.min_count
			points += weight_each * minf(1.0, float(have) / float(maxi(1, req.min_count)))
			result.checks.append(_check("Pelo menos %d %s" % [req.min_count, req.decoration.display_name],
					have >= req.min_count, "%d/%d" % [mini(have, req.min_count), req.min_count]))

	# 5) Decorações proibidas.
	var forbidden_ids: Dictionary = {}
	for forbidden: IngredientData in order.forbidden:
		if forbidden == null:
			continue
		forbidden_ids[forbidden.id] = true
		var have: int = deco_counts.get(forbidden.id, 0)
		if have > 0:
			points -= FORBIDDEN_PENALTY
		var check := _check("SEM %s" % forbidden.display_name, have == 0, "")
		check["forbidden"] = true
		result.checks.append(check)

	# Criatividade: decorações extras (não proibidas) rendem bônus, nunca penalidade.
	for deco_id: Variant in deco_counts:
		if forbidden_ids.has(deco_id):
			continue
		var extra: int = int(deco_counts[deco_id]) - int(required_ids.get(deco_id, 0))
		if extra > 0:
			result.extra_decorations += extra

	if have_total == 0:
		points = 0.0

	result.score = clampi(roundi(points), 0, 100)
	result.stars = score_to_stars(result.score)
	result.tip = PERFECT_TIP if result.stars == 5 else 0
	result.coins = roundi(order.base_reward * (0.25 + 0.75 * result.score / 100.0)) \
			+ mini(result.extra_decorations, MAX_CREATIVITY_BONUS) + result.tip
	result.reputation_delta = stars_to_reputation(result.stars)
	var options: Array = COMMENTS[result.stars]
	result.comment = options[randi() % options.size()]
	return result


static func score_to_stars(score: int) -> int:
	if score >= 90:
		return 5
	if score >= 70:
		return 4
	if score >= 50:
		return 3
	if score >= 30:
		return 2
	return 1


static func stars_to_reputation(stars: int) -> int:
	match stars:
		5: return 3
		4: return 2
		3: return 1
		2: return 0
	return -1


static func _check(text: String, done: bool, progress: String) -> Dictionary:
	return {"text": text, "done": done, "progress": progress, "forbidden": false}
