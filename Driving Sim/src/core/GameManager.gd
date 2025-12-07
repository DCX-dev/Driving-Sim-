extends Node

# GameManager.gd
# Handles global state: Money, Coins, XP, Time, Inventory, Legal Status

signal money_changed(new_amount)
signal currency_changed(money, coins, xp)
signal time_changed(day, hour, minute)
signal car_bought(car_id)
signal jailed(duration)
signal released_from_jail

# Game Economy
var money: int = 500 
var coins: int = 0
var xp: int = 0
var owned_cars: Array = ["starter_car"]
var current_car_id: String = "starter_car"

# Game Time
var game_day: int = 1
var game_hour: int = 8 
var game_minute: float = 0.0
var time_scale: float = 4.0 

# Legal System
var is_in_jail: bool = false
var jail_time_remaining: float = 0.0
var wanted_level: int = 0 

# Challenge State
var pending_challenge_type: String = "" 

# Child Systems
var challenge_system = null

# Car Database
var car_database = {
	"starter_car": {"name": "Hatchback", "cost": 0, "coins_cost": 0, "speed": 100.0, "color": Color.BLUE, "width": 1.6, "length": 3.8, "height": 0.7},
	"sedan": {"name": "Sedan", "cost": 1500, "coins_cost": 10, "speed": 140.0, "color": Color.RED, "width": 1.8, "length": 4.5, "height": 0.8},
	"truck": {"name": "Truck", "cost": 3000, "coins_cost": 25, "speed": 120.0, "color": Color.BROWN, "width": 2.2, "length": 5.5, "height": 1.2},
	"van": {"name": "Van", "cost": 2000, "coins_cost": 15, "speed": 110.0, "color": Color.WHITE, "width": 2.0, "length": 5.0, "height": 1.5},
	"sports": {"name": "Sports Car", "cost": 5000, "coins_cost": 50, "speed": 200.0, "color": Color.YELLOW, "width": 1.7, "length": 4.8, "height": 0.6},
	"luxury": {"name": "Luxury", "cost": 8000, "coins_cost": 80, "speed": 180.0, "color": Color.SILVER, "width": 1.9, "length": 5.2, "height": 0.9},
	"police_interceptor": {"name": "Interceptor", "cost": 10000, "coins_cost": 100, "speed": 220.0, "color": Color.BLUE, "width": 1.8, "length": 4.8, "height": 0.7},
	"super": {"name": "Super Car", "cost": 15000, "coins_cost": 150, "speed": 300.0, "color": Color.BLACK, "width": 1.6, "length": 4.5, "height": 0.5},
	"hyper": {"name": "Hyper Car", "cost": 50000, "coins_cost": 500, "speed": 350.0, "color": Color.PURPLE, "width": 1.5, "length": 4.2, "height": 0.4}
}

const SAVE_PATH = "user://savegame.save"

func _ready():
	load_game()
	# Instantiate ChallengeSystem if it doesn't exist
	if not has_node("ChallengeSystem"):
		var cs_script = load("res://src/core/ChallengeSystem.gd")
		if cs_script:
			challenge_system = cs_script.new()
			challenge_system.name = "ChallengeSystem"
			add_child(challenge_system)
			print("ChallengeSystem initialized.")

func _process(delta):
	_update_time(delta)
	_update_jail_timer(delta)

func _update_time(delta):
	game_minute += delta * 4.0 
	
	if game_minute >= 60:
		game_minute -= 60
		game_hour += 1
	if game_hour >= 24:
		game_hour -= 24
		game_day += 1
	emit_signal("time_changed", game_day, game_hour, int(game_minute))

func _update_jail_timer(delta):
	if is_in_jail:
		jail_time_remaining -= delta
		if jail_time_remaining <= 0:
			release_from_jail()

# Economy Functions
func add_money(amount: int):
	money += amount
	emit_signal("money_changed", money)
	emit_signal("currency_changed", money, coins, xp)
	save_game()

func add_coins(amount: int):
	coins += amount
	emit_signal("currency_changed", money, coins, xp)
	save_game()

func add_xp(amount: int):
	xp += amount
	emit_signal("currency_changed", money, coins, xp)
	save_game()

func get_xp_speed_multiplier() -> float:
	return 1.0 + (float(xp) * 0.001) 

func remove_currency(money_amount: int, coins_amount: int) -> bool:
	if money >= money_amount and coins >= coins_amount:
		money -= money_amount
		coins -= coins_amount
		emit_signal("money_changed", money)
		emit_signal("currency_changed", money, coins, xp)
		save_game()
		return true
	return false

# Keeping legacy support
func remove_money(amount: int) -> bool:
	return remove_currency(amount, 0)

func buy_car(car_id: String) -> bool:
	if car_id in owned_cars:
		return false
	if car_id in car_database:
		var data = car_database[car_id]
		var cost = data["cost"]
		var coin_cost = data.get("coins_cost", 0)
		
		if remove_currency(cost, coin_cost):
			owned_cars.append(car_id)
			emit_signal("car_bought", car_id)
			save_game()
			return true
	return false

func equip_car(car_id: String):
	if car_id in owned_cars:
		current_car_id = car_id
		save_game()

# Legal Functions
func arrest_player(sentence_minutes: float):
	is_in_jail = true
	jail_time_remaining = sentence_minutes
	wanted_level = 0
	emit_signal("jailed", sentence_minutes)

func release_from_jail():
	is_in_jail = false
	jail_time_remaining = 0
	emit_signal("released_from_jail")

func add_wanted_level(amount: int):
	var old_level = wanted_level
	wanted_level = clampi(wanted_level + amount, 0, 5)
	# Check if we reached max wanted level (5) - arrest player!
	if wanted_level >= 5 and old_level < 5:
		print("MAX WANTED LEVEL! You are under arrest!")
		arrest_player(24 * 60.0)  # 24 game hours in jail

func pay_bail(amount: int) -> bool:
	if remove_money(amount):
		release_from_jail()
		return true
	return false

func get_time_string() -> String:
	return "Day %d - %02d:%02d" % [game_day, game_hour, int(game_minute)]

# --- Save/Load System ---
func save_game():
	var save_data = {
		"money": money,
		"coins": coins,
		"xp": xp,
		"owned_cars": owned_cars,
		"current_car_id": current_car_id
	}
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		var json_string = JSON.stringify(save_data)
		file.store_string(json_string)
		file.close()
		print("Game Saved.")

func load_game():
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file found. Starting fresh.")
		return
		
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file:
		var json_string = file.get_as_text()
		var json = JSON.new()
		var parse_result = json.parse(json_string)
		
		if parse_result == OK:
			var data = json.get_data()
			money = data.get("money", 500)
			coins = data.get("coins", 0)
			xp = data.get("xp", 0)
			owned_cars = data.get("owned_cars", ["starter_car"])
			current_car_id = data.get("current_car_id", "starter_car")
			print("Game Loaded.")
		else:
			print("JSON Parse Error: ", json.get_error_message())
