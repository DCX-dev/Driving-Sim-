extends Node

# ChallengeSystem.gd
# Manages active challenges (Races, Chases, Taxi, Scavenger Hunt)

class_name ChallengeSystem

signal challenge_started(type)
signal taxi_mission_updated(status, target_pos) # New signal for HUD/Arrow
signal challenge_completed(reward)
signal challenge_failed
signal ice_cream_sale_made(sales_count) # Signal for HUD updates
signal garbage_count_updated(count, total) # Signal for HUD updates
signal timer_updated(time_remaining) # Signal for timer display

# Basic Types
enum ChallengeType { NONE, RACE, CHASE, TAXI, TIME_TRIAL, SCAVENGER_HUNT, DELIVERY, ICE_CREAM, GARBAGE }

var current_challenge_type = ChallengeType.NONE
var active_challenge_data = {}
var challenge_timer: float = 0.0

# Police Payout Logic
var police_payout_timer: float = 0.0
const POLICE_PAYOUT_INTERVAL_MINS = 15.0 

func start_race(checkpoints: Array, time_limit: float, reward: int):
	current_challenge_type = ChallengeType.RACE
	active_challenge_data = {
		"checkpoints": checkpoints,
		"current_checkpoint_index": 0,
		"time_limit": time_limit,
		"reward": reward
	}
	challenge_timer = time_limit
	emit_signal("challenge_started", "Race")
	print("Race started! Time: ", time_limit)

func start_police_chase(duration: float, reward: int):
	current_challenge_type = ChallengeType.CHASE
	active_challenge_data = {
		"duration": duration,
		"elapsed": 0.0,
		"reward": reward
	}
	challenge_timer = 99999.0 
	police_payout_timer = 0.0
	
	emit_signal("challenge_started", "Police Watch Out")
	print("Police Watch Out started!")

func start_time_trial(checkpoints: Array, time_limit: float, reward: int):
	current_challenge_type = ChallengeType.TIME_TRIAL
	active_challenge_data = {
		"checkpoints": checkpoints,
		"current_checkpoint_index": 0,
		"time_limit": time_limit,
		"reward": reward
	}
	challenge_timer = time_limit
	emit_signal("challenge_started", "Time Trial")

# --- TAXI LOGIC ---
func start_taxi(passenger_pos: Vector3, destination_pos: Vector3, reward: int):
	current_challenge_type = ChallengeType.TAXI
	active_challenge_data = {
		"passenger_pos": passenger_pos,
		"destination_pos": destination_pos,
		"state": "pickup", # pickup -> dropoff
		"reward": reward
	}
	emit_signal("challenge_started", "Taxi Driver")
	emit_signal("taxi_mission_updated", "pickup", passenger_pos)
	print("Taxi Duty Started! Go to pickup.")

func taxi_pickup_reached():
	if current_challenge_type == ChallengeType.TAXI and active_challenge_data["state"] == "pickup":
		active_challenge_data["state"] = "dropoff"
		var dest = active_challenge_data["destination_pos"]
		emit_signal("taxi_mission_updated", "dropoff", dest)
		print("Passenger Picked Up! Go to Destination.")

func taxi_dropoff_reached():
	if current_challenge_type == ChallengeType.TAXI and active_challenge_data["state"] == "dropoff":
		complete_challenge()

# --- SCAVENGER HUNT LOGIC ---
func start_scavenger_hunt(item_count: int, time_limit: float, reward: int):
	current_challenge_type = ChallengeType.SCAVENGER_HUNT
	active_challenge_data = {
		"total_items": item_count,
		"collected_items": 0,
		"time_limit": time_limit,
		"reward": reward
	}
	challenge_timer = time_limit
	emit_signal("challenge_started", "Scavenger Hunt")
	print("Scavenger Hunt Started! Find ", item_count, " items!")

func scavenger_item_collected():
	if current_challenge_type == ChallengeType.SCAVENGER_HUNT:
		active_challenge_data["collected_items"] += 1
		print("Item Collected! ", active_challenge_data["collected_items"], "/", active_challenge_data["total_items"])
		
		# Give small reward per item
		GameManager.add_money(10)
		GameManager.add_coins(1) 
		
		if active_challenge_data["collected_items"] >= active_challenge_data["total_items"]:
			complete_challenge()

# --- GENERIC DELIVERY (Ambulance, Fire, etc) ---
# Just one step: Go to Destination X
func start_delivery(target_pos: Vector3, reward: int, title: String = "Delivery"):
	current_challenge_type = ChallengeType.DELIVERY
	active_challenge_data = {
		"target_pos": target_pos,
		"reward": reward
	}
	emit_signal("challenge_started", title)
	emit_signal("taxi_mission_updated", "dropoff", target_pos) # Reusing HUD arrow
	print(title, " Started! Go to marker.")

func delivery_target_reached():
	if current_challenge_type == ChallengeType.DELIVERY:
		complete_challenge()

# --- ICE CREAM MAN ---
func start_ice_cream(time_limit: float, reward: int):
	current_challenge_type = ChallengeType.ICE_CREAM
	active_challenge_data = {
		"sales": 0,
		"time_limit": time_limit,
		"reward": reward 
	}
	challenge_timer = time_limit
	emit_signal("challenge_started", "Sell Ice Cream")
	print("Ice Cream Job Started! Time: ", time_limit)

func ice_cream_sold():
	if current_challenge_type == ChallengeType.ICE_CREAM:
		active_challenge_data["sales"] += 1
		var sale_amount = randi_range(10, 15) # $10-$15 per sale
		GameManager.add_money(sale_amount)
		GameManager.add_xp(2)
		GameManager.add_coins(1)
		emit_signal("ice_cream_sale_made", active_challenge_data["sales"])
		print("Ice Cream Sold! +$", sale_amount, " Sales: ", active_challenge_data["sales"])

# --- GARBAGE COLLECTOR ---
func start_garbage(total_bags: int, time_limit: float, reward: int):
	current_challenge_type = ChallengeType.GARBAGE
	active_challenge_data = {
		"bags_collected": 0,
		"total_bags": total_bags,
		"time_limit": time_limit,
		"reward": reward # Base reward? Or mostly from bags? User said mostly bags.
	}
	challenge_timer = time_limit
	emit_signal("challenge_started", "Garbage Collector")
	print("Garbage Job Started! Collect ", total_bags, " bags in ", time_limit, " seconds")

func garbage_collected():
	if current_challenge_type == ChallengeType.GARBAGE:
		active_challenge_data["bags_collected"] += 1
		emit_signal("garbage_count_updated", active_challenge_data["bags_collected"], active_challenge_data.get("total_bags", 20))
		print("Garbage Collected! Total: ", active_challenge_data["bags_collected"])

func _process(delta):
	if current_challenge_type == ChallengeType.NONE:
		return
		
	if current_challenge_type in [ChallengeType.RACE, ChallengeType.TIME_TRIAL, ChallengeType.SCAVENGER_HUNT, ChallengeType.GARBAGE, ChallengeType.ICE_CREAM]:
		challenge_timer -= delta
		emit_signal("timer_updated", challenge_timer) # Emit timer updates
		if challenge_timer <= 0:
			if current_challenge_type == ChallengeType.GARBAGE:
				complete_garbage_job()
			elif current_challenge_type == ChallengeType.ICE_CREAM:
				complete_ice_cream_job()
			else:
				fail_challenge()
			
	elif current_challenge_type == ChallengeType.CHASE:
		_process_police_payout(delta)

func complete_garbage_job():
	var bags = active_challenge_data["bags_collected"]
	var total_payout = bags * 15
	
	# Award money per bag collected
	GameManager.add_money(total_payout)
	GameManager.add_xp(bags * 2)
	GameManager.add_coins(bags)
	
	active_challenge_data["reward"] = total_payout # Override base reward
	emit_signal("challenge_completed", total_payout)
	current_challenge_type = ChallengeType.NONE
	print("Garbage Job Complete! Collected ", bags, " bags for $", total_payout)

func complete_ice_cream_job():
	# Ice cream job completes when timer runs out
	# Sales already rewarded per sale, but give bonus based on total sales
	var sales = active_challenge_data["sales"]
	var bonus = sales * 5 # $5 bonus per sale
	active_challenge_data["reward"] = bonus
	complete_challenge()

func _process_police_payout(delta):
	# Payout every 15 GAME minutes
	var game_mins_passed = delta * GameManager.time_scale
	police_payout_timer += game_mins_passed
	
	if police_payout_timer >= POLICE_PAYOUT_INTERVAL_MINS:
		police_payout_timer -= POLICE_PAYOUT_INTERVAL_MINS
		var payout = 50 
		GameManager.add_money(payout)
		GameManager.add_xp(5) 
		print("Police Watch Out Payout: +$", payout, " +5 XP")

func checkpoint_reached(checkpoint_node):
	if current_challenge_type in [ChallengeType.RACE, ChallengeType.TIME_TRIAL]:
		var target_cp = active_challenge_data["checkpoints"][active_challenge_data["current_checkpoint_index"]]
		if checkpoint_node == target_cp:
			active_challenge_data["current_checkpoint_index"] += 1
			if active_challenge_data["current_checkpoint_index"] >= active_challenge_data["checkpoints"].size():
				complete_challenge()

func complete_challenge():
	var reward = active_challenge_data["reward"]
	GameManager.add_money(reward)
	
	var coins = int(reward / 100) 
	var xp = int(reward / 50) 
	
	if coins > 0: GameManager.add_coins(coins)
	if xp > 0: GameManager.add_xp(xp)
	
	print("Challenge Complete! +$", reward, " +", coins, " Coins +", xp, " XP")
	emit_signal("challenge_completed", reward)
	
	# Loop Logic
	if current_challenge_type != ChallengeType.TAXI and current_challenge_type != ChallengeType.ICE_CREAM:
		current_challenge_type = ChallengeType.NONE

func fail_challenge():
	emit_signal("challenge_failed")
	current_challenge_type = ChallengeType.NONE
	print("Job Failed!")
