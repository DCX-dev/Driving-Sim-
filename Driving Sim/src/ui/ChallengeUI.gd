extends Control

# ChallengeUI.gd
# Manages Job Selection (Dynamic List), Lives, and Results

@export var panel_selection: Control
@export var panel_lives: Control
@export var panel_result: Control

@export var lives_label: Label
@export var result_label: Label
@export var result_button: Button
@export var tab_container: TabContainer

# Dynamic Containers
var jobs_container: VBoxContainer
var challenges_container: VBoxContainer

var current_lives: int = 3
var is_active_challenge: bool = false

signal challenge_selected(type)

# Job Definitions
var all_jobs = [
	{"id": "taxi_rookie", "name": "Rookie Taxi", "type": "taxi", "reward": 100, "cost": 0, "desc": "Short fare"},
	{"id": "pizza_delivery", "name": "Pizza Delivery", "type": "delivery", "reward": 150, "cost": 0, "desc": "Deliver hot pizza"},
	{"id": "police_patrol", "name": "Police Patrol", "type": "chase", "reward": 200, "cost": 500, "desc": "Patrol the streets"},
	{"id": "mail_carrier", "name": "Mail Carrier", "type": "delivery", "reward": 120, "cost": 0, "desc": "Deliver mail"},
	{"id": "taxi_pro", "name": "Pro Taxi", "type": "taxi", "reward": 250, "cost": 1000, "desc": "Longer fare"},
	{"id": "ambulance", "name": "Ambulance Rush", "type": "delivery", "reward": 300, "cost": 1500, "desc": "Rush patient to hospital"},
	{"id": "firefighter", "name": "Fire Response", "type": "delivery", "reward": 350, "cost": 1500, "desc": "Get to the fire fast"},
	{"id": "bank_truck", "name": "Bank Truck", "type": "delivery", "reward": 500, "cost": 2000, "desc": "Secure transport"},
	{"id": "swat_driver", "name": "SWAT Driver", "type": "chase", "reward": 600, "cost": 2500, "desc": "High risk patrol"},
	{"id": "vip_limo", "name": "VIP Limo", "type": "taxi", "reward": 800, "cost": 3000, "desc": "Transport VIP"},
	{"id": "trucker", "name": "Long Haul Trucker", "type": "delivery", "reward": 400, "cost": 1000, "desc": "Heavy cargo"},
	{"id": "bus_driver", "name": "City Bus", "type": "taxi", "reward": 300, "cost": 1000, "desc": "Bus route"},
	{"id": "street_racer", "name": "Street Racer", "type": "race", "reward": 1000, "cost": 5000, "desc": "Illegal race"},
	{"id": "rally_driver", "name": "Rally Driver", "type": "race", "reward": 1200, "cost": 5000, "desc": "Dirt track race"},
	{"id": "fbi_agent", "name": "FBI Agent", "type": "chase", "reward": 700, "cost": 4000, "desc": "Undercover work"},
	{"id": "secret_service", "name": "Secret Service", "type": "taxi", "reward": 1500, "cost": 8000, "desc": "Protect the President"},
	{"id": "getaway_driver", "name": "Getaway Driver", "type": "chase", "reward": 2000, "cost": 10000, "desc": "Escape the cops"},
	{"id": "ice_cream", "name": "Ice Cream Man", "type": "ice_cream", "reward": 200, "cost": 500, "desc": "Sell ice cream"},
	{"id": "garbage_man", "name": "Garbage Collector", "type": "garbage_man", "reward": 250, "cost": 500, "desc": "Clean the city"},
	{"id": "tow_truck", "name": "Tow Truck", "type": "delivery", "reward": 350, "cost": 1000, "desc": "Tow broken cars"},
	{"id": "construction", "name": "Construction", "type": "delivery", "reward": 400, "cost": 1500, "desc": "Haul materials"},
	{"id": "paperboy", "name": "Paperboy", "type": "delivery", "reward": 80, "cost": 0, "desc": "Morning route"},
	{"id": "milkman", "name": "Milkman", "type": "delivery", "reward": 100, "cost": 0, "desc": "Fresh milk"},
	{"id": "presidents_driver", "name": "President's Driver", "type": "taxi", "reward": 5000, "cost": 20000, "desc": "Top secret transport"},
	{"id": "alien_hunter", "name": "Alien Hunter", "type": "scavenger", "reward": 3000, "cost": 15000, "desc": "Find alien tech"}
]

var challenges = [
	{"id": "scavenger_easy", "name": "Scavenger Hunt", "type": "scavenger", "reward": 500, "cost": 2000, "desc": "Find 10 items"},
	{"id": "scavenger_hard", "name": "Mega Scavenger", "type": "scavenger", "reward": 2000, "cost": 5000, "desc": "Find 25 items"},
	{"id": "coin_collector", "name": "Coin Collector", "type": "scavenger", "reward": 1000, "cost": 3000, "desc": "Collect gold coins"},
	{"id": "time_attack", "name": "Time Attack", "type": "race", "reward": 1500, "cost": 4000, "desc": "Race against time"}
]

func _ready():
	visible = true 
	if panel_selection: panel_selection.visible = false
	if panel_lives: panel_lives.visible = false
	if panel_result: panel_result.visible = false
	
	if tab_container:
		jobs_container = tab_container.get_node("JOBS/ScrollContainer/VBoxContainer")
		challenges_container = tab_container.get_node("CHALLENGES/ScrollContainer/VBoxContainer")
		
	GameManager.connect("jailed", _on_mission_fail) 
	
func open_menu():
	if is_active_challenge:
		return
	
	visible = true
	if panel_selection:
		panel_selection.visible = true
		panel_selection.move_to_front()
		_populate_lists()

func _populate_lists():
	# Clear existing
	for child in jobs_container.get_children(): child.queue_free()
	for child in challenges_container.get_children(): child.queue_free()
	
	# Populate All Jobs
	for job in all_jobs:
		_create_button(jobs_container, job)
		
	# Populate Challenges
	for chal in challenges:
		_create_button(challenges_container, chal)

func _create_button(parent, data):
	var btn = Button.new()
	btn.text = data["name"] + " - $" + str(data["reward"])
	btn.custom_minimum_size = Vector2(0, 50)
	
	if GameManager.money >= data.get("cost", 0):
		btn.disabled = false
	else:
		btn.disabled = true
		btn.text += " (LOCKED: $" + str(data["cost"]) + ")"
		
	btn.pressed.connect(_on_job_button_pressed.bind(data))
	parent.add_child(btn)

func _on_job_button_pressed(data):
	start_challenge(data["type"], data)

func start_challenge(job_type, _data):
	if panel_selection:
		panel_selection.visible = false
	
	GameManager.pending_challenge_type = job_type
	emit_signal("challenge_selected", job_type) 

func _on_close_button_pressed():
	if panel_selection:
		panel_selection.visible = false

func fail_life():
	current_lives -= 1
	update_lives_ui()
	if current_lives > 0:
		show_result_panel("You Lost a Life!", "Try Again")
	else:
		show_result_panel("You Failed completely!", "Return to Title")

func win_challenge():
	is_active_challenge = false
	if panel_lives: panel_lives.visible = false
	show_result_panel("You Won!", "Collect Reward")

func show_result_panel(text, button_text):
	if panel_result:
		panel_result.visible = true
		if result_label: result_label.text = text
		if result_button: result_button.text = button_text

func _on_result_button_pressed():
	if panel_result: panel_result.visible = false
	if current_lives <= 0:
		get_tree().change_scene_to_file("res://src/ui/MainMenu.tscn")
	elif is_active_challenge:
		pass
	else:
		pass

func update_lives_ui():
	if lives_label:
		lives_label.text = "Lives: %d" % current_lives

func _on_mission_fail(_duration):
	if is_active_challenge:
		fail_life()
