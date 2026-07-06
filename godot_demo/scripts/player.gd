extends CharacterBody3D

const MOVE_SPEED := 4.0
const ANIM_BLEND := 0.15
## Mixamo run cycles are authored facing +Z; Godot forward is -Z.
const MODEL_YAW_OFFSET := PI

const ANIM_FILES := {
	"idle": "res://fbx/idle.fbx",
	"run_forward": "res://fbx/run forward.fbx",
	"run_backward": "res://fbx/run backward.fbx",
	"run_left": "res://fbx/run left.fbx",
	"run_right": "res://fbx/run right.fbx",
	"run_forward_left": "res://fbx/run forward left.fbx",
	"run_forward_right": "res://fbx/run forward right.fbx",
	"run_backward_left": "res://fbx/run backward left.fbx",
	"run_backward_right": "res://fbx/run backward right.fbx",
}

@onready var _model: Node3D = $Model
@onready var _anim_player: AnimationPlayer = _find_animation_player(_model)

var _current_anim: StringName = &""


func _ready() -> void:
	_align_model_to_floor()
	_load_animations()
	_face_screen_up()
	_play_animation(&"idle")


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
	_face_screen_up()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")

	if input_dir.length() > 0.1:
		var direction := _screen_relative_direction(input_dir)
		velocity.x = direction.x * MOVE_SPEED
		velocity.z = direction.z * MOVE_SPEED
		_play_animation(_animation_for_input(input_dir))
	else:
		velocity.x = move_toward(velocity.x, 0.0, MOVE_SPEED)
		velocity.z = move_toward(velocity.z, 0.0, MOVE_SPEED)
		_play_animation(&"idle")

	move_and_slide()
	_ensure_animation_playing()


func _face_screen_up() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Match movement: +basis.z on XZ is toward the top of the screen.
	var face := Vector3(cam.global_transform.basis.z.x, 0.0, cam.global_transform.basis.z.z)
	if face.length_squared() < 0.001:
		return
	face = face.normalized()
	_model.rotation.y = atan2(face.x, face.z) + MODEL_YAW_OFFSET


func _screen_relative_direction(input: Vector2) -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return Vector3(input.x, 0.0, input.y).normalized()

	var basis := cam.global_transform.basis
	# +basis.z on XZ is toward the top of the screen (old -basis.z went the other way).
	var screen_up := Vector3(basis.z.x, 0.0, basis.z.z)
	var screen_right := Vector3(basis.x.x, 0.0, basis.x.z)
	if screen_up.length_squared() > 0.0001:
		screen_up = screen_up.normalized()
	if screen_right.length_squared() > 0.0001:
		screen_right = screen_right.normalized()
	return (screen_right * input.x + screen_up * input.y).normalized()


func _animation_for_input(input: Vector2) -> StringName:
	var forward := input.y > 0.25
	var backward := input.y < -0.25
	var left := input.x < -0.25
	var right := input.x > 0.25

	if forward and left:
		return &"run_backward_left"
	if forward and right:
		return &"run_backward_right"
	if backward and left:
		return &"run_forward_left"
	if backward and right:
		return &"run_forward_right"
	if forward:
		return &"run_backward"
	if backward:
		return &"run_forward"
	if left:
		return &"run_left"
	if right:
		return &"run_right"
	return &"idle"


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
	# Mixamo root motion lives on the Hips position track; looping it snaps the mesh back.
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
