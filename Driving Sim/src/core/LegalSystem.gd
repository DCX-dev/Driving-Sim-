extends Node

# LegalSystem.gd
# Handles infractions, tickets, and arrests

# signal infraction_committed(type, fine, jail_time)  # Reserved for future use

func register_infraction(severity: int):
	# Severity: 1 = Ticket, 2 = Arrest
	
	if severity == 1:
		issue_ticket(100)
	elif severity >= 2:
		# If really bad, arrest
		arrest_player()

func issue_ticket(amount: int):
	print("You got a ticket! -$%d" % amount)
	if GameManager.money >= amount:
		GameManager.remove_money(amount)
	else:
		print("Can't pay ticket! Going to jail!")
		arrest_player()

func arrest_player():
	# Calculate sentence based on... random for now, or accumulation
	var _sentence_minutes = 5.0 # Real minutes (scaled by GameManager time scale)
	
	# If we want "Game Days/Weeks"
	# GameManager time scale is 60. So 5 real minutes = 5 * 60 = 300 game minutes = 5 game hours.
	# User mentioned "weeks". Let's make it longer.
	# 1 Game Day = 24 minutes real time (if scale is 60).
	# Let's say sentence is 24 Game Hours.
	
	var sentence_game_minutes = 24 * 60.0
	
	GameManager.arrest_player(sentence_game_minutes)
	
	# Trigger scene change to Jail Scene
	get_tree().change_scene_to_file("res://src/world/JailScene.tscn")

