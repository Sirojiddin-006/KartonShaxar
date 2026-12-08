extends Node3D

const Workshop := preload("res://scripts/workshop.gd")
const SKIN_SHADER := preload("res://scripts/cardboard_object.gdshader")
const MERGED_SHADER := preload("res://scripts/cardboard_merged.gdshader")
const BOARD_ALBEDO := preload("res://assets/textures/cardboard_albedo.png")
## Paper and cardboard surfaces of the GLBs get the fibre texture; plastic, steel, water and glass
## keep their Blender materials.
const SKINNED := ["Kraft cardboard", "Cut cardboard", "Cream paper liner", "Brown packing tape"]

## One textured copy per Blender material, shared by every weapon instance.
static var skins: Dictionary = {}
## Single-surface copies of the GLB meshes for `lite` models, by item index, and their material.
static var merged: Dictionary = {}
static var merged_material: ShaderMaterial

var pulse_origin: Node3D
## Bounds of the weapon mesh in this node's space (models face -Z).
var bounds := AABB()
## Height of the sight line in this node's space: the top of the gun (front sight post, or the
## tank on the water pistols), or the scope eyepiece. Aiming puts it just under the eye line.
var sight_height := 0.0
static var sight_heights: Dictionary = {}


## `lite` (bots, dropped guns): one surface and one draw call instead of one per Blender material
## (9-10); the first-person gun keeps every material.
func build(item_index: int, lite := true) -> void:
	var model: PackedScene = Workshop.item_at(item_index)["model"]
	var visual := model.instantiate()
	var mesh := visual.get_node("FoldedCardboard") as MeshInstance3D
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pulse_origin = visual.get_node("PulseOrigin") as Node3D
	bounds = mesh.transform * mesh.get_aabb()
	sight_height = sight_for(item_index, mesh)
	if lite:
		mesh.mesh = merged_mesh(item_index, mesh.mesh)
		mesh.material_override = merged_material
		add_child(visual)
		return
	for surface in range(mesh.mesh.get_surface_count()):
		var original := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
		if original != null and SKINNED.has(original.resource_name):
			mesh.set_surface_override_material(surface, skin_for(original))
	add_child(visual)


static func sight_for(item_index: int, mesh: MeshInstance3D) -> float:
	if sight_heights.has(item_index):
		return sight_heights[item_index]
	var scope := mesh.get_parent().get_node_or_null("ScopeAnchor") as Node3D
	var best: float = scope.position.y if scope != null else (mesh.transform * mesh.get_aabb()).end.y
	sight_heights[item_index] = best
	return best


static func merged_mesh(item_index: int, source: Mesh) -> ArrayMesh:
	if merged.has(item_index):
		return merged[item_index]
	if merged_material == null:
		merged_material = ShaderMaterial.new()
		merged_material.shader = MERGED_SHADER
		merged_material.set_shader_parameter("board_albedo", BOARD_ALBEDO)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for surface in range(source.get_surface_count()):
		var arrays := source.surface_get_arrays(surface)
		var original := source.surface_get_material(surface) as BaseMaterial3D
		var color := Color(0.8, 0.6, 0.4, 1.0)
		if original != null:
			color = original.albedo_color
			color.a = 1.0 if SKINNED.has(original.resource_name) else 0.0
		var offset := vertices.size()
		var surface_vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		vertices.append_array(surface_vertices)
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
		for index in range(surface_vertices.size()):
			colors.append(color)
		var surface_indices = arrays[Mesh.ARRAY_INDEX]
		if surface_indices == null or surface_indices.is_empty():
			surface_indices = range(surface_vertices.size())
		for index in surface_indices:
			indices.append(index + offset)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	merged[item_index] = result
	return result


static func skin_for(original: BaseMaterial3D) -> ShaderMaterial:
	var key := original.resource_name + original.albedo_color.to_html()
	if not skins.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = SKIN_SHADER
		skin.set_shader_parameter("tint", original.albedo_color)
		skin.set_shader_parameter("board_albedo", BOARD_ALBEDO)
		skin.set_shader_parameter("roughness", original.roughness)
		skin.set_shader_parameter("repeat_metres", 0.3 if original.resource_name == "Brown packing tape" else 0.45)
		skins[key] = skin
	return skins[key]
