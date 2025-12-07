extends VehicleBody3D

# TrafficAI.gd
# Controls CPU cars, Police, and Racers

@export var max_speed = 80.0 
@export var acceleration = 800.0 
@export var target_path: Path3D 
@export var path_offset: float = 0.0

var current_path_progress: float = 0.0
var path_follow_node: PathFollow3D

# AI Types
enum AiType { CIVILIAN, POLICE, RACER }
@export var ai_type = AiType.CIVILIAN

var aggression_target: Node3D = null

func _ready():
	sleeping = false 
	engine_force = acceleration
	
	if target_path:
		path_follow_node = PathFollow3D.new()
		target_path.add_child(path_follow_node)
		path_follow_node.loop = true
		path_follow_node.progress = path_offset
		
	if ai_type == AiType.CIVILIAN and randf() < 0.25:
		# Random civilians can be aggressive
		pass

func _physics_process(delta):
	if sleeping: sleeping = false
	
	if ai_type == AiType.POLICE and aggression_target:
		_drive_chase(delta)
	elif ai_type == AiType.RACER:
		_drive_path(delta, 1.5) # 1.5x speed multiplier
	elif path_follow_node:
		_drive_path(delta, 1.0)

func _drive_path(delta, speed_mult):
	var target_speed_mps = (max_speed * speed_mult) / 3.6
	
	path_follow_node.progress += target_speed_mps * delta
	var target_pos = path_follow_node.global_transform.origin
	var direction = (target_pos - global_transform.origin).normalized()
	
	var forward = global_transform.basis.z
	var steer_dot = forward.cross(direction).y
	
	steering = clamp(steer_dot, -0.5, 0.5)
	
	var current_speed = linear_velocity.length()
	if current_speed < target_speed_mps:
		engine_force = acceleration * speed_mult
		brake = 0.0
	else:
		engine_force = 0.0
		if current_speed > target_speed_mps + 5.0:
			brake = 20.0
			
	if current_speed < 1.0:
		engine_force = acceleration * 2.0

func _drive_chase(_delta):
	# Drive directly at target
	var target_pos = aggression_target.global_position
	var direction = (target_pos - global_transform.origin).normalized()
	
	var forward = global_transform.basis.z
	var steer_dot = forward.cross(direction).y
	
	steering = clamp(steer_dot * 2.0, -1.0, 1.0)
	
	# If far, boost. If close, ram.
	var dist = global_position.distance_to(target_pos)
	if dist > 20.0:
		engine_force = acceleration * 2.5
	else:
		engine_force = acceleration * 3.0
	brake = 0.0

func enable_aggression(target):
	ai_type = AiType.POLICE
	aggression_target = target
	# Add Siren light visual logic here if we had sprites
	print("Police AI Enabled: Chasing Target")
