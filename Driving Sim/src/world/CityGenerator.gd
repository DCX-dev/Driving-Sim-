extends Node3D

# CityGenerator.gd
# Automatically builds different environments (City, Track, Neighborhood)

@export var map_size: int = 12 
@export var block_size: float = 40.0
@export var road_width: float = 14.0
@export var building_height_min: float = 15.0
@export var building_height_max: float = 70.0

var player_scene = preload("res://src/autos/Car.tscn")
var player_foot_scene = preload("res://src/world/Player.tscn") 
var traffic_car_scene = preload("res://src/world/TrafficCar.tscn")
var hud_scene = preload("res://src/ui/HUD.tscn")

var ped_mesh = CapsuleMesh.new()
var ped_mat = StandardMaterial3D.new()

# Mode Management
enum GenMode { CITY, NEIGHBORHOOD, TRACK }
var current_mode = GenMode.CITY

# Delivery Data
var house_locations = [] 
var current_delivery_arrow: Node3D

# Taxi Data
var taxi_target_arrow: Node3D
var building_locations = [] 
var building_names = [
	"Grand Hotel", "City Bank", "Joe's Pizza", "Cinema Plex", "Central Hospital",
	"Police Dept", "Shopping Mall", "Business Tower", "Fitness Gym", "Burger Joint",
	"Coffee Shop", "Tech Store", "Library", "Museum", "Night Club", "Gas Station"
]

var active_car: Node3D = null
var active_player_foot: CharacterBody3D = null

# Ice Cream Data
var ice_cream_customers = []

func _ready():
	ped_mesh.radius = 0.4
	ped_mesh.height = 1.8
	ped_mat.albedo_color = Color(0.8, 0.6, 0.4)
	
	var job_type = GameManager.pending_challenge_type
	
	if job_type == "race" or job_type == "time_trial" or job_type == "street_racer" or job_type == "rally_driver":
		current_mode = GenMode.TRACK
	elif job_type == "ice_cream":
		current_mode = GenMode.CITY
	elif job_type == "garbage_man":
		current_mode = GenMode.CITY
	elif job_type == "taxi" or job_type == "vip_limo" or job_type == "bus_driver" or job_type == "secret_service" or job_type == "presidents_driver":
		current_mode = GenMode.CITY
	elif job_type == "scavenger" or job_type == "coin_collector" or job_type == "alien_hunter":
		current_mode = GenMode.CITY
	elif job_type == "delivery" or job_type == "pizza_delivery" or job_type == "mail_carrier" or job_type == "ambulance" or job_type == "firefighter" or job_type == "bank_truck" or job_type == "trucker" or job_type == "tow_truck" or job_type == "construction" or job_type == "paperboy" or job_type == "milkman":
		current_mode = GenMode.CITY
	else:
		current_mode = GenMode.CITY

	if current_mode == GenMode.TRACK:
		generate_race_track()
		spawn_player(Vector3(0, 3, 0)) 
	elif current_mode == GenMode.NEIGHBORHOOD:
		generate_neighborhood()
		generate_traffic()
		spawn_player(Vector3(20, 2, 20)) 
	else:
		generate_city()
		generate_traffic()
		generate_pedestrians()
		spawn_player(Vector3(0, 3, 0))
	
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if c_sys:
		c_sys.connect("challenge_completed", _on_job_completed)
		c_sys.connect("taxi_mission_updated", _on_taxi_mission_updated)
	
	call_deferred("_handle_challenge_start")

func _process(delta):
	# Check for Taxi pickup if in Taxi mode
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if not c_sys: return
	
	if c_sys.current_challenge_type == c_sys.ChallengeType.TAXI:
		if c_sys.active_challenge_data.has("state") and c_sys.active_challenge_data["state"] == "pickup":
			_check_taxi_pickup_proximity(c_sys)
	elif c_sys.current_challenge_type == c_sys.ChallengeType.DELIVERY:
		# Check distance to generic delivery target if it uses distance check instead of area (optional)
		pass
	elif c_sys.current_challenge_type == c_sys.ChallengeType.ICE_CREAM:
		_process_ice_cream_logic(delta)
	
	# Update pedestrian walking animations
	_update_pedestrian_walking(delta)
	
	# Check for car entry/exit with shift key
	if Input.is_action_just_pressed("ui_accept"):  # Shift key
		_toggle_vehicle_entry()

func _update_pedestrian_walking(delta):
	var pedestrians = get_tree().get_nodes_in_group("Pedestrians")
	for ped in pedestrians:
		if not is_instance_valid(ped): continue
		if not ped.has_meta("walking") or not ped.get_meta("walking"): continue
		
		var target = ped.get_meta("walk_target", ped.position)
		var walk_speed = ped.get_meta("walk_speed", 3.0)
		
		var direction = (target - ped.global_position)
		direction.y = 0  # Keep on ground
		var distance = direction.length()
		
		if distance < 2.0:
			# Reached target, pick new random target
			var new_target = ped.global_position + Vector3(randf_range(-30, 30), 0, randf_range(-30, 30))
			ped.set_meta("walk_target", new_target)
		else:
			# Walk towards target
			direction = direction.normalized()
			var velocity = direction * walk_speed
			velocity.y = ped.linear_velocity.y  # Preserve vertical velocity
			ped.linear_velocity = velocity
			
			# Make pedestrian look in walking direction
			if direction.length() > 0.1:
				var look_pos = ped.global_position + direction
				look_pos.y = ped.global_position.y
				ped.look_at(look_pos, Vector3.UP)

func spawn_player(pos: Vector3):
	active_car = player_scene.instantiate()
	active_car.position = pos
	if active_car.has_method("apply_visuals"):
		var car_data = GameManager.car_database.get(GameManager.current_car_id, GameManager.car_database["starter_car"])
		active_car.apply_visuals(car_data["color"])
	add_child(active_car)
	active_car.add_to_group("PlayerVehicles")
	
	# Setup HUD
	var hud = hud_scene.instantiate()
	add_child(hud)
	if hud.has_method("setup"):
		hud.setup(active_car)
	
	# Set camera
	var car_cam = active_car.find_child("Camera3D", true, false)
	if car_cam:
		car_cam.current = true

func generate_city():
	_clear_scene()
	building_locations.clear()
	
	var root = _create_root()
	var mat_grass = _create_material(Color(0.15, 0.4, 0.15))
	var mat_road = _create_material(Color(0.2, 0.2, 0.2))
	
	var ground = CSGBox3D.new()
	ground.size = Vector3(map_size * block_size + 200, 1, map_size * block_size + 200)
	ground.position = Vector3(0, -0.5, 0)
	ground.material = mat_grass
	root.add_child(ground)
	
	for x in range(map_size):
		for z in range(map_size):
			var center_x = (x - map_size/2.0) * block_size
			var center_z = (z - map_size/2.0) * block_size
			
			var road = CSGBox3D.new()
			road.size = Vector3(block_size, 0.05, block_size)
			road.position = Vector3(center_x, 0.025, center_z)
			road.material = mat_road
			root.add_child(road)
			
			if randf() < 0.3:
				var line = CSGBox3D.new()
				line.size = Vector3(0.5, 0.06, block_size * 0.8)
				line.position = Vector3(center_x, 0.03, center_z)
				line.material = _create_material(Color.YELLOW)
				root.add_child(line)
			
			if abs(x - map_size/2.0) < 1 and abs(z - map_size/2.0) < 1:
				continue
			
			if randf() < 0.7:
				_create_building(root, center_x, center_z)

func generate_traffic():
	# Spawn traffic cars on paths
	pass  # Implement if needed

func generate_pedestrians():
	if current_mode != GenMode.CITY:
		return
	print("Spawning Improved Pedestrians...")
	for i in range(50):
		var ped = RigidBody3D.new()
		ped.axis_lock_angular_x = true
		ped.axis_lock_angular_z = true 
		ped.add_to_group("Pedestrians") 
		
		var col = CollisionShape3D.new()
		col.shape = CapsuleShape3D.new()
		col.shape.height = 1.8
		col.shape.radius = 0.3
		ped.add_child(col)
		var body_root = Node3D.new()
		ped.add_child(body_root)
		var torso = _create_box_mesh(Vector3(0.5, 0.7, 0.25), _create_material(Color(randf(), randf(), randf())))
		torso.position = Vector3(0, 0.3, 0)
		body_root.add_child(torso)
		var legs = _create_box_mesh(Vector3(0.5, 0.8, 0.25), _create_material(Color(0.2, 0.2, 0.3)))
		legs.position = Vector3(0, -0.45, 0)
		body_root.add_child(legs)
		var head = _create_box_mesh(Vector3(0.3, 0.3, 0.3), _create_material(Color(0.8, 0.6, 0.4)))
		head.position = Vector3(0, 0.8, 0)
		body_root.add_child(head)
		var arm_l = _create_box_mesh(Vector3(0.15, 0.6, 0.15), _create_material(Color(0.8, 0.6, 0.4)))
		arm_l.position = Vector3(-0.35, 0.3, 0)
		body_root.add_child(arm_l)
		var arm_r = _create_box_mesh(Vector3(0.15, 0.6, 0.15), _create_material(Color(0.8, 0.6, 0.4)))
		arm_r.position = Vector3(0.35, 0.3, 0)
		body_root.add_child(arm_r)
		var rx = randf_range(-200, 200)
		var rz = randf_range(-200, 200)
		ped.position = Vector3(rx, 2.0, rz)
		
		# Add walking behavior
		ped.set_meta("walk_target", Vector3(rx + randf_range(-50, 50), 2.0, rz + randf_range(-50, 50)))
		ped.set_meta("walk_speed", randf_range(2.0, 4.0))
		ped.set_meta("walking", true)
		
		add_child(ped)

func generate_race_track():
	_clear_scene()
	var root = _create_root()
	var path = Path3D.new()
	path.name = "TrackPath"
	var curve = Curve3D.new()
	curve.add_point(Vector3(0, 0, 0))
	curve.add_point(Vector3(0, 0, -200), Vector3(0,0,50), Vector3(0,0,-50))
	curve.add_point(Vector3(100, 0, -300))
	curve.add_point(Vector3(200, 0, -200))
	curve.add_point(Vector3(200, 0, 0))
	curve.add_point(Vector3(0, 0, 0))
	path.curve = curve
	root.add_child(path)
	var track = CSGPolygon3D.new()
	track.mode = CSGPolygon3D.MODE_PATH
	track.path_node = ^"../TrackPath" 
	track.path_interval = 1.0
	track.path_rotation = CSGPolygon3D.PATH_ROTATION_PATH_FOLLOW
	track.polygon = PackedVector2Array([Vector2(-10, 0), Vector2(-10, 0.5), Vector2(10, 0.5), Vector2(10, 0)])
	track.material = _create_material(Color(0.2, 0.2, 0.2))
	root.add_child(track)

func generate_neighborhood():
	_clear_scene()
	var root = _create_root()
	var ground = CSGBox3D.new()
	ground.size = Vector3(800, 1, 800) 
	ground.position = Vector3(0, -0.5, 0)
	ground.material = _create_material(Color(0.2, 0.6, 0.2))
	root.add_child(ground)
	house_locations.clear()
	var n_size = 12 
	var n_block = 60.0 
	var offset = -(n_size * n_block)/2
	for x in range(n_size):
		for z in range(n_size):
			var cx = offset + x * n_block
			var cz = offset + z * n_block
			var road = CSGBox3D.new()
			road.size = Vector3(n_block, 0.02, 10)
			road.position = Vector3(cx, 0.01, cz + n_block/2 - 5)
			road.material = _create_material(Color(0.3, 0.3, 0.3))
			root.add_child(road)
			var road2 = CSGBox3D.new()
			road2.size = Vector3(10, 0.02, n_block)
			road2.position = Vector3(cx + n_block/2 - 5, 0.01, cz)
			road2.material = _create_material(Color(0.3, 0.3, 0.3))
			root.add_child(road2)
			if randf() < 0.6: 
				var house_num = x * 100 + z
				_create_house(root, cx, cz, house_num)

func _create_house(parent, x, z, number):
	var house = CSGBox3D.new()
	house.size = Vector3(10, 6, 10)
	house.position = Vector3(x, 3, z)
	house.material = _create_material(Color.BEIGE)
	parent.add_child(house)
	var label = Label3D.new()
	label.text = str(number)
	label.font_size = 48
	label.position = Vector3(x, 5, z + 6)
	parent.add_child(label)
	house_locations.append({"pos": Vector3(x, 0, z), "number": number})

func _create_building(parent, x, z):
	var width = randf_range(block_size - road_width - 5, block_size - road_width - 2)
	var sidewalk = CSGBox3D.new()
	sidewalk.size = Vector3(block_size - road_width, 0.4, block_size - road_width)
	sidewalk.position = Vector3(x, 0.2, z)
	sidewalk.material = _create_material(Color(0.6, 0.6, 0.6))
	parent.add_child(sidewalk)
	var height = randf_range(building_height_min, building_height_max)
	var building = CSGBox3D.new()
	building.size = Vector3(width, height, width)
	building.position = Vector3(x, 0.2 + (height / 2.0), z)
	var col = Color(randf(), randf(), randf()).lerp(Color.WHITE, 0.3)
	building.material = _create_material(col)
	parent.add_child(building)
	
	# Add building to locations for taxi/delivery
	if building_locations.size() < building_names.size():
		var name_idx = building_locations.size()
		building_locations.append({"pos": Vector3(x, 0, z), "name": building_names[name_idx]})

func _toggle_vehicle_entry():
	if active_player_foot:
		# Player is on foot - check if near a car to enter
		if active_car:
			var dist = active_player_foot.global_position.distance_to(active_car.global_position)
			if dist < 5.0:
				_enter_car()
		# Also check for any nearby cars
		var cars = get_tree().get_nodes_in_group("PlayerVehicles")
		if cars.size() == 0:
			cars = [active_car] if active_car else []
		for car in cars:
			if car and is_instance_valid(car):
				var dist = active_player_foot.global_position.distance_to(car.global_position)
				if dist < 5.0:
					active_car = car
					_enter_car()
					break
	elif active_car:
		# Player is in car - exit
		_exit_car()

func _exit_car():
	if not active_car: return
	
	active_car.set_physics_process(false)
	var car_cam = active_car.find_child("Camera3D", true, false)
	if car_cam: car_cam.current = false
	
	active_player_foot = player_foot_scene.instantiate()
	# Spawn player next to car door
	var exit_offset = active_car.global_transform.basis.x * -2.0
	active_player_foot.position = active_car.global_position + exit_offset + Vector3(0, 1, 0)
	add_child(active_player_foot)
	
	# Set up third person camera
	var p_cam = active_player_foot.get_node("Camera3D")
	if p_cam:
		p_cam.current = true
		# Make it third person by moving camera back
		p_cam.position = Vector3(0, 1.5, 3.0)  # Behind and above player
	
	var hud = get_node_or_null("HUD")
	if hud: 
		hud.player_vehicle = null

func _enter_car():
	if not active_car or not active_player_foot: return
	
	active_player_foot.queue_free()
	active_player_foot = null
	
	active_car.set_physics_process(true)
	var car_cam = active_car.find_child("Camera3D", true, false)
	if car_cam: car_cam.current = true
	
	var hud = get_node_or_null("HUD")
	if hud: hud.setup(active_car)

func _process_ice_cream_logic(_delta):
	if not active_car: return
	
	var challenge_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if not challenge_sys: return
	
	# Customers walk towards the truck (even if it's moving, but faster if stopped)
	var car_speed = active_car.linear_velocity.length()
	var is_stopped = car_speed < 2.0
	
	for cust in ice_cream_customers:
		if not is_instance_valid(cust): continue
		
		var dist = cust.global_position.distance_to(active_car.global_position)
		
		if dist > 3.0:
			# Walk towards car (from any distance, but only if car is stopped or moving slowly)
			if is_stopped or dist < 50.0:
				var dir = (active_car.global_position - cust.global_position).normalized()
				var walk_speed = 4.0 if is_stopped else 2.0
				cust.linear_velocity = Vector3(dir.x * walk_speed, cust.linear_velocity.y, dir.z * walk_speed)
				
				# Make customer look at car
				var look_pos = active_car.global_position
				look_pos.y = cust.global_position.y
				cust.look_at(look_pos)
		elif dist <= 3.0:
			# Sell! Customer reached the truck
			challenge_sys.ice_cream_sold()
			cust.queue_free() # Despawn customer
			ice_cream_customers.erase(cust)

func _check_taxi_pickup_proximity(c_sys):
	if not active_car: return
	if active_car.linear_velocity.length() > 5.0: return # Too fast
	
	# Find nearest pedestrian
	var pedestrians = get_tree().get_nodes_in_group("Pedestrians")
	for ped in pedestrians:
		if ped.global_position.distance_to(active_car.global_position) < 8.0: 
			# Pick up!
			print("Picking up passenger!")
			ped.queue_free() # Remove ped from world
			if c_sys:
				c_sys.taxi_pickup_reached()
			break

func _handle_challenge_start():
	if GameManager.pending_challenge_type != "":
		print("Starting Job Mode: ", GameManager.pending_challenge_type)
		var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if c_sys:
			var job_type = GameManager.pending_challenge_type
			
			if job_type == "race" or job_type == "street_racer" or job_type == "rally_driver":
				c_sys.start_race([], 60.0, 1000)
				_spawn_racer_opponent()
				
			elif job_type == "chase" or job_type == "police_patrol" or job_type == "swat_driver" or job_type == "fbi_agent" or job_type == "getaway_driver":
				c_sys.start_police_chase(60.0, 1000)
				GameManager.wanted_level = 3
				_spawn_police_car()
				
			elif job_type == "time_trial" or job_type == "time_attack":
				c_sys.start_time_trial([], 45.0, 1500)
				
			elif job_type == "taxi" or job_type == "taxi_rookie" or job_type == "taxi_pro" or job_type == "vip_limo" or job_type == "bus_driver" or job_type == "secret_service" or job_type == "presidents_driver":
				_start_next_taxi_mission()
				
			elif job_type == "scavenger" or job_type == "scavenger_easy" or job_type == "scavenger_hard" or job_type == "coin_collector" or job_type == "alien_hunter":
				var item_count = 10
				if job_type == "scavenger_hard":
					item_count = 25
				c_sys.start_scavenger_hunt(item_count, 180.0, 2000)
				_spawn_scavenger_items(item_count)
				
			elif job_type == "delivery" or job_type == "pizza_delivery" or job_type == "mail_carrier" or job_type == "ambulance" or job_type == "firefighter" or job_type == "bank_truck" or job_type == "trucker" or job_type == "tow_truck" or job_type == "construction" or job_type == "paperboy" or job_type == "milkman":
				_start_delivery_mission(job_type)
				
			elif job_type == "ice_cream":
				c_sys.start_ice_cream(60.0, 200) # 60 seconds, base reward 200
				call_deferred("_spawn_ice_cream_customers") # Spawn after car is ready
				
			elif job_type == "garbage_man":
				c_sys.start_garbage(20, 60.0, 0) # 20 bags, 60 seconds, base reward 0 (paid per bag)
				_spawn_garbage_bags(20)
		
		GameManager.pending_challenge_type = ""

func _on_job_completed(_reward):
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if c_sys and c_sys.current_challenge_type == c_sys.ChallengeType.TAXI:
		print("Fare Complete! Finding next passenger...")
		await get_tree().create_timer(2.0).timeout
		_start_next_taxi_mission()

func _on_taxi_mission_updated(status, target_pos):
	if status == "pickup":
		_create_taxi_marker(target_pos, Color.YELLOW)
	elif status == "dropoff":
		_create_taxi_marker(target_pos, Color.GREEN)

func _create_taxi_marker(pos, color):
	if taxi_target_arrow:
		taxi_target_arrow.queue_free()
		
	var marker_root = Node3D.new()
	marker_root.position = pos
	
	var cylinder = CSGCylinder3D.new()
	cylinder.radius = 2.0
	cylinder.height = 4.0
	cylinder.material = _create_material(color, 0.0, 1.0) 
	cylinder.use_collision = false 
	marker_root.add_child(cylinder)
	
	add_child(marker_root)
	taxi_target_arrow = marker_root

func _spawn_ice_cream_customers():
	print("Spawning Hungry Customers...")
	ice_cream_customers.clear()
	
	var spawn_center = Vector3(0, 0, 0)
	if active_car:
		spawn_center = active_car.global_position
	else:
		spawn_center = Vector3(0, 0, 0)
	
	for i in range(20):
		var ped = RigidBody3D.new()
		ped.axis_lock_angular_x = true
		ped.axis_lock_angular_z = true
		ped.lock_rotation = true
		ped.gravity_scale = 1.0
		ped.add_to_group("Pedestrians")
		
		var col = CollisionShape3D.new()
		col.shape = CapsuleShape3D.new()
		col.shape.height = 1.8
		col.shape.radius = 0.3
		ped.add_child(col)
		
		var body_root = Node3D.new()
		ped.add_child(body_root)
		
		var torso = _create_box_mesh(Vector3(0.5, 0.7, 0.25), _create_material(Color.PINK))
		torso.position = Vector3(0, 0.3, 0)
		body_root.add_child(torso)
		
		var legs = _create_box_mesh(Vector3(0.5, 0.8, 0.25), _create_material(Color(0.2, 0.2, 0.3)))
		legs.position = Vector3(0, -0.45, 0)
		body_root.add_child(legs)
		
		var head = _create_box_mesh(Vector3(0.3, 0.3, 0.3), _create_material(Color(0.8, 0.6, 0.4)))
		head.position = Vector3(0, 0.8, 0)
		body_root.add_child(head)
		
		var angle = (i / 20.0) * TAU
		var distance = randf_range(15.0, 40.0)
		var x = spawn_center.x + cos(angle) * distance
		var z = spawn_center.z + sin(angle) * distance
		ped.position = Vector3(x, 1.1, z)
		
		add_child(ped)
		ice_cream_customers.append(ped)

func _spawn_garbage_bags(count):
	print("Spawning Garbage Bags...")
	var range_val = (map_size * block_size) / 2.0 - 20.0
	
	for i in range(count):
		var x = randf_range(-range_val, range_val)
		var z = randf_range(-range_val, range_val)
		var pos = Vector3(x, 0.5, z)
		
		var bag_root = Node3D.new()
		bag_root.position = pos
		bag_root.add_to_group("GarbageBags")
		
		var bag_mesh = _create_box_mesh(Vector3(1.0, 1.0, 1.0), _create_material(Color(0.2, 0.2, 0.2)))
		bag_root.add_child(bag_mesh)
		
		var area = Area3D.new()
		var col = CollisionShape3D.new()
		col.shape = BoxShape3D.new()
		col.shape.size = Vector3(2.0, 2.0, 2.0)
		area.add_child(col)
		area.connect("body_entered", Callable(self, "_on_garbage_collected").bind(bag_root))
		bag_root.add_child(area)
		
		add_child(bag_root)

func _on_garbage_collected(body, bag_node):
	if body == active_car or (body and body.is_in_group("Player")):
		bag_node.queue_free()
		var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if c_sys:
			c_sys.garbage_collected()

func _start_delivery_mission(job_type):
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if not c_sys: return
	
	var dest_pos = Vector3.ZERO
	if building_locations.size() > 0:
		var target = building_locations.pick_random()
		dest_pos = target["pos"] + Vector3(0, 0, 10)
	else:
		var range_val = (map_size * block_size) / 2.0 - 20.0
		dest_pos = Vector3(randf_range(-range_val, range_val), 0.5, randf_range(-range_val, range_val))
	
	var reward = 300
	var title = "Delivery"
	
	if job_type == "pizza_delivery": 
		reward = 150
		title = "Pizza Delivery"
	elif job_type == "ambulance":
		reward = 500
		title = "Emergency Run"
	elif job_type == "firefighter":
		reward = 600
		title = "Fire Response"
	elif job_type == "bank_truck":
		reward = 800
		title = "Bank Transport"
	elif job_type == "mail_carrier":
		reward = 120
		title = "Mail Delivery"
	elif job_type == "trucker":
		reward = 400
		title = "Cargo Haul"
	elif job_type == "tow_truck":
		reward = 350
		title = "Tow Request"
	elif job_type == "construction":
		reward = 400
		title = "Material Drop"
	elif job_type == "paperboy":
		reward = 80
		title = "Paper Route"
	elif job_type == "milkman":
		reward = 100
		title = "Milk Run"
		
	c_sys.start_delivery(dest_pos, reward, title)
	_create_delivery_marker(dest_pos)

func _create_delivery_marker(pos):
	if current_delivery_arrow:
		current_delivery_arrow.queue_free()
	
	var marker = _create_taxi_marker(pos, Color.RED)
	current_delivery_arrow = marker

func _start_next_taxi_mission():
	var dest_pos = Vector3.ZERO
	
	if building_locations.size() > 0:
		var target = building_locations.pick_random()
		dest_pos = target["pos"] + Vector3(0, 0, 10) 
	else:
		var range_val = (map_size * block_size) / 2.0 - 20.0
		var d_x = randf_range(-range_val, range_val)
		var d_z = randf_range(-range_val, range_val)
		dest_pos = Vector3(d_x, 0.5, d_z)
	
	var pickup_pos = Vector3.ZERO
	
	if building_locations.size() > 0:
		var target = building_locations.pick_random()
		pickup_pos = target["pos"] + Vector3(0, 0, 10)
	else:
		pickup_pos = Vector3(0, 0.5, 0)
	
	var c_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
	if c_sys:
		c_sys.start_taxi(pickup_pos, dest_pos, randi_range(50, 100))
		for i in range(3):
			_spawn_passenger_ped(pickup_pos + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))

func _spawn_passenger_ped(pos):
	var ped = RigidBody3D.new()
	ped.axis_lock_angular_x = true
	ped.axis_lock_angular_z = true 
	ped.add_to_group("Pedestrians")
	
	var col = CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	col.shape.height = 1.8
	col.shape.radius = 0.3
	ped.add_child(col)
	
	var mesh = CSGBox3D.new()
	mesh.size = Vector3(0.5, 1.8, 0.5)
	mesh.material = _create_material(Color.YELLOW)
	ped.add_child(mesh)
	
	ped.position = Vector3(pos.x, 1.1, pos.z)
	add_child(ped)

func _spawn_scavenger_items(count: int):
	print("Spawning Scavenger Items...")
	var range_val = (map_size * block_size) / 2.0 - 20.0
	
	for i in range(count):
		var x = randf_range(-range_val, range_val)
		var z = randf_range(-range_val, range_val)
		var pos = Vector3(x, 2.0, z)
		_create_scavenger_item(pos)

func _create_scavenger_item(pos: Vector3):
	var item_root = Node3D.new()
	item_root.position = pos
	
	var coin = CSGCylinder3D.new()
	coin.radius = 1.0
	coin.height = 0.2
	coin.rotate_x(deg_to_rad(90))
	coin.material = _create_material(Color.GOLD, 0.8, 0.5)
	item_root.add_child(coin)
	
	var spin_script = GDScript.new()
	spin_script.source_code = "extends Node3D\nfunc _process(delta):\n\trotate_y(delta * 2.0)"
	coin.set_script(spin_script)
	
	var area = Area3D.new()
	var col = CollisionShape3D.new()
	col.shape = SphereShape3D.new()
	col.shape.radius = 1.5
	area.add_child(col)
	area.connect("body_entered", Callable(self, "_on_scavenger_item_collected").bind(item_root))
	item_root.add_child(area)
	
	add_child(item_root)

func _on_scavenger_item_collected(body, item_root):
	if body == active_car or (body and body.is_in_group("Player")):
		item_root.queue_free()
		var challenge_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if challenge_sys:
			challenge_sys.scavenger_item_collected()

func _on_taxi_area_entered(body):
	if body == active_car:
		var challenge_sys = get_node_or_null("/root/GameManager/ChallengeSystem")
		if challenge_sys:
			if challenge_sys.current_challenge_type == challenge_sys.ChallengeType.TAXI:
				if challenge_sys.active_challenge_data["state"] == "pickup":
					challenge_sys.taxi_pickup_reached()
				elif challenge_sys.active_challenge_data["state"] == "dropoff":
					challenge_sys.taxi_dropoff_reached()
			elif challenge_sys.current_challenge_type == challenge_sys.ChallengeType.DELIVERY:
				challenge_sys.delivery_target_reached()

func _spawn_racer_opponent():
	# Spawn opponent racer
	pass

func _spawn_police_car():
	# Spawn police car
	pass

func _clear_scene():
	for child in get_children():
		if child.name == "SafetyFloor" or child is DirectionalLight3D or child is WorldEnvironment or child is Camera3D:
			continue
		if child is CSGCombiner3D or child is Path3D or child is VehicleBody3D or child is RigidBody3D or child is CharacterBody3D:
			child.queue_free()

func _create_root() -> CSGCombiner3D:
	var root = CSGCombiner3D.new()
	root.name = "GeneratedEnvironment"
	root.use_collision = true
	add_child(root)
	return root

func _create_material(color: Color, metallic: float = 0.0, emission: float = 0.0) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 1.0 - metallic
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	return mat

func _create_box_mesh(size: Vector3, material: StandardMaterial3D) -> MeshInstance3D:
	var mesh_instance = MeshInstance3D.new()
	var box_mesh = BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = material
	return mesh_instance
