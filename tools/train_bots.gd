extends "res://tools/bot_arena.gd"
## Cross-entropy-method self-play training for the team strategy MLP.
## godot --headless --path . --fixed-fps 60 --script res://tools/train_bots.gd -- --generations=6 --population=8 --rounds=6
## Each candidate plays as one team (with its MLP) against the plain utility AI; the fitness is its
## round win margin. Elite candidates move the mean; the mean is saved to data/bot_weights.json.

const TinyMlp := preload("res://scripts/tiny_mlp.gd")


func run() -> void:
	var defaults := {"generations": "6", "population": "8", "rounds": "6", "elite": "0.25", "sigma": "0.5"}
	for key in defaults:
		if not options.has(key) or options[key] == "0":
			options[key] = defaults[key]
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	var count := TinyMlp.parameter_count()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mean := PackedFloat32Array()
	var sigma := PackedFloat32Array()
	mean.resize(count)
	sigma.resize(count)
	sigma.fill(float(options["sigma"]))
	var population := int(options["population"])
	var elite_count := maxi(2, int(population * float(options["elite"])))
	var best_fitness := -INF
	for generation in range(int(options["generations"])):
		var scored: Array = []
		for member in range(population):
			var weights := PackedFloat32Array()
			weights.resize(count)
			for index in range(count):
				weights[index] = mean[index] + sigma[index] * rng.randfn()
			var report: Dictionary = await play_series(1, int(options["rounds"]), TinyMlp.new(weights))
			var fitness := float(report["mlp"] - report["plain"]) / maxf(1.0, report["rounds"])
			scored.append([fitness, weights])
		scored.sort_custom(func(a, b) -> bool: return a[0] > b[0])
		for index in range(count):
			var total := 0.0
			for elite in range(elite_count):
				total += scored[elite][1][index]
			var new_mean := total / elite_count
			var spread := 0.0
			for elite in range(elite_count):
				spread += pow(scored[elite][1][index] - new_mean, 2)
			mean[index] = new_mean
			sigma[index] = maxf(sqrt(spread / elite_count), 0.05)
		best_fitness = maxf(best_fitness, scored[0][0])
		var average := 0.0
		for entry in scored:
			average += entry[0]
		print("generation %d: best %.3f, mean %.3f" % [generation, scored[0][0], average / scored.size()])
		TinyMlp.new(mean).save(ProjectSettings.globalize_path(TinyMlp.PATH),
			{"generation": generation, "best_fitness": best_fitness, "method": "cem-self-play"})
	print("saved ", TinyMlp.PATH)
	quit(0)
