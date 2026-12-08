extends RefCounted
## Neural action selection for one bot (Demo 0.9+, stage 1 of the "bots think with a network" plan).
## A small MLP (inputs → tanh hidden → one score per BotBrain.Action) replaces the hand-written
## utility scores in bot_brain.decide. Only the choice is learned: aim, paths, reaction and the
## difficulty profiles stay hand-made. Actions the situation does not allow are masked out.
## Weights: data/action_weights.json, first cloned from the rule scorer (tools/train_actions.py),
## then improved by self-play (tools/train_parallel.py --target=action).

const PATH := "res://data/action_weights.json"
const ACTIONS := 8
const FEATURES := 17
const INPUTS := FEATURES + ACTIONS
const HIDDEN := 24
const OUTPUTS := ACTIONS

var weights := PackedFloat32Array()


static func parameter_count() -> int:
	return INPUTS * HIDDEN + HIDDEN + HIDDEN * OUTPUTS + OUTPUTS


func _init(values := PackedFloat32Array()) -> void:
	weights = values if values.size() == parameter_count() else PackedFloat32Array()


func ready() -> bool:
	return weights.size() == parameter_count()


static func load_file(path: String):
	var script: GDScript = load("res://scripts/action_net.gd")
	if not FileAccess.file_exists(path):
		return script.new()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("weights"):
		return script.new()
	return script.new(PackedFloat32Array(data["weights"]))


func forward(inputs: PackedFloat32Array) -> PackedFloat32Array:
	var output := PackedFloat32Array()
	output.resize(OUTPUTS)
	var hidden := PackedFloat32Array()
	hidden.resize(HIDDEN)
	var bias_offset := INPUTS * HIDDEN
	for h in range(HIDDEN):
		var sum: float = weights[bias_offset + h]
		var row := h * INPUTS
		for i in range(INPUTS):
			if inputs[i] != 0.0:
				sum += weights[row + i] * inputs[i]
		hidden[h] = tanh(sum)
	var out_offset := bias_offset + HIDDEN
	var out_bias := out_offset + HIDDEN * OUTPUTS
	for o in range(OUTPUTS):
		var sum: float = weights[out_bias + o]
		var row := out_offset + o * HIDDEN
		for h in range(HIDDEN):
			sum += weights[row + h] * hidden[h]
		output[o] = sum
	return output


## The situation as numbers, all roughly in [0, 1]. `current` is the action the bot is doing now
## (one-hot), so the network can learn to stick with it instead of flip-flopping.
static func features(actor, brain, profile: Dictionary, team_brain, perception, visible: bool,
		noise: Dictionary, death: Dictionary, holding: bool, throw_ready: bool, seek_blocked: bool) -> PackedFloat32Array:
	var game = actor.game
	var data := PackedFloat32Array()
	data.resize(INPUTS)
	data[0] = actor.hp / float(actor.MAX_HP)
	data[1] = actor.ammo_ratio()
	data[2] = 1.0 if visible else 0.0
	data[3] = minf(actor.position.distance_to(brain.target.position) / 30.0, 1.0) if visible else 1.0
	data[4] = 1.0 if brain.memory_in > 0.0 else 0.0
	data[5] = 0.0 if death.is_empty() else 1.0
	data[6] = 0.0 if noise.is_empty() else clampf(float(noise["loudness"]), 0.0, 1.0)
	data[7] = 1.0 if not noise.is_empty() and noise["kind"] == "step" else 0.0
	data[8] = 1.0 if holding else 0.0
	data[9] = 1.0 if throw_ready else 0.0
	data[10] = 1.0 if seek_blocked else 0.0
	var mates := 0
	for other in game.actors:
		if other != actor and other.alive and other.team == actor.team and other.position.distance_to(actor.position) < 10.0:
			mates += 1
	data[11] = mates / 4.0
	var enemies := 0
	for point in perception.known_enemies():
		if point.distance_to(actor.position) < 26.0:
			enemies += 1
	data[12] = minf(enemies / 5.0, 1.0)
	data[13] = profile["caution"]
	data[14] = (1.0 if game.core.attackers() == actor.team else 0.0) if game.mode == game.Mode.CORE else 0.5
	data[15] = clampf(game.round_remaining / maxf(1.0, float(game.round_time())), 0.0, 1.0)
	data[16] = 1.0
	data[FEATURES + int(brain.action)] = 1.0
	return data
