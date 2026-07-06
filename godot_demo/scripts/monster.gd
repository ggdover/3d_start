extends CharacterBody3D

const SPEED := 1.6
## Capsule bottom relative to monster node origin (see monster.tscn).
const FEET_LOCAL_Y := -0.05

@onready var _mesh: MeshInstance3D = $MeshInstance3D

var _player: Node3D


func _ready() -> void:
	add_to_group("monster")
	_player = get_tree().get_first_node_in_group("player")
	_setup_material()


func _setup_material() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.12, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.02, 0.02)
	_mesh.material_override = mat


func _physics_process(_delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group("player")
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	if to_player.length_squared() > 0.05:
		velocity = to_player.normalized() * SPEED
	else:
		velocity = Vector3.ZERO

	move_and_slide()
	_snap_to_terrain()
	look_at(
		Vector3(_player.global_position.x, global_position.y, _player.global_position.z),
		Vector3.UP,
	)


func _snap_to_terrain() -> void:
	var terrain := get_tree().get_first_node_in_group("terrain")
	if terrain and terrain.has_method("get_height_at"):
		var ground_y: float = terrain.get_height_at(global_position.x, global_position.z)
		global_position.y = ground_y - FEET_LOCAL_Y
