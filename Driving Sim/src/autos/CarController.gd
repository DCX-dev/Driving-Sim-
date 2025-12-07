extends VehicleBody3D

# CarController.gd
# Controls the player's vehicle physics and Crash Logic

@export var max_engine_force = 10000.0 # Increased from 5000
@export var max_brake_force = 300.0 
@export var max_steering_angle = 0.6 
@export var steering_speed = 3.0 

@export var car_id: String = "starter_car"

signal crash_occurred(is_at_fault, other_car_name)

var upside_down_timer: float = 0.0
const FLIP_THRESHOLD_TIME = 2.0

func _ready():
	sleeping = false
	if GameManager.car_database.has(car_id):
		var stats = GameManager.car_database[car_id]
		var speed_factor = stats["speed"] / 100.0
		
		# Apply XP Speed Boost
		var xp_mult = GameManager.get_xp_speed_multiplier()
		speed_factor *= xp_mult
		
		# Increased base force significantly
		max_engine_force = 8000.0 * speed_factor
		print("Car Init: ", car_id, " Force: ", max_engine_force, " (XP Mult: ", xp_mult, ")")
	
	contact_monitor = true
	max_contacts_reported = 3
	connect("body_entered", _on_body_entered)
	
	# Reduce friction for better speed
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.5

func _physics_process(delta):
	if Input.is_action_just_pressed("ui_cancel"): 
		get_tree().change_scene_to_file("res://src/ui/MainMenu.tscn")
		return

	# Disable car input if Player is walking (checked via group or GameManager state)
	# For now, simplistic check: if HUD says "walking", disable. 
	# Better: "PlayerController" existence check? 
	# Let's handle input disabling from CityGenerator when switching.
	
	var steer_val = Input.get_axis("steer_right", "steer_left")
	var throttle_val = Input.get_action_strength("accelerate") 
	var brake_val = Input.get_action_strength("brake") 
	
	steering = move_toward(steering, steer_val * max_steering_angle, steering_speed * delta)
	var forward_speed = linear_velocity.dot(global_transform.basis.z)
	
	if throttle_val > 0:
		engine_force = -throttle_val * max_engine_force
		brake = 0.0
	elif brake_val > 0:
		if forward_speed < -1.0: 
			engine_force = 0.0
			brake = brake_val * max_brake_force
		elif forward_speed > 1.0: 
			engine_force = brake_val * max_engine_force * 0.5
			brake = 0.0
		else:
			engine_force = brake_val * max_engine_force * 0.5
			brake = 0.0
	else:
		engine_force = 0.0
		brake = 0.0 # Removed auto-brake to coast better

	check_orientation(delta)
	
	if Input.is_action_just_pressed("sos_reset"):
		reset_car_orientation()

func check_orientation(delta):
	if global_transform.basis.y.dot(Vector3.UP) < 0.5:
		upside_down_timer += delta
		if upside_down_timer > FLIP_THRESHOLD_TIME:
			pass 
	else:
		upside_down_timer = 0.0

func reset_car_orientation():
	global_transform.origin += Vector3(0, 2, 0)
	var current_rot = global_rotation
	global_rotation = Vector3(0, current_rot.y, 0) 
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false

func _on_body_entered(body):
	if body is VehicleBody3D and body != self:
		var relative_velocity = (linear_velocity - body.linear_velocity).length()
		if relative_velocity > 5.0:
			var my_speed = linear_velocity.length()
			var their_speed = body.linear_velocity.length()
			
			if my_speed > their_speed + 2.0:
				print("CRASH! Your fault!")
				GameManager.add_wanted_level(1)
				emit_signal("crash_occurred", true, "Traffic Car")
			else:
				print("CRASH! Their fault!")
				emit_signal("crash_occurred", false, "Traffic Car")
	elif body is RigidBody3D:
		# Check if it's a pedestrian
		if body.is_in_group("Pedestrians") or (body.get_parent() and body.get_parent().is_in_group("Pedestrians")):
			var my_speed = linear_velocity.length()
			if my_speed > 3.0:  # Only if moving fast enough
				print("HIT PEDESTRIAN! Wanted level increased!")
				GameManager.add_wanted_level(1)
				# Make pedestrian ragdoll instead of disappearing
				_make_pedestrian_ragdoll(body)

func apply_visuals(color: Color):
	var mesh_instance = find_child("Visuals")
	if mesh_instance and mesh_instance.has_method("generate_mesh"):
		mesh_instance.car_color = color
		mesh_instance.generate_mesh()

func _make_pedestrian_ragdoll(ped: RigidBody3D):
	# Remove walking behavior and make them ragdoll
	if ped.has_meta("walking"):
		ped.remove_meta("walking")
	# Remove axis locks to allow free rotation
	ped.axis_lock_angular_x = false
	ped.axis_lock_angular_z = false
	ped.lock_rotation = false
	# Apply force to make them flop
	var hit_force = linear_velocity.normalized() * 10.0
	hit_force.y = 5.0  # Add upward force
	ped.apply_central_impulse(hit_force)
	ped.apply_torque_impulse(Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5)))
	# Remove from pedestrians group so they don't walk anymore
	ped.remove_from_group("Pedestrians")
	ped.add_to_group("RagdollPedestrians")
