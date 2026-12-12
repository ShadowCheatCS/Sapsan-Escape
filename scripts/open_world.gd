extends Node3D
## Runtime sector manager for a 5 km x 5 km world.
## Sector content is supplied by sector_scene; no primitive placeholder geometry is generated.
const WORLD_SIZE := 5000.0
const SECTOR_SIZE := 250.0
const GRID_SIZE := 20
const LOAD_RADIUS := 1
const UNLOAD_RADIUS := 2
const MAX_SECTORS_PER_FRAME := 1

@export var player_path: NodePath = NodePath("../Player")
@export var sector_scene: PackedScene

var player: Node3D
var sectors: Dictionary = {}
var pending: Array[Vector2i] = []
var sector_root: Node3D

func _ready() -> void:
    sector_root = Node3D.new()
    sector_root.name = "StreamedSectors"
    add_child(sector_root)
    _resolve_player()

func _process(_delta: float) -> void:
    if not is_instance_valid(player):
        _resolve_player()
    if not is_instance_valid(player):
        return
    var main_phase = get_parent().get("phase")
    if main_phase != 2:
        for key in sectors.keys():
            sectors[key].queue_free()
        sectors.clear()
        pending.clear()
        return

    var center := _sector_for(player.global_position)
    for z in range(maxi(0, center.y - LOAD_RADIUS), mini(GRID_SIZE, center.y + LOAD_RADIUS + 1)):
        for x in range(maxi(0, center.x - LOAD_RADIUS), mini(GRID_SIZE, center.x + LOAD_RADIUS + 1)):
            var coord := Vector2i(x, z)
            if not sectors.has(coord) and not pending.has(coord):
                pending.append(coord)

    for key in sectors.keys():
        var coord: Vector2i = key
        if absi(coord.x - center.x) > UNLOAD_RADIUS or absi(coord.y - center.y) > UNLOAD_RADIUS:
            sectors[coord].queue_free()
            sectors.erase(coord)

    var count := mini(MAX_SECTORS_PER_FRAME, pending.size())
    for _i in range(count):
        _create_sector(pending.pop_front())

func _resolve_player() -> void:
    if player_path.is_empty():
        return
    player = get_node_or_null(player_path) as Node3D

func _sector_for(pos: Vector3) -> Vector2i:
    return Vector2i(
        floori((pos.x + WORLD_SIZE * 0.5) / SECTOR_SIZE),
        floori((pos.z + WORLD_SIZE * 0.5) / SECTOR_SIZE)
    )

func _create_sector(coord: Vector2i) -> void:
    if sectors.has(coord):
        return
    var node := Node3D.new()
    if sector_scene != null:
        node = sector_scene.instantiate() as Node3D
        if node == null:
            push_warning("Sector scene root must be Node3D.")
            return
    node.name = "Sector_%02d_%02d" % [coord.x, coord.y]
    node.position = Vector3(
        coord.x * SECTOR_SIZE - WORLD_SIZE * 0.5 + SECTOR_SIZE * 0.5,
        0.0,
        coord.y * SECTOR_SIZE - WORLD_SIZE * 0.5 + SECTOR_SIZE * 0.5
    )
    sector_root.add_child(node)
    sectors[coord] = node
