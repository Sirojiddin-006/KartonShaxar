extends RefCounted
## Groups the arena's static decoration into per-cell MultiMesh tiles plus one ArrayOccluder3D.
## Kinds: FLAT cubes (vertex colour only), BOARD cubes (cardboard shader), TUBE cylinders (cardboard
## shader without cut edges) and DECAL quads (printed ink from the decal atlas).

enum Kind { FLAT, BOARD, TUBE, DECAL }

const CELL_SIZE := 7.0
## Sparse kinds (tubes, decals) use coarser tiles so they do not add hundreds of draw calls.
const SPARSE_CELL_SIZE := 21.0

var cells: Dictionary = {}
var cube := BoxMesh.new()
var tube := CylinderMesh.new()
var quad := QuadMesh.new()
var occluder_vertices := PackedVector3Array()
var occluder_indices := PackedInt32Array()


func _init() -> void:
	tube.top_radius = 0.5
	tube.bottom_radius = 0.5
	tube.height = 1.0
	tube.radial_segments = 12
	tube.rings = 1
	quad.size = Vector2.ONE


func add(transform: Transform3D, color: Color, textured: bool) -> void:
	add_kind(transform, color, Kind.BOARD if textured else Kind.FLAT)


func add_kind(transform: Transform3D, color: Color, kind: Kind) -> void:
	var center := transform.origin
	var size := SPARSE_CELL_SIZE if kind == Kind.TUBE or kind == Kind.DECAL else CELL_SIZE
	var cell := Vector3i(floori(center.x / size), floori(center.z / size), kind)
	if not cells.has(cell):
		cells[cell] = []
	cells[cell].append([transform, color])


## A printed mark: `transform` places a unit quad (its +Z faces out of the surface), `index` is
## the atlas cell and `shade` darkens it a little so repeated marks do not look identical.
func add_decal(transform: Transform3D, index: int, shade: float) -> void:
	add_kind(transform, Color(index, shade, 0.0, 0.0), Kind.DECAL)


func add_occluder(center: Vector3, size: Vector3) -> void:
	var arrays := cube.surface_get_arrays(0)
	var offset := occluder_vertices.size()
	for point: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		occluder_vertices.append(center + point * size * 0.94)
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		occluder_indices.append(index + offset)


func build(parent: Node3D, light_paper: Material) -> Array[MultiMeshInstance3D]:
	var result: Array[MultiMeshInstance3D] = []
	for cell: Vector3i in cells:
		var items: Array = cells[cell]
		var kind: Kind = cell.z as Kind
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = kind != Kind.DECAL
		batch.use_custom_data = kind == Kind.DECAL
		batch.mesh = quad if kind == Kind.DECAL else tube if kind == Kind.TUBE else cube
		batch.instance_count = items.size()
		for index in range(items.size()):
			batch.set_instance_transform(index, items[index][0])
			if kind == Kind.DECAL:
				batch.set_instance_custom_data(index, items[index][1])
			else:
				batch.set_instance_color(index, items[index][1])
		var tile := MultiMeshInstance3D.new()
		tile.multimesh = batch
		tile.material_override = light_paper
		tile.set_meta("kind", kind)
		if kind == Kind.DECAL:
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(tile)
		result.append(tile)
	# Web builds of the engine have no occlusion culling (an occluder only prints a warning there).
	if not occluder_indices.is_empty() and not OS.has_feature("web"):
		var shape := ArrayOccluder3D.new()
		shape.set_arrays(occluder_vertices, occluder_indices)
		var node := OccluderInstance3D.new()
		node.occluder = shape
		parent.add_child(node)
	return result
