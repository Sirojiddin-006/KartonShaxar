extends SubViewport
## The figure on the right of the workshop (CS-style buy menu): a cardboard fighter in the
## player's team colour holding the hovered item and turning slowly. It lives in its own world
## and renders only while the workshop is open, so it costs nothing in a round.

const ActorBody := preload("res://scripts/actor_body.gd")
const WeaponModel := preload("res://scripts/weapon_model.gd")
const RESOLUTION := Vector2i(360, 480)

var stage: Node3D
var body: ActorBody
var gun: WeaponModel
var shown_index := -2
var built_for: Object = null
var built_team := -1
var turn := 0.0


func _init() -> void:
	size = RESOLUTION
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_2X
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func _ready() -> void:
	var camera := Camera3D.new()
	camera.fov = 30.0
	add_child(camera)
	camera.look_at_from_position(Vector3(0.55, 1.25, -3.6), Vector3(0, 0.92, 0))
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 150, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#fff4e2")
	environment.ambient_light_energy = 0.75
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	stage = Node3D.new()
	add_child(stage)


## Called every frame while the workshop is open: holds `index` (-1: empty hands).
func show_item(game, index: int, delta: float) -> void:
	if built_for != game.arena or built_team != game.player.team:
		rebuild(game)
	if index != shown_index:
		shown_index = index
		if is_instance_valid(gun):
			gun.queue_free()
		gun = null
		if index >= 0:
			gun = WeaponModel.new()
			stage.add_child(gun)
			gun.build(index)
			body.attach_gun(gun)
	turn += delta
	# A slow sway around three-quarter view, the way a figure on a turntable is shown.
	stage.rotation.y = 0.5 + sin(turn * 0.6) * 0.55
	# The figure wears what the player has bought.
	body.set_armor(game.workshop.vest > 0, game.workshop.helmet > 0, false)
	body.animate(delta, Vector3.ZERO, false, 0.0)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func idle() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED


func rebuild(game) -> void:
	if is_instance_valid(body):
		body.queue_free()
	gun = null
	shown_index = -2
	built_for = game.arena
	built_team = game.player.team
	body = ActorBody.new()
	stage.add_child(body)
	body.build(game.arena, game.arena.TEAM[built_team], built_team)
