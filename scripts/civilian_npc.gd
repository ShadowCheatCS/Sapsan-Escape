extends CharacterBody3D
## Pedestrian AI: wander using NavigationAgent3D and flee from nearby player.
enum State { WANDER, FLEE }
@export var walk_speed := 1.7
@export var flee_speed := 3.8
@export var player_path: NodePath
@export var navigation_path: NodePath
var state := State.WANDER
var player: Node3D
var agent: NavigationAgent3D
var destination_timer := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
    rng.randomize()
    player = get_node_or_null(player_path) as Node3D
    agent = get_node_or_null(navigation_path) as NavigationAgent3D
    _pick_destination()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(agent):
        return
    destination_timer -= delta
    if is_instance_valid(player):
        var distance := global_position.distance_to(player.global_position)
        if distance < 8.0:
            state = State.FLEE
            agent.target_position = global_position + (global_position - player.global_position).normalized() * 22.0
        elif state == State.FLEE and distance > 20.0:
            state = State.WANDER
            _pick_destination()
    if destination_timer <= 0.0 and state == State.WANDER:
        _pick_destination()
    if agent.is_navigation_finished():
        velocity.x = move_toward(velocity.x, 0.0, 5.0 * delta)
        velocity.z = move_toward(velocity.z, 0.0, 5.0 * delta)
    else:
        var direction := (agent.get_next_path_position() - global_position).normalized()
        var speed := flee_speed if state == State.FLEE else walk_speed
        velocity.x = direction.x * speed
        velocity.z = direction.z * speed
        if Vector2(direction.x, direction.z).length() > 0.1:
            look_at(global_position + Vector3(direction.x, 0, direction.z), Vector3.UP)
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    else:
        velocity.y = -0.1
    move_and_slide()

func _pick_destination() -> void:
    if not is_instance_valid(agent):
        return
    destination_timer = rng.randf_range(4.0, 10.0)
    agent.target_position = global_position + Vector3(rng.randf_range(-18, 18), 0, rng.randf_range(-18, 18))

## Runtime hooks used by PedestrianSpawner.
func set_player_target(target: Node3D) -> void:
    player = target

func set_navigation_agent(target: NavigationAgent3D) -> void:
    agent = target
