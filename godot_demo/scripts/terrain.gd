extends StaticBody3D

@export var terrain_size := 40.0
@export var grid_points := 65

@onready var _mesh_instance: MeshInstance3D = $MeshInstance3D
@onready var _collision: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("terrain")
	var mesh := _create_mesh()
	_mesh_instance.mesh = mesh
	_setup_material()
	_collision.shape = mesh.create_trimesh_shape()


func get_height_at(x: float, z: float) -> float:
	return _sample_height(x, z)


func _sample_height(x: float, z: float) -> float:
	# Gentle rolling hills — keeps gameplay readable from the isometric camera.
	return (
		sin(x * 0.14) * cos(z * 0.11) * 0.7
		+ sin(x * 0.28 + z * 0.22) * 0.2
	)


func _setup_material() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_mesh_instance.material_override = mat


func _create_mesh() -> ArrayMesh:
	var half := terrain_size * 0.5
	var step := terrain_size / float(grid_points - 1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for z in range(grid_points - 1):
		for x in range(grid_points - 1):
			var x0 := -half + float(x) * step
			var z0 := -half + float(z) * step
			var x1 := x0 + step
			var z1 := z0 + step
			var p00 := Vector3(x0, _sample_height(x0, z0), z0)
			var p10 := Vector3(x1, _sample_height(x1, z0), z0)
			var p01 := Vector3(x0, _sample_height(x0, z1), z1)
			var p11 := Vector3(x1, _sample_height(x1, z1), z1)
			_add_triangle(st, p00, p10, p01)
			_add_triangle(st, p10, p11, p01)

	st.generate_normals()
	return st.commit()


func _height_color(height: float) -> Color:
	var t := clampf((height + 0.2) / 1.2, 0.0, 1.0)
	var low := Color(0.42, 0.62, 0.32)
	var high := Color(0.58, 0.52, 0.36)
	return low.lerp(high, t)


func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var center_y := (a.y + b.y + c.y) / 3.0
	var col := _height_color(center_y)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)
