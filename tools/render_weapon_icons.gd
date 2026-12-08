extends SceneTree
## Renders every catalogue item side-on (barrel to the right) as a normal pass and a depth pass for
## tools/textures/build_weapon_icons.py, which turns them into pen-drawn icons. Needs a display.
##   godot --path . --script res://tools/render_weapon_icons.gd -- [--out=/abs/dir]
## Default output: tools/icons/renders/<index>_normal.png and <index>_depth.png.

const Workshop := preload("res://scripts/workshop.gd")
const WeaponModel := preload("res://scripts/weapon_model.gd")
const PASS_SHADER := preload("res://tools/icons/icon_pass.gdshader")
const IMAGE := Vector2i(1024, 512)

var out := ""


func _initialize() -> void:
	out = ProjectSettings.globalize_path("res://tools/icons/renders")
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.get_slice("=", 1)
	call_deferred("run")


func run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var viewport := SubViewport.new()
	viewport.size = IMAGE
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.rotation_degrees.y = 90.0
	viewport.add_child(camera)
	var material := ShaderMaterial.new()
	material.shader = PASS_SHADER
	for index in range(Workshop.KNIFE_INDEX + 1):
		var model := WeaponModel.new()
		viewport.add_child(model)
		model.build(index, true)
		for mesh in model.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = material
		var bounds: AABB = model.bounds
		var center := bounds.get_center()
		var extent := bounds.size
		# Width on screen runs along Z, height along Y; leave a margin for the pen outline.
		camera.size = maxf(extent.y, extent.z * IMAGE.y / IMAGE.x) * 1.16
		camera.position = center + Vector3(extent.x + 2.0, 0, 0)
		camera.near = 0.05
		camera.far = extent.x + 4.0
		material.set_shader_parameter("near_depth", 2.0)
		material.set_shader_parameter("depth_range", maxf(extent.x, 0.05))
		for pass_index in range(2):
			material.set_shader_parameter("mode", pass_index)
			for frame in range(3):
				await process_frame
			await RenderingServer.frame_post_draw
			var image := viewport.get_texture().get_image()
			image.save_png(out.path_join("%02d_%s.png" % [index, ["normal", "depth"][pass_index]]))
		print("icon ", index, " ", Workshop.item_at(index)["title"])
		model.queue_free()
		await process_frame
	quit(0)
