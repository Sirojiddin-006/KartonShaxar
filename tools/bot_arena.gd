extends SceneTree
## Headless bot-vs-bot matches. Team 0 uses the MLP, team 1 does not (sides alternate per match).
## godot --headless --path . --fixed-fps 60 --script res://tools/bot_arena.gd -- --matches=4 --mode=core --level=2
## --legacy=spread,smoke,guard,push switches those Demo 0.9 changes back to Demo 0.8 for A/B balance runs
## (guard: defenders ignore a dropped core; push: grenades do not shove actors).
## --offset=N starts at match N (same seeds and sides), so a long series can run in parallel parts.
## --weights=/abs/file.json plays the MLP side with those weights instead of data/bot_weights.json.
## --action=/abs/file.json gives the "mlp" side the neural action selection (scripts/action_net.gd) instead;
## --record=/abs/file.jsonl writes every bot decision as a behaviour-cloning sample.

var game
var options := {"matches": "4", "mode": "core", "level": "2", "rounds": "0", "weights": "", "offset": "0", "action": "", "record": "", "respawn": "", "round": "", "target": "", "lonely": ""}


func _initialize() -> void:
	for argument in OS.get_cmdline_user_args():
		var parts := argument.trim_prefix("--").split("=")
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	call_deferred("run")


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for key in str(options.get("legacy", "")).split(",", false):
		game.legacy[key] = true
	await physics_frame
	var network = null
	if not str(options["weights"]).is_empty():
		var data = JSON.parse_string(FileAccess.get_file_as_string(str(options["weights"])))
		network = load("res://scripts/tiny_mlp.gd").new(PackedFloat32Array(data["weights"]))
	if not str(options["record"]).is_empty():
		game.action_record = FileAccess.open(str(options["record"]), FileAccess.WRITE)
	var report := await play_series(int(options["matches"]), int(options["rounds"]), network)
	if game.action_record != null:
		game.action_record.close()
	print("BOT ARENA ", JSON.stringify(report))
	quit(0)


## Plays matches and returns round wins for the MLP side vs the plain side.
func play_series(matches: int, round_cap: int, network = null) -> Dictionary:
	var result := {"mlp": 0, "plain": 0, "draws": 0, "rounds": 0, "plants": 0, "seconds": 0.0, "results": {}, "round_time": 0.0, "throws": 0,
		"folds": 0, "fold_fails": 0, "fold_fail_reasons": {}, "posts": 0, "side_wins": [0, 0], "reasons": {}, "uncontested": 0, "match_wins": [],
		"tempo": {"first_death_sum": 0.0, "first_death_rounds": 0, "wipe_sum": 0.0, "wipe_rounds": 0, "scoring_sum": 0.0,
			"deaths_plaza": 0, "deaths_near": 0, "deaths_far": 0, "respawns": 0}}
	var started := Time.get_ticks_msec()
	game.event_sink = func(kind: String, data: Dictionary) -> void:
		match kind:
			"fold":
				result["folds"] += 1
			"fold_fail":
				result["fold_fails"] += 1
				var reason := str(data.get("reason", "?"))
				result["fold_fail_reasons"][reason] = result["fold_fail_reasons"].get(reason, 0) + 1
				if data.has("detail"):
					var detail: Dictionary = data["detail"].duplicate()
					detail["reason"] = reason
					detail["mode"] = game.mode
					detail["seed"] = game.match_seed
					print("FOLD FAIL ", JSON.stringify(detail))
			"post":
				result["posts"] += 1
			"respawn":
				result["tempo"]["respawns"] += 1
	var offset := int(options.get("offset", "0"))
	for match_index in range(offset, offset + matches):
		var mlp_team := match_index % 2
		game.autoplay = true
		if not str(options["respawn"]).is_empty():
			# Capture comeback delay in seconds; 0 turns it off (the old rules).
			game.respawn_delay = float(options["respawn"])
		if not str(options["round"]).is_empty():
			game.round_length = float(options["round"])
		if not str(options["target"]).is_empty():
			game.target_score = float(options["target"])
		if not str(options["lonely"]).is_empty():
			game.lonely_rate = float(options["lonely"])
		game.bot_level = int(options["level"])
		game.mode = game.Mode.CORE if options["mode"] == "core" else game.Mode.CAPTURE
		game.use_networks = [mlp_team == 0, mlp_team == 1]
		if not str(options.get("action", "")).is_empty():
			# Action-network trial: both sides use the same team strategy, only the bots' action choice differs.
			var action_net = load("res://scripts/action_net.gd").load_file(str(options["action"]))
			game.use_networks = [true, true]
			game.action_nets = [action_net if mlp_team == 0 else null, action_net if mlp_team == 1 else null]
		if network != null:
			game.networks = [network, network]
		game.build_match(1000 + match_index * 7919)
		game.set_running(true)
		var rounds := 0
		while true:
			var ticks := 0
			var planted := false
			var flying := 0
			var entered := [false, false]
			# Capture tempo: when the first actor falls, when a team is wiped, how long the zone scores.
			var first_death := -1.0
			var wipe_at := -1.0
			var scoring := 0.0
			var fallen := {}
			while not game.finished and ticks < 60 * 200:
				await physics_frame
				ticks += 1
				for team in range(2):
					entered[team] = entered[team] or game.occupants[team] > 0
				if first_death < 0.0 and game.alive_counts[0] + game.alive_counts[1] < game.actors.size():
					first_death = game.round_elapsed
				if wipe_at < 0.0 and game.sweep_team >= 0:
					wipe_at = game.round_elapsed
				if game.capture_rate > 0.0:
					scoring += 1.0 / 60.0
				# Where fights are lost: each fall by distance from the centre (plaza is 9 m from it).
				for actor in game.actors:
					if not actor.alive and not fallen.has(actor):
						fallen[actor] = true
						var spot: Vector3 = actor.position
						var ring := "plaza" if maxf(absf(spot.x), absf(spot.z)) < 9.0 else (
							"near" if maxf(absf(spot.x), absf(spot.z)) < 21.0 else "far")
						result["tempo"]["deaths_" + ring] += 1
				if game.throwables.size() > flying:
					result["throws"] += game.throwables.size() - flying
				flying = game.throwables.size()
				if game.mode == game.Mode.CORE and game.core.state == game.core.State.PLANTED:
					planted = true
			if not game.finished:
				game.end_round()
			rounds += 1
			result["rounds"] += 1
			result["plants"] += 1 if planted else 0
			var key: String = game.round_result
			result["results"][key] = result["results"].get(key, 0) + 1
			result["round_time"] += game.round_elapsed
			if game.mode != game.Mode.CORE:
				# Capture: why rounds end (scores stripped), and score wins where the loser never set foot in the zone.
				var reason: String = str(game.round_reason).get_slice(" ·", 0).rstrip(" 0123456789–")
				result["reasons"][reason] = result["reasons"].get(reason, 0) + 1
				if game.last_winner >= 0 and maxf(game.scores[0], game.scores[1]) >= game.target_score and not entered[1 - game.last_winner]:
					result["uncontested"] += 1
				var tempo: Dictionary = result["tempo"]
				if first_death >= 0.0:
					tempo["first_death_sum"] += first_death
					tempo["first_death_rounds"] += 1
				if wipe_at >= 0.0:
					tempo["wipe_sum"] += wipe_at
					tempo["wipe_rounds"] += 1
				tempo["scoring_sum"] += scoring
			if game.last_winner >= 0:
				# side_wins: [attackers, defenders] in core mode, [Yalpiz, Marjon] in capture mode.
				var attackers_won: bool = game.mode == game.Mode.CORE and game.last_winner == game.core.attackers()
				var side: int = (0 if attackers_won else 1) if game.mode == game.Mode.CORE else game.last_winner
				result["side_wins"][side] += 1
			if game.last_winner == mlp_team:
				result["mlp"] += 1
			elif game.last_winner == 1 - mlp_team:
				result["plain"] += 1
			else:
				result["draws"] += 1
			await process_frame
			if game.match_finished or (round_cap > 0 and rounds >= round_cap):
				result["match_wins"].append([game.match_seed, game.round_wins[0], game.round_wins[1]])
				break
			game.next_round()
	result["seconds"] = (Time.get_ticks_msec() - started) / 1000.0
	# Capture tempo summary: rounds with a wipe, mean first death and wipe times, mean scoring seconds.
	var tempo: Dictionary = result["tempo"]
	tempo["first_death"] = tempo["first_death_sum"] / maxi(tempo["first_death_rounds"], 1)
	tempo["wipe_time"] = tempo["wipe_sum"] / maxi(tempo["wipe_rounds"], 1)
	tempo["scoring"] = tempo["scoring_sum"] / maxi(result["rounds"], 1)
	return result
