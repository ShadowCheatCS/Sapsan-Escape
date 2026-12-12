extends CharacterBody3D
## Lightweight pedestrian movement for streamed city sectors.
@export var speed := 1.35
var target := Vector3.ZERO
var timer := 0.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
 rng.randomize()
 target = global_position + Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))

func _physics_process(delta: float) -> void:
 timer -= delta
 if timer <= 0.0 or global_position.distance_to(target) < 1.5:
  timer = rng.randf_range(4.0, 9.0)
  target = global_position + Vector3(rng.randf_range(-24, 24), 0, rng.randf_range(-24, 24))
 var direction := target - global_position
 direction.y = 0
 if direction.length() > 0.1:
  direction = direction.normalized()
  velocity.x = direction.x * speed
  velocity.z = direction.z * speed
  look_at(global_position + direction, Vector3.UP)
 else:
  velocity.x = move_toward(velocity.x, 0, speed * delta)
  velocity.z = move_toward(velocity.z, 0, speed * delta)
 if not is_on_floor():
  velocity.y -= 24.0 * delta
 else:
  velocity.y = -0.1
 move_and_slide()
