extends CanvasLayer

# HUD.gd
# Heads-Up Display for speed, wanted level, and Objectives

@export var speed_label: Label
@export var wanted_label: Label
@export var objective_label: Label
@export var call_911_button: Button
@export var timer_label: Label

# Arrow UI for 3D navigation
@export var navigation_arrow: TextureRect 

var mobile_controls_scene = preload("res://src/ui/MobileControls.tscn")
var mobile_controls_instance

@export var player_vehicle: VehicleBody3D

var target_position: Vector3 = Vector3.ZERO
var has_target: bool = false

func _ready():
	call_911_button.visible = false
	call_911_button.pressed.connect(_on_call_911_pressed)
	
	if objective_label:
		objective_label.text = ""
	
	if timer_label:
		timer_label.visible = false
	
	# Mobile Controls Check
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile") or OS.get_name() in ["Android", "iOS"]:
		mobile_controls_instance = mobile_controls_scene.instantiate()
		add_child(mobile_controls_instance)
		# Position buttons relative to screen corners
		_update_mobile_layout()
		get_tree().root.size_changed.connect(_update_mobile_layout)
	
	# Connect to ChallengeSystem
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if c_sys:
		c_sys.connect("challenge_started", _on_challenge_started)
		c_sys.connect("delivery_started", _on_delivery_started)
		c_sys.connect("challenge_completed", _on_challenge_ended)
		c_sys.connect("challenge_failed", _on_challenge_failed)
		c_sys.connect("ice_cream_sale_made", _on_ice_cream_sale_made)
		c_sys.connect("garbage_count_updated", _on_garbage_collected)
		c_sys.connect("timer_updated", _on_timer_updated)
	else:
		call_deferred("_retry_connect_signals")

func _retry_connect_signals():
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if c_sys:
		c_sys.connect("challenge_started", _on_challenge_started)
		c_sys.connect("delivery_started", _on_delivery_started)
		c_sys.connect("challenge_completed", _on_challenge_ended)
		c_sys.connect("challenge_failed", _on_challenge_failed)
		c_sys.connect("ice_cream_sale_made", _on_ice_cream_sale_made)
		c_sys.connect("garbage_count_updated", _on_garbage_collected)
		c_sys.connect("timer_updated", _on_timer_updated)

func _update_mobile_layout():
	if not mobile_controls_instance: return
	
	var screen_size = get_viewport().get_visible_rect().size
	var ctrl_node = mobile_controls_instance.get_node("Control")
	
	# Gas/Brake (Right Side)
	var gas = ctrl_node.get_node("GasButton")
	var brake = ctrl_node.get_node("BrakeButton")
	gas.position = Vector2(screen_size.x - 180, screen_size.y - 250)
	brake.position = Vector2(screen_size.x - 320, screen_size.y - 180)
	
	# Steering (Left Side)
	var left = ctrl_node.get_node("LeftButton")
	var right = ctrl_node.get_node("RightButton")
	left.position = Vector2(80, screen_size.y - 150)
	right.position = Vector2(250, screen_size.y - 150)

func _process(_delta):
	if player_vehicle:
		var speed_mph = player_vehicle.linear_velocity.length() * 2.237
		speed_label.text = "%d MPH" % int(speed_mph)
		
		var stars = ""
		for i in range(GameManager.wanted_level):
			stars += "★ "
		wanted_label.text = "WANTED: " + stars
		
		_update_navigation_arrow()

func _update_navigation_arrow():
	if not has_target or not navigation_arrow or not player_vehicle:
		if navigation_arrow: navigation_arrow.visible = false
		return
		
	navigation_arrow.visible = true
	var player_pos = player_vehicle.global_position
	var to_target = (target_position - player_pos)
	
	var forward = -player_vehicle.global_transform.basis.z 
	var fwd_2d = Vector2(forward.x, forward.z)
	var target_2d = Vector2(to_target.x, to_target.z)
	
	navigation_arrow.rotation = target_2d.angle() - fwd_2d.angle() + PI/2

func set_target_arrow(pos: Vector3):
	target_position = pos
	has_target = true

func clear_target_arrow():
	has_target = false

func setup(vehicle):
	player_vehicle = vehicle
	if player_vehicle.has_signal("crash_occurred"):
		player_vehicle.connect("crash_occurred", _on_crash_occurred)

func _on_crash_occurred(is_my_fault, _other_name):
	if not is_my_fault:
		call_911_button.visible = true
		await get_tree().create_timer(5.0).timeout
		call_911_button.visible = false

func _on_call_911_pressed():
	call_911_button.visible = false
	GameManager.add_money(200)

# Challenge Signals
func _on_challenge_started(type):
	var challenge_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if objective_label:
		if challenge_sys:
			if challenge_sys.current_challenge_type == challenge_sys.ChallengeType.ICE_CREAM:
				objective_label.text = "Objective: Ice Cream Man (0 sales)"
			elif challenge_sys.current_challenge_type == challenge_sys.ChallengeType.GARBAGE:
				var total = challenge_sys.active_challenge_data.get("total_bags", 20)
				objective_label.text = "Objective: Garbage Collector (0/%d bags)" % total
			else:
				objective_label.text = "Objective: " + type
		else:
			# Fallback if challenge_sys is not available
			objective_label.text = "Objective: " + type
		
		# Show timer if it's a timed challenge
		if timer_label:
			if challenge_sys and challenge_sys.current_challenge_type in [challenge_sys.ChallengeType.ICE_CREAM, challenge_sys.ChallengeType.GARBAGE, challenge_sys.ChallengeType.RACE, challenge_sys.ChallengeType.TIME_TRIAL, challenge_sys.ChallengeType.SCAVENGER_HUNT]:
				timer_label.visible = true
			else:
				timer_label.visible = false

func _on_delivery_started(number):
	# Deprecated signal? Or used for house numbers
	# If we want to support "House #123" delivery, update here
	if objective_label:
		objective_label.text = "DELIVER TO: HOUSE #" + str(number)

func _on_challenge_ended(reward):
	if objective_label:
		objective_label.text = "COMPLETE! +$" + str(reward)
	if timer_label:
		timer_label.visible = false
	await get_tree().create_timer(3.0).timeout
	if objective_label:
		objective_label.text = ""

func _on_challenge_failed():
	if objective_label:
		objective_label.text = "FAILED!"
	if timer_label:
		timer_label.visible = false
	await get_tree().create_timer(3.0).timeout
	if objective_label:
		objective_label.text = ""

func _on_ice_cream_sale_made(sales_count):
	if objective_label:
		var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if c_sys and c_sys.current_challenge_type == c_sys.ChallengeType.ICE_CREAM:
			objective_label.text = "Objective: Ice Cream Man (%d sales)" % sales_count

func _on_garbage_collected(count, total):
	if objective_label:
		var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if c_sys and c_sys.current_challenge_type == c_sys.ChallengeType.GARBAGE:
			objective_label.text = "Objective: Garbage Collector (%d/%d bags)" % [count, total]

func _on_timer_updated(time_remaining):
	if timer_label and timer_label.visible:
		var minutes = int(time_remaining) / 60.0
		var seconds = int(time_remaining) % 60
		if minutes > 0:
			timer_label.text = "Time: %d:%02d" % [minutes, seconds]
		else:
			timer_label.text = "Time: %ds" % seconds
		
		# Flash red when time is low
		if time_remaining < 10.0:
			timer_label.add_theme_color_override("font_color", Color(1, 0, 0, 1))
		else:
			timer_label.add_theme_color_override("font_color", Color(0, 1, 1, 1))
