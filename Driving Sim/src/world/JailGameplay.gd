extends Node3D

# JailGameplay.gd
# Manages the logic within the Jail Scene

@export var lunch_location: Node3D
@export var cell_location: Node3D
@export var player: CharacterBody3D

var is_lunch_time: bool = false
var prisoners = []

func _ready():
	GameManager.connect("time_changed", _on_time_changed)
	GameManager.connect("released_from_jail", _on_release)
	
	_generate_jail_environment()
	
	if player and cell_location:
		player.global_position = cell_location.global_position

func _generate_jail_environment():
	# Create cafeteria
	_create_cafeteria()
	# Create multiple cells with prisoners
	_create_cells_with_prisoners()

func _create_cafeteria():
	# Create a nice cafeteria room
	var cafeteria = CSGBox3D.new()
	cafeteria.size = Vector3(15, 5, 15)
	cafeteria.position = Vector3(20, 2.5, 0)
	cafeteria.material = _create_material(Color(0.7, 0.6, 0.5))
	cafeteria.use_collision = true
	add_child(cafeteria)
	
	# Add tables
	for i in range(4):
		var table = CSGBox3D.new()
		table.size = Vector3(2, 0.1, 2)
		table.position = Vector3(15 + i * 3, 1.0, -3 + (i % 2) * 6)
		table.material = _create_material(Color(0.4, 0.2, 0.1))
		add_child(table)
		
		# Add chairs around table
		for j in range(4):
			var chair = CSGBox3D.new()
			chair.size = Vector3(0.4, 0.8, 0.4)
			var angle = (j / 4.0) * TAU
			var chair_x = 15 + i * 3 + cos(angle) * 1.5
			var chair_z = -3 + (i % 2) * 6 + sin(angle) * 1.5
			chair.position = Vector3(chair_x, 0.4, chair_z)
			chair.material = _create_material(Color(0.3, 0.3, 0.3))
			add_child(chair)
	
	# Set lunch location
	if not lunch_location:
		lunch_location = Node3D.new()
		lunch_location.position = Vector3(20, 1, 0)
		add_child(lunch_location)

func _create_cells_with_prisoners():
	# Create a row of cells
	for i in range(6):
		var cell_x = -15 + i * 6
		
		# Cell walls
		var cell = CSGBox3D.new()
		cell.size = Vector3(4, 4, 4)
		cell.position = Vector3(cell_x, 2, 0)
		cell.material = _create_material(Color(0.5, 0.5, 0.5))
		cell.use_collision = true
		cell.flip_faces = true
		add_child(cell)
		
		# Cell door (opening)
		var door_frame = CSGBox3D.new()
		door_frame.size = Vector3(0.2, 2, 1)
		door_frame.position = Vector3(cell_x, 1, 2.1)
		door_frame.material = _create_material(Color(0.3, 0.2, 0.1))
		add_child(door_frame)
		
		# Spawn a prisoner in each cell (except first one for player)
		if i > 0:
			_spawn_prisoner(Vector3(cell_x, 0.9, 0))
	
	# Set player cell location
	if not cell_location:
		cell_location = Node3D.new()
		cell_location.position = Vector3(-15, 0.9, 0)
		add_child(cell_location)

func _spawn_prisoner(pos: Vector3):
	var prisoner = RigidBody3D.new()
	prisoner.axis_lock_angular_x = true
	prisoner.axis_lock_angular_z = true
	prisoner.lock_rotation = true
	prisoner.gravity_scale = 1.0
	
	var col = CollisionShape3D.new()
	col.shape = CapsuleShape3D.new()
	col.shape.height = 1.8
	col.shape.radius = 0.3
	prisoner.add_child(col)
	
	var body_root = Node3D.new()
	prisoner.add_child(body_root)
	
	# Create human model
	var skin_r = randf_range(0.6, 0.9)
	var skin_g = randf_range(0.4, 0.7)
	var skin_b = randf_range(0.3, 0.6)
	var mat_skin = _create_material(Color(skin_r, skin_g, skin_b))
	var mat_jumpsuit = _create_material(Color(randf(), randf(), randf()))
	
	var head = MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.15
	head.mesh.height = 0.3
	head.position = Vector3(0, 0.9, 0)
	head.material_override = mat_skin
	body_root.add_child(head)
	
	var torso = MeshInstance3D.new()
	torso.mesh = BoxMesh.new()
	torso.mesh.size = Vector3(0.4, 0.6, 0.2)
	torso.position = Vector3(0, 0.3, 0)
	torso.material_override = mat_jumpsuit
	body_root.add_child(torso)
	
	var legs = MeshInstance3D.new()
	legs.mesh = BoxMesh.new()
	legs.mesh.size = Vector3(0.3, 0.7, 0.2)
	legs.position = Vector3(0, -0.5, 0)
	legs.material_override = mat_jumpsuit
	body_root.add_child(legs)
	
	prisoner.position = pos
	add_child(prisoner)
	prisoners.append(prisoner)

func _create_material(color: Color) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	return mat

func _process(_delta):
	# Update UI with remaining time
	# print("Time left: ", GameManager.jail_time_remaining)
	pass

func _on_time_changed(_day, hour, _minute):
	# Lunch time logic (e.g., 12:00 to 13:00)
	if hour == 12:
		if !is_lunch_time:
			start_lunch()
	else:
		if is_lunch_time:
			end_lunch()

func start_lunch():
	is_lunch_time = true
	print("LUNCH TIME! Go to the cafeteria.")
	# Enable cafeteria door / objective marker

func end_lunch():
	is_lunch_time = false
	print("Lunch over. Back to cell.")
	# Close cafeteria, require player to return

func _on_release():
	print("You are free!")
	# Transition back to City
	get_tree().change_scene_to_file("res://src/world/CityScene.tscn")
