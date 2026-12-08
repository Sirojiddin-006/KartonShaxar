extends SceneTree
## Counts visible GeometryInstance3D nodes and mesh surfaces in a built match, grouped by owner
## (draw-call hunting): godot --headless --path . --script res://tools/scene_census.gd

func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for index in range(3):
		await process_frame
	game.build_match(27019)
	await process_frame
	var counts := {}
	var surfaces := {}
	walk(game, counts, surfaces)
	var keys := counts.keys()
	keys.sort_custom(func(a, b) -> bool: return counts[a] > counts[b])
	for key in keys:
		print("CENSUS %5d nodes %5d surfaces  %s" % [counts[key], surfaces[key], key])
	quit()


func walk(node: Node, counts: Dictionary, surfaces: Dictionary) -> void:
	if node is GeometryInstance3D and node.visible:
		var owner_name := describe(node)
		counts[owner_name] = counts.get(owner_name, 0) + 1
		var surface_count := 1
		if node is MeshInstance3D and node.mesh != null:
			surface_count = node.mesh.get_surface_count()
		surfaces[owner_name] = surfaces.get(owner_name, 0) + surface_count
	for child in node.get_children():
		walk(child, counts, surfaces)


func describe(node: Node) -> String:
	var kind := node.get_class()
	var parent := node.get_parent()
	var chain := ""
	for depth in range(3):
		if parent == null:
			break
		var script = parent.get_script()
		var label: String = script.resource_path.get_file() if script != null else parent.get_class() + ":" + String(parent.name).left(14)
		chain += "<" + label
		parent = parent.get_parent()
	if node is MultiMeshInstance3D and node.has_meta("kind"):
		kind += "(kind %d)" % node.get_meta("kind")
	return kind + chain
