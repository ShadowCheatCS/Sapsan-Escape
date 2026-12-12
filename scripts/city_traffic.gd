extends CharacterBody3D
## Lightweight traffic car using a licensed GLB visual and a simple collision body.
@export var speed := 7.0
@export var lane_radius := 92.0
var angle := 0.0
var center := Vector3.ZERO

func _ready() -> void:
    angle = randf() * TAU
    center = global_position
    _build_collision()

func _build_collision() -> void:
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = Vector3(1.9, 1.25, 4.1)
    collision.shape = shape
    collision.position.y = 0.72
    add_child(collision)

func _physics_process(delta: float) -> void:
    angle += (speed / maxf(lane_radius, 1.0)) * delta
    var next_position := center + Vector3(cos(angle) * lane_radius, 0.0, sin(angle) * lane_radius)
    var tangent := Vector3(-sin(angle), 0.0, cos(angle)).normalized()
    velocity.x = tangent.x * speed
    velocity.z = tangent.z * speed
    if not is_on_floor():
        velocity.y -= 24.0 * delta
    else:
        velocity.y = -0.1
    move_and_slide()
    rotation.y = atan2(-tangent.x, -tangent.z)
    # Keep the route stable after minor collision impulses.
    if global_position.distance_to(next_position) > 18.0:
        global_position = next_position
