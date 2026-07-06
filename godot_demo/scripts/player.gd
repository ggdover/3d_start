extends CharacterBody3D

const MOVE_SPEED := 4.0
const ANIM_BLEND := 0.15
const ARROW_SCENE := preload("res://scenes/arrow.tscn")
## Capsule bottom sits this far above the CharacterBody3D origin (see player.tscn).
const FEET_LOCAL_Y := 0.1
const AIM_PLANE_HEIGHT := 1.0

const ANIM_FILES := {
	"idle": "res://fbx/idle.fbx",
	"run_forward": "res://fbx/run forward.fbx",
	"run_backward": "res://fbx/run backward.fbx",
	"run_left": "res://fbx/run left.fbx",
	"run_right": "res://fbx/run right.fbx",
}

@onready var _model: Node3D = $Model
@onready var _anim_player: AnimationPlayer = _find_animation_player(_model)

var _current_anim: StringName = &""
var _debug_forward: float = 0.0
var _debug_right: float = 0.0
var _debug_label: Label


func _ready() -> void:
	add_to_group("player")
	_align_model_to_floor()
	_load_animations()
	_debug_label = get_tree().root.get_node_or_null("Main/UI/AnimDebug") as Label
	_face_mouse()
	_play_animation(&"idle")
	_update_debug_label()
	await get_tree().physics_frame
	_snap_to_terrain()


func _align_model_to_floor() -> void:
	var model_root: Node3D = _model.get_child(0) as Node3D
	if model_root == null:
		return
	var lowest_y := INF
	for mesh: MeshInstance3D in _find_mesh_instances(_model):
		var aabb: AABB = mesh.get_aabb()
		var bottom: float = (mesh.global_transform * aabb.position).y
		lowest_y = min(lowest_y, bottom)
	if lowest_y != INF and abs(lowest_y) > 0.01:
		_model.position.y -= lowest_y


func _find_mesh_instances(node: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		result.append(node)
	for child: Node in node.get_children():
		result.append_array(_find_mesh_instances(child))
	return result


func _physics_process(_delta: float) -> void:
	_face_mouse()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if input_dir.length() > 0.1:
		var direction := _screen_relative_direction(input_dir)
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		_play_animation(_animation_for_movement(direction))
	else:
		velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED)
		velocity.z = move_toward(velocity.z, 0.0, MOVE_SPEED)
		_debug_forward = 0.0
		_debug_right = 0.0
		_play_animation(&"idle")

	move_and_slide()
	_snap_to_terrain()
	_ensure_animation_playing()
	_update_debug_label()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		_fire_arrow()


func _fire_arrow() -> void:
	var aim_point := _mouse_aim_point()
	var spawn := Vector3(global_position.x, global_position.y + AIM_PLANE_HEIGHT, global_position.z)
	var aim := aim_point - spawn
	aim.y = 0.0
	if aim.length_squared() < 0.01:
		aim = Vector3(-_model.global_transform.basis.z.x, 0.0, -_model.global_transform.basis.z.z)
	aim = aim.normalized()
	spawn += aim * 0.5

	var arrow: Area3D = ARROW_SCENE.instantiate()
	get_parent().add_child(arrow)
	arrow.setup(spawn, aim)


func _snap_to_terrain() -> void:
	var terrain := get_tree().get_first_node_in_group("terrain")
	if terrain and terrain.has_method("get_height_at"):
		var ground_y: float = terrain.get_height_at(global_position.x, global_position.z)
		global_position.y = ground_y - FEET_LOCAL_Y


func _face_mouse() -> void:
	var target := _mouse_aim_point()
	var face := target - global_position
	face.y = 0.0
	if face.length_squared() < 0.01:
		return
	face = face.normalized()
	_model.rotation.y = atan2(face.x, face.z)


## Project the mouse cursor onto a flat horizontal plane at chest height.
## This matches what you see on screen in an isometric view (unlike terrain raycasts).
func _mouse_aim_point() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position + Vector3.FORWARD

	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := cam.project_ray_origin(mouse_pos)
	var ray_dir := cam.project_ray_normal(mouse_pos)
	var plane_y := global_position.y + AIM_PLANE_HEIGHT
	var plane := Plane(Vector3.UP, plane_y)
	var hit: Variant = plane.intersects_ray(ray_origin, ray_dir)
	if hit != null:
		return hit as Vector3

	var flat := Vector3(ray_dir.x, 0.0, ray_dir.z)
	if flat.length_squared() > 0.001:
		return global_position + flat.normalized() * 20.0
	return global_position + Vector3.FORWARD * 20.0


func _screen_relative_direction(input: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y).normalized()

	var basis := cam.global_transform.basis
	var screen_up := Vector3(basis.z.x, 0.0, basis.z.z)
	var screen_right := Vector3(basis.x.x, 0.0, basis.x.z)
	if screen_up.length_squared() > 0.0001:
		screen_up = screen_up.normalized()
	if screen_right.length_squared() > 0.0001:
		screen_right = screen_right.normalized()
	return (screen_right * input.x + screen_up * input.y).normalized()


func _animation_for_movement(move_dir: Vector3) -> StringName:
	var char_forward := Vector3(-_model.global_transform.basis.z.x, 0.0, -_model.global_transform.basis.z.z)
	var char_right := Vector3(_model.global_transform.basis.x.x, 0.0, _model.global_transform.basis.x.z)
	if char_forward.length_squared() < 0.0001:
		return &"idle"
	char_forward = char_forward.normalized()
	char_right = char_right.normalized()

	var forward_amt := move_dir.dot(char_forward)
	var right_amt := move_dir.dot(char_right)
	_debug_forward = forward_amt
	_debug_right = right_amt

	# Diagonals use whichever axis is stronger (forward/back vs strafe).
	if abs(forward_amt) >= abs(right_amt):
		if forward_amt > 0.25:
			return &"run_backward"
		if forward_amt < -0.25:
			return &"run_forward"
	else:
		if right_amt > 0.25:
			return &"run_left"
		if right_amt < -0.25:
			return &"run_right"
	return &"idle"


func _update_debug_label() -> void:
	if _debug_label == null:
		return
	_debug_label.text = "Animation: %s\nRelative move  forward: %+.2f  right: %+.2f" % [
		String(_current_anim), _debug_forward, _debug_right,
	]


func _play_animation(name: StringName) -> void:
	var path := StringName("locomotion/" + String(name))
	if not _anim_player.has_animation(path):
		return

	var changed := _current_anim != name
	if changed:
		_current_anim = name
		_anim_player.play(path, ANIM_BLEND)
	elif not _anim_player.is_playing():
		_anim_player.play(path, 0.0)


func _ensure_animation_playing() -> void:
	if _current_anim.is_empty():
		return
	var path := StringName("locomotion/" + String(_current_anim))
	if _anim_player.has_animation(path) and not _anim_player.is_playing():
		_anim_player.play(path, 0.0)


func _load_animations() -> void:
	var library := AnimationLibrary.new()

	for anim_name: String in ANIM_FILES:
		var animation := _extract_animation(ANIM_FILES[anim_name])
		if animation:
			_strip_root_motion(animation)
			animation.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(StringName(anim_name), animation)
		else:
			push_warning("Missing animation: %s" % anim_name)

	if _anim_player.has_animation_library(&"locomotion"):
		_anim_player.remove_animation_library(&"locomotion")
	_anim_player.add_animation_library(&"locomotion", library)


func _strip_root_motion(animation: Animation) -> void:
	for i in range(animation.get_track_count() - 1, -1, -1):
		if animation.track_get_type(i) != Animation.TYPE_POSITION_3D:
			continue
		var track_path := str(animation.track_get_path(i))
		if "mixamorig_Hips" in track_path:
			animation.remove_track(i)


func _extract_animation(path: String) -> Animation:
	var scene: PackedScene = load(path)
	if scene == null:
		return null

	var instance := scene.instantiate()
	var source_player := _find_animation_player(instance)
	var result: Animation = null

	if source_player:
		for lib_name: String in source_player.get_animation_library_list():
			var lib := source_player.get_animation_library(lib_name)
			for anim_name: String in lib.get_animation_list():
				result = lib.get_animation(anim_name).duplicate()
				break
			if result:
				break

	instance.free()
	return result


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node
	for child: Node in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null
