extends Node3D
## Streams pedestrian instances around the player.
## Assign a licensed humanoid PackedScene in the Inspector; this script never
## substitutes cubes/capsules for missing character art.
@export var player_path: NodePath = NodePath("../Player")
@export var pedestrian_scene: PackedScene
@export var navigation_region_path: NodePath
@export_range(1, 80, 1) var max_pedestrians := 18
@export var spawn_radius := 42.0
@export var despawn_radius := 65.0
@export var spawn_interval := 1.25

var player: Node3D
var navigation_region: NavigationRegion3D
var pedestrians: Array[Node3D] = []
var spawn_clock := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
    rng.randomize()
    player = get_node_or_null(player_path) as Node3D
    navigation_region = get_node_or_null(navigation_region_path) as NavigationRegion3D

func _process(delta: float) -> void:
    if not is_instance_valid(player):
        player = get_node_or_null(player_path) as Node3D
    if not is_instance_valid(player):
        return

    for i in range(pedestrians.size() - 1, -1, -1):
        var npc := pedestrians[i]
        if not is_instance_valid(npc):
            pedestrians.remove_at(i)
            continue
        if npc.global_position.distance_to(player.global_position) > despawn_radius:
            npc.queue_free()
            pedestrians.remove_at(i)

    if pedestrian_scene == null or pedestrians.size() >= max_pedestrians:
        return
    if navigation_region == null or navigation_region.navigation_mesh == null:
        return

    spawn_clock -= delta
    if spawn_clock > 0.0:
        return
    spawn_clock = spawn_interval
    _spawn_pedestrian()

func _spawn_pedestrian() -> void:
    var angle := rng.randf_range(0.0, TAU)
    var distance := rng.randf_range(spawn_radius * 0.55, spawn_radius)
    var candidate := player.global_position + Vector3(cos(angle) * distance, 0.0, sin(angle) * distance)
    var map := navigation_region.get_navigation_map()
    var point := NavigationServer3D.map_get_closest_point(map, candidate)
    if point.distance_to(candidate) > 12.0:
        return

    var instance := pedestrian_scene.instantiate()
    var npc := instance as Node3D
    if npc == null:
        instance.free()
        push_warning("Pedestrian scene root must be Node3D.")
        return
    npc.name = "Pedestrian_%03d" % pedestrians.size()
    add_child(npc)
    npc.global_position = point
    if npc.has_method("set_player_target"):
        npc.call("set_player_target", player)
    pedestrians.append(npc)
