extends Node
## Autoload "GameState": progressão do jogador (moedas, reputação, clientes)
## com save automático em user://.

signal stats_changed

const SAVE_PATH := "user://sugar_rush_save.cfg"
## A cada N clientes atendidos a dificuldade dos pedidos sobe um nível.
const CUSTOMERS_PER_DIFFICULTY := 4
const MAX_DIFFICULTY := 4

var coins: int = 0
var reputation: int = 0
var customers_served: int = 0
var total_stars: int = 0


func _ready() -> void:
	load_game()


func register_delivery(coin_reward: int, reputation_delta: int, stars: int) -> void:
	coins += coin_reward
	reputation = maxi(0, reputation + reputation_delta)
	customers_served += 1
	total_stars += stars
	save_game()
	stats_changed.emit()


func get_average_stars() -> float:
	if customers_served == 0:
		return 0.0
	return float(total_stars) / float(customers_served)


## 0 (fácil) .. MAX_DIFFICULTY (difícil)
func get_difficulty() -> int:
	return clampi(int(float(customers_served) / CUSTOMERS_PER_DIFFICULTY), 0, MAX_DIFFICULTY)


func save_game() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "coins", coins)
	cfg.set_value("progress", "reputation", reputation)
	cfg.set_value("progress", "customers_served", customers_served)
	cfg.set_value("progress", "total_stars", total_stars)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("GameState: falha ao salvar (%s)" % error_string(err))


func load_game() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	coins = int(cfg.get_value("progress", "coins", 0))
	reputation = int(cfg.get_value("progress", "reputation", 0))
	customers_served = int(cfg.get_value("progress", "customers_served", 0))
	total_stars = int(cfg.get_value("progress", "total_stars", 0))
	stats_changed.emit()


func reset_progress() -> void:
	coins = 0
	reputation = 0
	customers_served = 0
	total_stars = 0
	save_game()
	stats_changed.emit()
