extends Control

# MainMenu.gd
# Handles the Title Screen / Car Shop functionality

@export var car_display_point: Node3D # Where the 3D car model is shown
@export var play_button: Button
@export var buy_button: Button
@export var challenges_button: Button
@export var car_name_label: Label
@export var car_price_label: Label
@export var money_label: Label
@export var coins_label: Label
@export var xp_label: Label

# Challenge UI Reference
var challenge_ui: Control

var current_viewed_car_index: int = 0
var car_list: Array = [] 

func _ready():
	car_list = GameManager.car_database.keys()
	update_display()
	update_stats_ui(GameManager.money, GameManager.coins, GameManager.xp)
	GameManager.connect("currency_changed", update_stats_ui)
	
	# Load Challenge UI
	var c_ui_scene = load("res://src/ui/ChallengeUI.tscn")
	if c_ui_scene:
		challenge_ui = c_ui_scene.instantiate()
		add_child(challenge_ui)
		# Ensure it's hidden by default, but ready to open
		challenge_ui.visible = true # The logic inside ChallengeUI _ready hides the panel
		challenge_ui.connect("challenge_selected", _on_challenge_selected)
		print("MainMenu: Challenge UI Loaded successfully.")
	else:
		print("MainMenu: ERROR - Could not load ChallengeUI.tscn")
	
	if challenges_button:
		# Check if already connected to avoid duplicate connections
		if not challenges_button.pressed.is_connected(_on_challenges_button_pressed):
			challenges_button.pressed.connect(_on_challenges_button_pressed)
			print("MainMenu: Challenges button connected.")

func _on_next_car_pressed():
	current_viewed_car_index = (current_viewed_car_index + 1) % car_list.size()
	update_display()

func _on_prev_car_pressed():
	current_viewed_car_index = (current_viewed_car_index - 1 + car_list.size()) % car_list.size()
	update_display()

func update_display():
	var car_id = car_list[current_viewed_car_index]
	var data = GameManager.car_database[car_id]
	var coin_cost = data.get("coins_cost", 0)
	
	car_name_label.text = data["name"]
	if coin_cost > 0:
		car_price_label.text = "$%d + %d Coins" % [data["cost"], coin_cost]
	else:
		car_price_label.text = "$%d" % data["cost"]
	
	if car_id in GameManager.owned_cars:
		buy_button.visible = false
		play_button.visible = true
	else:
		buy_button.visible = true
		play_button.visible = false
		
		# Check affordability for button style (optional, keep simple for now)
		if GameManager.money >= data["cost"] and GameManager.coins >= coin_cost:
			buy_button.disabled = false
			buy_button.text = "BUY CAR"
		else:
			buy_button.disabled = true
			buy_button.text = "CAN'T AFFORD"
		
	# Update 3D model with unique car design
	if car_display_point:
		if car_display_point.has_method("generate_mesh"):
			car_display_point.car_color = data["color"]
			# Make each car unique with different sizes
			if car_display_point.has("body_width"):
				car_display_point.body_width = data.get("width", 1.8)
			if car_display_point.has("body_length"):
				car_display_point.body_length = data.get("length", 4.2)
			if car_display_point.has("body_height"):
				car_display_point.body_height = data.get("height", 0.8)
			car_display_point.generate_mesh()

func _on_buy_button_pressed():
	var car_id = car_list[current_viewed_car_index]
	if GameManager.buy_car(car_id):
		update_display()
	else:
		print("Not enough money/coins!")

func _on_play_button_pressed():
	_start_game()

func _on_challenges_button_pressed():
	print("MainMenu: Challenges Button Clicked!")
	if challenge_ui:
		challenge_ui.open_menu()
		# Ensure the ChallengeUI control itself is visible (it might be hidden)
		challenge_ui.visible = true
	else:
		print("MainMenu: Challenge UI is null!")

func _on_challenge_selected(type):
	print("Main Menu: Challenge Selected -> ", type)
	GameManager.pending_challenge_type = type
	_start_game()

func _start_game():
	var car_id = car_list[current_viewed_car_index]
	GameManager.equip_car(car_id)
	get_tree().change_scene_to_file("res://src/world/CityScene.tscn")

func update_stats_ui(money, coins, xp):
	money_label.text = "Money: $%d" % money
	coins_label.text = "Coins: %d" % coins
	
	var xp_bonus = (GameManager.get_xp_speed_multiplier() - 1.0) * 100.0
	xp_label.text = "XP: %d (Speed +%.1f%%)" % [xp, xp_bonus]
