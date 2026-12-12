extends Node3D
## Streamed 5,000 x 5,000 metre world. Load nearby 250m sectors and unload distant ones.
const WORLD_SIZE := 5000.0
const SECTOR_SIZE := 250.0
const LOAD_RADIUS := 2
const UNLOAD_RADIUS := 3
const MAX_SECTORS_PER_FRAME := 2
@export var player_path: NodePath
@export var sector_scene: PackedScene
var player: Node3D
var sectors: Dictionary = {}
var pending: Array[Vector2i] = []
var sector_root: Node3D

func _ready() -> void:
    player = get_node_or_null(player_path) as Node3D
    sector_root = Node3D.new()
    sector_root.name = "StreamedSectors"
    add_child(sector_root)

func _process(_delta: float) -> void:
    if not is_instance_valid(player):
        return
    var center := _sector_for(player.global_position)
    for z in range(center.y - LOAD_RADIUS, center.y + LOAD_RADIUS + 1):
        for x in range(center.x - LOAD_RADIUS, center.x + LOAD_RADIUS + 1):
            var c := Vector2i(x, z)
            if x >= 0 and z >= 0 and x < 20 and z < 20 and not sectors.has(c) and not pending.has(c):
                pending.append(c)
    for key in sectors.keys():
        var c: Vector2i = key
        if abs(c.x - center.x) > UNLOAD_RADIUS or abs(c.y - center.y) > UNLOAD_RADIUS:
            sectors[c].queue_free()
            sectors.erase(c)
    for i in range(mini(MAX_SECTORS_PER_FRAME, pending.size())):
        _create_sector(pending.pop_front())

func _sector_for(pos: Vector3) -> Vector2i:
    return Vector2i(floori((pos.x + WORLD_SIZE * 0.5) / SECTOR_SIZE), floori((pos.z + WORLD_SIZE * 0.5) / SECTOR_SIZE))

func _create_sector(c: Vector2i) -> void:
    if sectors.has(c):
        return
    var node: Node3D
    if sector_scene:
        node = sector_scene.instantiate() as Node3D
    else:
        node = Node3D.new()
        var ground := MeshInstance3D.new()
        var mesh := PlaneMesh.new()
        mesh.size = Vector2(SECTOR_SIZE, SECTOR_SIZE)
        ground.mesh = mesh
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.20, 0.30, 0.19)
        mat.roughness = 1.0
        ground.material_override = mat
        node.add_child(ground)
    if not node:
        return
    node.name = "Sector_%d_%d" % [c.x, c.y]
    node.position = Vector3(c.x * SECTOR_SIZE - WORLD_SIZE * 0.5, 0, c.y * SECTOR_SIZE - WORLD_SIZE * 0.5)
    sector_root.add_child(node)
    sectors[c] = node
