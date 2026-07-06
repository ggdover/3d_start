extends Area3D

const SPEED := 14.0
const LIFETIME := 2.5

var _direction := Vector3.FORWARD
var _time := 0.0


func setup(origin: Vector3, direction: Vector3) -> void:
	global_position = origin
	_direction = direction.normalized()
	if _direction.length_squared() < 0.001:
		_direction = Vector3.FORWARD
	global_basis = Basis.looking_at(_direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	global_position += _direction * SPEED * delta
	_time += delta
	if _time >= LIFETIME:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("monster"):
		body.queue_free()
		queue_free()
