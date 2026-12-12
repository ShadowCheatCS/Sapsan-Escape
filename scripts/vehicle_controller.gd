extends VehicleBody3D
## Mobile-friendly arcade vehicle controller. Attach four VehicleWheel3D nodes.
@export var engine_power := 220.0
@export var brake_power := 34.0
@export var steering_limit := 0.48
@export var steering_response := 3.2
@export var traction_assist := 0.65
var throttle_input := 0.0
var brake_input := 0.0
var steering_input := 0.0
var handbrake := false

func set_controls(throttle: float, brake_value: float, steering_value: float, handbrake_pressed := false) -> void:
    throttle_input = clampf(throttle, -1.0, 1.0)
    brake_input = clampf(brake_value, 0.0, 1.0)
    steering_input = clampf(steering_value, -1.0, 1.0)
    handbrake = handbrake_pressed

func _physics_process(delta: float) -> void:
    engine_force = throttle_input * engine_power
    brake = maxf(brake_input * brake_power, 0.0)
    if handbrake:
        brake = brake_power * 1.8
    steering = move_toward(steering, steering_input * steering_limit, steering_response * delta)
    var local_velocity := global_transform.basis.inverse() * linear_velocity
    var speed := linear_velocity.length()
    if speed > 8.0:
        var assist := clampf((speed - 8.0) / 22.0, 0.0, 1.0) * traction_assist
        local_velocity.x = move_toward(local_velocity.x, 0.0, assist * delta * speed * 0.8)
        linear_velocity = global_transform.basis * local_velocity
