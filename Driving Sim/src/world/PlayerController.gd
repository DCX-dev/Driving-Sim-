extends CharacterBody3D

# PlayerController.gd
# Third-person human character for walking

const SPEED = 5.0
const JUMP_VELOCITY = 4.5

var gravity = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var camera = $Camera3D
@onready var body_root = $BodyRoot

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_create_human_model()

func _create_human_model():
	# Create a visible human model
	if not body_root:
		body_root = Node3D.new()
		body_root.name = "BodyRoot"
		add_child(body_root)
	
	# Clear existing meshes
	for child in body_root.get_children():
		child.queue_free()
	
	var mat_skin = _create_material(Color(0.8, 0.6, 0.4))
	var mat_shirt = _create_material(Color(0.2, 0.4, 0.8))  # Blue shirt
	var mat_pants = _create_material(Color(0.1, 0.1, 0.2))  # Dark pants
	
	# Head
	var head = MeshInstance3D.new()
	head.mesh = SphereMesh.new()
	head.mesh.radius = 0.15
	head.mesh.height = 0.3
	head.position = Vector3(0, 0.9, 0)
	head.material_override = mat_skin
	body_root.add_child(head)
	
	# Torso
	var torso = MeshInstance3D.new()
	torso.mesh = BoxMesh.new()
	torso.mesh.size = Vector3(0.4, 0.6, 0.2)
	torso.position = Vector3(0, 0.3, 0)
	torso.material_override = mat_shirt
	body_root.add_child(torso)
	
	# Arms
	var arm_l = MeshInstance3D.new()
	arm_l.mesh = BoxMesh.new()
	arm_l.mesh.size = Vector3(0.12, 0.5, 0.12)
	arm_l.position = Vector3(-0.3, 0.3, 0)
	arm_l.material_override = mat_skin
	body_root.add_child(arm_l)
	
	var arm_r = MeshInstance3D.new()
	arm_r.mesh = BoxMesh.new()
	arm_r.mesh.size = Vector3(0.12, 0.5, 0.12)
	arm_r.position = Vector3(0.3, 0.3, 0)
	arm_r.material_override = mat_skin
	body_root.add_child(arm_r)
	
	# Legs
	var leg_l = MeshInstance3D.new()
	leg_l.mesh = BoxMesh.new()
	leg_l.mesh.size = Vector3(0.15, 0.7, 0.15)
	leg_l.position = Vector3(-0.12, -0.5, 0)
	leg_l.material_override = mat_pants
	body_root.add_child(leg_l)
	
	var leg_r = MeshInstance3D.new()
	leg_r.mesh = BoxMesh.new()
	leg_r.mesh.size = Vector3(0.15, 0.7, 0.15)
	leg_r.position = Vector3(0.12, -0.5, 0)
	leg_r.material_override = mat_pants
	body_root.add_child(leg_r)

func _create_material(color: Color) -> StandardMaterial3D:
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	return mat

func _physics_process(delta):
	# Add gravity
	if not is_on_floor():
		velocity.y -= gravity * delta

	# Jump
	if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# Movement
	# Use car inputs for consistency
	var input_dir = Input.get_vector("steer_left", "steer_right", "accelerate", "brake")
	var direction = (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()
	
	if direction:
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
		# Make player look in movement direction
		if direction.length() > 0.1:
			var look_pos = global_position + direction
			look_pos.y = global_position.y
			look_at(look_pos, Vector3.UP)
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
	
	# Interactions (Enter Car)
	if Input.is_action_just_pressed("interact"): # 'E' key
		# Raycast interaction or Area check handled by main scene
		pass

func _input(event):
	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * 0.005)
		if camera:
			camera.rotate_x(-event.relative.y * 0.005)
			camera.rotation.x = clamp(camera.rotation.x, -PI/2, PI/2)

