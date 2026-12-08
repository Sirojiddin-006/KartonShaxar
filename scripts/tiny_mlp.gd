extends RefCounted
## A tiny fully connected network (inputs → tanh hidden → linear outputs) in plain GDScript.
## Weights are a flat PackedFloat32Array so evolutionary training can perturb them directly.

const INPUTS := 16
const HIDDEN := 20
const OUTPUTS := 4
const PATH := "res://data/bot_weights.json"

var weights := PackedFloat32Array()


static func parameter_count() -> int:
	return INPUTS * HIDDEN + HIDDEN + HIDDEN * OUTPUTS + OUTPUTS


func _init(values := PackedFloat32Array()) -> void:
	weights = values if values.size() == parameter_count() else PackedFloat32Array()


func ready() -> bool:
	return weights.size() == parameter_count()


func forward(inputs: PackedFloat32Array) -> PackedFloat32Array:
	var output := PackedFloat32Array()
	output.resize(OUTPUTS)
	if not ready():
		return output
	var hidden := PackedFloat32Array()
	hidden.resize(HIDDEN)
	var offset := 0
	for h in range(HIDDEN):
		var sum := 0.0
		for i in range(INPUTS):
			sum += weights[offset + h * INPUTS + i] * inputs[i]
		hidden[h] = sum
	offset += INPUTS * HIDDEN
	for h in range(HIDDEN):
		hidden[h] = tanh(hidden[h] + weights[offset + h])
	offset += HIDDEN
	for o in range(OUTPUTS):
		var sum := 0.0
		for h in range(HIDDEN):
			sum += weights[offset + o * HIDDEN + h] * hidden[h]
		output[o] = sum
	offset += HIDDEN * OUTPUTS
	for o in range(OUTPUTS):
		output[o] += weights[offset + o]
	return output


static func load_default():
	var script: GDScript = load("res://scripts/tiny_mlp.gd")
	if not FileAccess.file_exists(PATH):
		return script.new()
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY or not data.has("weights"):
		return script.new()
	return script.new(PackedFloat32Array(data["weights"]))


func save(path: String, meta: Dictionary = {}) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var data := meta.duplicate()
	data["inputs"] = INPUTS
	data["hidden"] = HIDDEN
	data["outputs"] = OUTPUTS
	data["weights"] = Array(weights)
	file.store_string(JSON.stringify(data))
	return OK
