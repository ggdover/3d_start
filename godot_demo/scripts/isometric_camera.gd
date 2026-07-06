extends Camera3D

@export var target_path: NodePath = ^"../Player"
@export var offset := Vector3(10.0, 12.0, 10.0)
@export var look_at_height := 0.9

func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	size = 8.0
	current = true


func _process(_delta: float) -> void:
	var target: Node3D = get_node_or_null(target_path) as Node3D
	if target == null:
		return
	var focus := target.global_position + Vector3(0.0, look_at_height, 0.0)
	global_position = target.global_position + offset
	look_at(focus)
