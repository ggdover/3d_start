extends Node3D

const MONSTER_SCENE := preload("res://scenes/monster.tscn")

@export var monster_count := 6
@export var spawn_radius := 14.0


func _ready() -> void:
	_spawn_monsters()


func _spawn_monsters() -> void:
	var terrain: Node = $Terrain
	var monsters_root: Node3D = $Monsters

	for i in monster_count:
		var monster: CharacterBody3D = MONSTER_SCENE.instantiate()
		monsters_root.add_child(monster)

		var angle := (float(i) / float(monster_count)) * TAU + randf_range(-0.2, 0.2)
		var x := cos(angle) * spawn_radius
		var z := sin(angle) * spawn_radius
		var y := 0.0
		if terrain.has_method("get_height_at"):
			y = terrain.get_height_at(x, z)
		monster.global_position = Vector3(x, y - 0.05, z)
