extends "res://tools/bot_arena.gd"
## Bots alone play a few core rounds: they must reach sites, plant, throw utility and finish rounds.

var failures := 0


func expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		printerr(label)


func run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	options["level"] = "2"
	# 10 rounds, not 6: with early wipes a short series sometimes saw no plant at all.
	var report := await play_series(1, 10)
	# The match may end early once a side reaches the series target (e.g. 7:2 after 9 rounds).
	expect(report["rounds"] >= game.SERIES_TARGET and report["rounds"] <= 10, "Bots finish rounds")
	expect(report["plants"] >= 1, "Attacking bots carry the core to a site and plant it")
	expect(report["throws"] >= 1, "Bots throw utility")
	expect(report["posts"] >= 1, "Bots take lane posts")
	expect(report["round_time"] / report["rounds"] < 104.0, "Rounds are decided before the clock runs out")
	print("Bot smoke test failures: ", failures, "  ", JSON.stringify(report))
	quit(1 if failures else 0)
