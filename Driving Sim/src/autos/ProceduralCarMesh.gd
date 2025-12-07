extends Node3D

# ProceduralCarMesh.gd
# Generates a more detailed "Low Poly" arcade car mesh.

@export var car_color: Color = Color.RED
@export var body_width: float = 1.8
@export var body_length: float = 4.2
@export var body_height: float = 0.8 # Lower chassis

func _ready():
	generate_mesh()

func generate_mesh():
	# Clear previous if any
	for child in get_children():
		child.queue_free()
	
	var combiner = CSGCombiner3D.new()
	add_child(combiner)
	
	# Materials
	var mat_body = _create_material(car_color)
	var mat_glass = _create_material(Color(0.1, 0.1, 0.2), 0.8, 0.1) # Dark Blue, Shiny
	var mat_bumper = _create_material(Color(0.1, 0.1, 0.1)) # Dark Grey
	var mat_lights_front = _create_material(Color(1.0, 1.0, 0.8), 0.0, 1.0) # Emission
	var mat_lights_rear = _create_material(Color(1.0, 0.0, 0.0), 0.0, 1.0) # Emission
	
	# 1. Main Chassis (Lower Body)
	var chassis = CSGBox3D.new()
	chassis.size = Vector3(body_width, body_height, body_length)
	chassis.position = Vector3(0, body_height / 2.0 + 0.3, 0) # Lifted for wheels
	chassis.material = mat_body
	combiner.add_child(chassis)
	
	# 2. Wheel Wells (Subtraction) - Optional, keeping it simple blocky for now
	
	# 3. Cabin (Upper Body)
	# var _cabin = CSGPolygon3D.new() # Unused
	# Create a trapezoid shape for the roof
	# We'll use a Box and cut it or just use a smaller box for arcade look
	var cabin_box = CSGBox3D.new()
	cabin_box.size = Vector3(body_width * 0.9, body_height * 0.7, body_length * 0.5)
	cabin_box.position = Vector3(0, body_height + 0.3 + (body_height * 0.7 / 2.0), -0.2)
	cabin_box.material = mat_glass # Make the whole cabin "glass" then put roof on top?
	# Better: Body color box, then glass details
	cabin_box.material = mat_body
	combiner.add_child(cabin_box)
	
	# Windshield (Blue box slightly protruding)
	var windshield = CSGBox3D.new()
	windshield.size = Vector3(body_width * 0.85, body_height * 0.5, body_length * 0.45)
	windshield.position = Vector3(0, body_height + 0.3 + (body_height * 0.7 / 2.0), -0.2)
	windshield.material = mat_glass
	combiner.add_child(windshield)
	
	# Roof (Top of cabin)
	var roof = CSGBox3D.new()
	roof.size = Vector3(body_width * 0.92, 0.1, body_length * 0.3)
	roof.position = Vector3(0, body_height + 0.3 + body_height * 0.7, -0.2)
	roof.material = mat_body
	combiner.add_child(roof)
	
	# 4. Bumpers
	var bumper_front = CSGBox3D.new()
	bumper_front.size = Vector3(body_width, 0.3, 0.2)
	bumper_front.position = Vector3(0, 0.45, - (body_length / 2.0) - 0.1)
	bumper_front.material = mat_bumper
	combiner.add_child(bumper_front)
	
	var bumper_rear = CSGBox3D.new()
	bumper_rear.size = Vector3(body_width, 0.3, 0.2)
	bumper_rear.position = Vector3(0, 0.45, (body_length / 2.0) + 0.1)
	bumper_rear.material = mat_bumper
	combiner.add_child(bumper_rear)
	
	# 5. Headlights
	var light_left = CSGBox3D.new()
	light_left.size = Vector3(0.4, 0.2, 0.1)
	light_left.position = Vector3(-0.6, 0.8, -(body_length / 2.0) - 0.05)
	light_left.material = mat_lights_front
	combiner.add_child(light_left)
	
	var light_right = CSGBox3D.new()
	light_right.size = Vector3(0.4, 0.2, 0.1)
	light_right.position = Vector3(0.6, 0.8, -(body_length / 2.0) - 0.05)
	light_right.material = mat_lights_front
	combiner.add_child(light_right)
	
	# 6. Tail Lights
	var tail_left = CSGBox3D.new()
	tail_left.size = Vector3(0.4, 0.2, 0.1)
	tail_left.position = Vector3(-0.6, 0.8, (body_length / 2.0) + 0.05)
	tail_left.material = mat_lights_rear
	combiner.add_child(tail_left)
	
	var tail_right = CSGBox3D.new()
	tail_right.size = Vector3(0.4, 0.2, 0.1)
	tail_right.position = Vector3(0.6, 0.8, (body_length / 2.0) + 0.05)
	tail_right.material = mat_lights_rear
	combiner.add_child(tail_right)
	
	# 7. Spoiler (Cool Factor)
	var spoiler_base_l = CSGBox3D.new()
	spoiler_base_l.size = Vector3(0.1, 0.5, 0.2)
	spoiler_base_l.position = Vector3(-0.7, body_height + 0.4, (body_length / 2.0) - 0.2)
	spoiler_base_l.material = mat_body
	combiner.add_child(spoiler_base_l)
	
	var spoiler_base_r = CSGBox3D.new()
	spoiler_base_r.size = Vector3(0.1, 0.5, 0.2)
	spoiler_base_r.position = Vector3(0.7, body_height + 0.4, (body_length / 2.0) - 0.2)
	spoiler_base_r.material = mat_body
	combiner.add_child(spoiler_base_r)
	
	var spoiler_wing = CSGBox3D.new()
	spoiler_wing.size = Vector3(body_width, 0.1, 0.4)
	spoiler_wing.position = Vector3(0, body_height + 0.65, (body_length / 2.0) - 0.2)
	spoiler_wing.material = mat_body
	combiner.add_child(spoiler_wing)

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
