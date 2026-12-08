extends SceneTree
## Godot --headless --path . --script res://tests/mapgen_smoke.gd [-- --seeds=1000]

const StreetLayout := preload("res://scripts/street_layout.gd")

var failures := 0


func _initialize() -> void:
	var count := 1000
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--seeds="):
			count = int(argument.get_slice("=", 1))
	var signatures := {}
	var fallbacks := 0
	var retries := 0
	var lane_counts := {2: 0, 3: 0}
	var link_types := [0, 0, 0, 0]
	var times: Array[float] = []
	var worst_balance := 0.0
	for index in range(count):
		var seed_value := 10007 + index * 7919
		var started := Time.get_ticks_usec()
		var layout := StreetLayout.new(seed_value)
		times.append((Time.get_ticks_usec() - started) / 1000.0)
		if layout.used_fallback:
			fallbacks += 1
			continue
		retries += layout.attempt
		lane_counts[layout.lane_count] += 1
		for link in layout.links:
			link_types[link["type"]] += 1
		signatures[layout.signature] = signatures.get(layout.signature, 0) + 1
		worst_balance = maxf(worst_balance, layout.balance())
		expect(layout.problems.is_empty(), "Seed %d is valid" % seed_value)
		expect(layout.sites.size() == 4, "Seed %d has two sites per half" % seed_value)
		expect(layout.spawns[0].size() == 5 and layout.spawns[1].size() == 5, "Five spawns per team")
		check_posts(layout, seed_value)
		check_closed_links(layout, seed_value)
	check_determinism()
	check_fallback()
	times.sort()
	var p95: float = times[int(times.size() * 0.95)]
	var unique := signatures.size()
	print("Maps: %d  unique: %d  duplicates: %d  fallbacks: %d  retries: %d" % [count, unique,
		count - fallbacks - unique, fallbacks, retries])
	print("Lanes 2/3: %d/%d  links street/gate/crawl/bridge: %s" % [lane_counts[2], lane_counts[3], link_types])
	print("Generation p95: %.1f ms  worst balance: %.3f" % [p95, worst_balance])
	expect(fallbacks <= count * 0.02, "At most 2% of seeds fall back")
	expect(p95 < 1000.0, "95% of maps generate in under a second")
	expect(worst_balance <= 0.10, "Shortest centre routes differ by at most 10%")
	expect(link_types[1] > 0 and link_types[2] > 0 and link_types[3] > 0, "All connector types appear")
	print("Mapgen smoke test failures: ", failures)
	quit(1 if failures else 0)


func expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)


## A closed panel or a raised bridge must not be walkable at ground level, whatever kind its cells
## ended up with (sites are carved after the connectors).
func check_closed_links(layout: StreetLayout, seed_value: int) -> void:
	for link in layout.gates + layout.bridges:
		var cells: Array = link["cells"]
		var a := layout.point_at_cell(cells[0])
		var b := layout.point_at_cell(cells[1])
		if a >= 0 and b >= 0 and layout.waypoints.are_points_connected(a, b):
			expect(false, "Seed %d: closed link %s is walkable at ground level" % [seed_value, str(cells)])


func check_posts(layout: StreetLayout, seed_value: int) -> void:
	expect(layout.posts.size() >= 2 and layout.posts.size() % 2 == 0, "Seed %d has mirrored lane posts" % seed_value)
	for post in layout.posts:
		var mirrored := StreetLayout.mirror(post["cell"])
		expect(layout.posts.any(func(other: Dictionary) -> bool: return other["cell"] == mirrored),
			"Seed %d: post %s has a mirrored twin" % [seed_value, post["cell"]])
		expect(post["point"].length() > 8.0, "Seed %d: posts stand outside the centre" % seed_value)
	for item in layout.gates + layout.bridges:
		expect(item.get("post", -1) >= 0 and item["post"] < layout.posts.size(), "Seed %d: every panel/bridge has a key post" % seed_value)


func check_determinism() -> void:
	for seed_value in [27018, 27019, 27020, 123456789012]:
		var first := StreetLayout.new(seed_value)
		var second := StreetLayout.new(seed_value)
		expect(first.signature == second.signature and first.cells == second.cells,
			"Seed %d rebuilds the same map" % seed_value)


func check_fallback() -> void:
	var fallback := StreetLayout.new(StreetLayout.FALLBACK_SEED)
	expect(fallback.problems.is_empty() and not fallback.used_fallback, "The fallback seed is valid on its own")
