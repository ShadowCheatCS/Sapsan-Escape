extends CharacterBody3D
## Sidewalk-aware pedestrian wandering for streamed city sectors.
@export var speed := 1.25
var target := Vector3.ZERO
var timer := 0.0
var rng := RandomNumberGenerator.new()
var sidewalk_axis := 0
var sidewalk_lane := 0.0

func _ready() -> void:
 rng.randomize()
 sidewalk_axis = rng.randi_range(0, 1)
 sidewalk_lane = [-14.0, 14.0][rng.randi_range(0, 1)]
 _choose_target()

func _choose_target() -> void:
 timer = rng.randf_range(3.0, 7.0)
 if sidewalk_axis == 0:
  target = Vector3(sidewalk_lane, 0.0, global_position.z + rng.randf_range(-24.0, 24.0))
 else:
  target = Vector3(global_position.x + rng.randf_range(-24.0, 24.0), 0.0, sidewalk_lane)

func _physics_process(delta: float) -> void:
 timer -= delta
 if timer <= 0.0 or global_position.distance_to(target) < 1.4:
  if rng.randf() < 0.22:
   sidewalk_axis = 1 - sidewalk_axis
   sidewalk_lane = [-14.0, 14.0][rng.randi_range(0, 1)]
  _choose_target()
 var direction := target - global_position
 direction.y = 0.0
 if direction.length() > 0.1:
  direction = direction.normalized()
  velocity.x = direction.x * speed
  velocity.z = direction.z * speed
  look_at(global_position + direction, Vector3.UP)
 else:
  velocity.x = move_toward(velocity.x, 0.0, speed * delta)
  velocity.z = move_toward(velocity.z, 0.0, speed * delta)
 if not is_on_floor():
  velocity.y -= 24.0 * delta
 else:
  velocity.y = -0.1
 move_and_slide()
