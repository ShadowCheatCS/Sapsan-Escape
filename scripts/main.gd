extends Node3D

enum Phase { APARTMENT, STATION, TRAIN, FOREST, BUNKER, OTHER_TRAIN, DEAD }

var phase: Phase = Phase.APARTMENT
var world_root: Node3D
var scenery_root: Node3D
var tb_node: Node3D
var player: CharacterBody3D
var camera: Camera3D
var move_axis := Vector2.ZERO
var look_delta := Vector2.ZERO
var yaw := 0.0
var pitch := -0.08
var speed_kmh := 80.0
var stopped_time := 0.0
var threat := 0.0
var pantograph_down := false
var pantograph_shaking := false
var pantograph_frame: Node3D
var rope_visual: MeshInstance3D
var rope_mesh: ImmediateMesh
var rope_fixed := false
var mask_owned := false
var mask_in_hand := false
var mask_worn := false
var current_car := 1
var player_on_train := false
var forest_bunker_x := 0.0
var transfer_train_pos := Vector3(32, 0, -16)
var running := false
var dragging_joystick := false
var joystick_origin := Vector2.ZERO
var joystick_touch := -1
var look_touch := -1
var ui: Control
var status_label: Label
var speed_slider: HSlider
var action_button: Button
var panto_button: Button
var rope_button: Button
var car_button: Button
var forest_button: Button
var transfer_button: Button
var shake_button: Button
var mask_stow_button: Button
var left_button: Button
var right_button: Button
var run_button: Button
var interact_button: Button
var jump_button: Button
var joystick_base: Panel
var joystick_knob: Panel
var action_hold := false
var world_time := 0.0
var rng := RandomNumberGenerator.new()

const WALK_SPEED := 5.2
const RUN_SPEED := 9.0
const TRAIN_LENGTH := 28.0

func _ready() -> void:
    rng.randomize()
    _make_world_root()
    _make_player()
    _make_ui()
    _build_phase()

func _process(delta: float) -> void:
    world_time += delta
    if phase == Phase.TRAIN:
        if is_instance_valid(scenery_root) and speed_kmh > 1.0:
            scenery_root.position.z = fposmod(scenery_root.position.z + minf(speed_kmh / 800.0, 35.0) * delta, 70.0) - 35.0
        if speed_kmh <= 1.0:
            stopped_time += delta
            threat = minf(1.0, threat + delta * 0.012)
        else:
            stopped_time = maxf(0.0, stopped_time - delta * 0.7)
            threat = maxf(0.0, threat - delta * 0.004)
        if stopped_time > 10.0:
            threat = minf(1.0, threat + delta * 0.035)
        if threat >= 1.0:
            _set_phase(Phase.DEAD)
    elif phase == Phase.FOREST:
        threat = maxf(0.0, threat - delta * 0.006)
    _update_hud()

func _physics_process(delta: float) -> void:
    if not is_instance_valid(player) or phase == Phase.DEAD:
        return
    var forward := -camera.global_transform.basis.z
    var right := camera.global_transform.basis.x
    forward.y = 0.0
    right.y = 0.0
    forward = forward.normalized()
    right = right.normalized()
    var direction := (right * move_axis.x + forward * -move_axis.y).normalized()
    var move_speed := RUN_SPEED if running else WALK_SPEED
    if phase == Phase.TRAIN:
        move_speed *= 0.78
    player.velocity.x = direction.x * move_speed
    player.velocity.z = direction.z * move_speed
    if not player.is_on_floor():
        player.velocity.y -= 22.0 * delta
    else:
        player.velocity.y = -0.1
    player.move_and_slide()
    if phase == Phase.TRAIN and player_on_train:
        player.global_position.x = clampf(player.global_position.x, -2.2, 2.2)
        player.global_position.z = clampf(player.global_position.z, -19.0, 19.0)
    if phase == Phase.TRAIN and rope_fixed:
        if not is_instance_valid(rope_visual):
            rope_mesh = ImmediateMesh.new()
            rope_visual = MeshInstance3D.new()
            rope_visual.mesh = rope_mesh
            rope_visual.material_override = _mat(Color(0.08, 0.07, 0.06), 0.9)
            world_root.add_child(rope_visual)
        rope_mesh.clear_surfaces()
        rope_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
        rope_mesh.surface_add_vertex(player.global_position + Vector3(0, 1.25, 0))
        rope_mesh.surface_add_vertex(Vector3(0, 4.25, -13))
        rope_mesh.surface_end()
    if is_instance_valid(pantograph_frame):
        if pantograph_shaking:
            pantograph_frame.rotation.z = sin(world_time * 7.0) * 0.24
        else:
            pantograph_frame.rotation.z = lerp_angle(pantograph_frame.rotation.z, -0.85 if pantograph_down else 0.0, delta * 3.0)
    if phase == Phase.FOREST and is_instance_valid(tb_node):
        var chase := player.global_position - tb_node.global_position
        chase.y = 0.0
        if chase.length() > 0.1:
            tb_node.global_position += chase.normalized() * (6.8 if not mask_worn else 3.2) * delta
        if tb_node.global_position.distance_to(player.global_position) < 1.35:
            _set_phase(Phase.DEAD)
    if look_delta.length() > 0.0:
        yaw -= look_delta.x * 0.004
        pitch = clampf(pitch - look_delta.y * 0.003, -1.15, 1.15)
        player.rotation.y = yaw
        camera.rotation.x = pitch
        look_delta = Vector2.ZERO

func _make_world_root() -> void:
    world_root = Node3D.new()
    world_root.name = "GeneratedWorld"
    add_child(world_root)

func _make_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.36
    capsule.height = 1.75
    var collider := CollisionShape3D.new()
    collider.shape = capsule
    collider.position.y = 0.88
    player.add_child(collider)
    camera = Camera3D.new()
    camera.position = Vector3(0, 1.58, 0)
    camera.current = true
    camera.fov = 78.0
    player.add_child(camera)
    var arm_l := MeshInstance3D.new()
    var arm_mesh_l := BoxMesh.new()
    arm_mesh_l.size = Vector3(0.18, 0.48, 0.2)
    arm_l.mesh = arm_mesh_l
    arm_l.position = Vector3(-0.34, -0.42, -0.55)
    arm_l.material_override = _mat(Color(0.16, 0.24, 0.34))
    camera.add_child(arm_l)
    var arm_r := MeshInstance3D.new()
    var arm_mesh_r := BoxMesh.new()
    arm_mesh_r.size = Vector3(0.18, 0.48, 0.2)
    arm_r.mesh = arm_mesh_r
    arm_r.position = Vector3(0.34, -0.42, -0.55)
    arm_r.material_override = _mat(Color(0.16, 0.24, 0.34))
    camera.add_child(arm_r)
    add_child(player)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui = Control.new()
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(ui)
    status_label = Label.new()
    status_label.position = Vector2(24, 18)
    status_label.add_theme_font_size_override("font_size", 22)
    status_label.add_theme_color_override("font_color", Color.WHITE)
    ui.add_child(status_label)
    speed_slider = HSlider.new()
    speed_slider.min_value = 0
    speed_slider.max_value = 10000000
    speed_slider.step = 1
    speed_slider.value = speed_kmh
    speed_slider.position = Vector2(360, 24)
    speed_slider.size = Vector2(540, 34)
    speed_slider.value_changed.connect(_on_speed_changed)
    ui.add_child(speed_slider)
    joystick_base = Panel.new()
    joystick_base.position = Vector2(58, 500)
    joystick_base.size = Vector2(148, 148)
    joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_base.add_theme_stylebox_override("panel", _joystick_style(Color(0.08, 0.13, 0.18, 0.42), Color(0.65, 0.78, 0.86, 0.72)))
    ui.add_child(joystick_base)
    joystick_knob = Panel.new()
    joystick_knob.size = Vector2(64, 64)
    joystick_knob.position = Vector2(42, 42)
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_knob.add_theme_stylebox_override("panel", _joystick_style(Color(0.35, 0.58, 0.72, 0.88), Color(0.82, 0.92, 1.0, 0.95)))
    joystick_base.add_child(joystick_knob)
    joystick_base.visible = false
    run_button = _add_button("БЕГ", Vector2(24, 440), Vector2(100, 46), _toggle_run)
    jump_button = _add_button("ПРЫЖОК", Vector2(820, 600), Vector2(140, 80), _jump)
    run_button.position = Vector2(850, 520)
    interact_button = _add_button("ВЗАИМОДЕЙСТВИЕ", Vector2(1000, 600), Vector2(250, 76), _interact)
    panto_button = _add_button("ОПУСТИТЬ ПАНТОГРАФ", Vector2(970, 500), Vector2(280, 58), _toggle_pantograph)
    panto_button.pressed.disconnect(_toggle_pantograph)
    panto_button.button_down.connect(_set_pantograph_down.bind(true))
    panto_button.button_up.connect(_set_pantograph_down.bind(false))
    rope_button = _add_button("ПРИВЯЗАТЬ ВЕРЁВКУ", Vector2(970, 430), Vector2(280, 58), _toggle_rope)
    car_button = _add_button("СМЕНИТЬ ВАГОН", Vector2(970, 360), Vector2(280, 58), _next_car)
    forest_button = _add_button("УБЕЖАТЬ В ЛЕС", Vector2(970, 220), Vector2(280, 58), _go_forest)
    transfer_button = _add_button("ПРЫГНУТЬ НА ДРУГОЙ ПОЕЗД", Vector2(970, 150), Vector2(280, 58), _jump_train)
    left_button = _add_button("ВЛЕВО", Vector2(970, 290), Vector2(130, 54), _move_left)
    right_button = _add_button("ВПРАВО", Vector2(1120, 290), Vector2(130, 54), _move_right)
    _refresh_ui()

func _add_button(text_value: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> Button:
    var b := Button.new()
    b.text = text_value
    b.position = pos
    b.size = dimensions
    b.add_theme_font_size_override("font_size", 17)
    b.add_theme_color_override("font_color", Color.WHITE)
    b.add_theme_stylebox_override("normal", _button_style(Color(0.055, 0.13, 0.21, 0.9)))
    b.add_theme_stylebox_override("hover", _button_style(Color(0.08, 0.28, 0.42, 0.98)))
    b.pressed.connect(callback)
    ui.add_child(b)
    return b

func _joystick_style(fill: Color, outline: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = outline
    style.set_border_width_all(3)
    style.set_corner_radius_all(80)
    return style

func _button_style(color_value: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color_value
    style.border_color = Color(0.25, 0.67, 0.88, 1)
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 8
    style.content_margin_right = 8
    return style

func _clear_world() -> void:
    for child in world_root.get_children():
        child.queue_free()

func _build_phase() -> void:
    _clear_world()
    _add_lighting()
    player.velocity = Vector3.ZERO
    yaw = 0.0
    pitch = -0.08
    player.rotation = Vector3.ZERO
    camera.rotation.x = pitch
    match phase:
        Phase.APARTMENT:
            _build_apartment()
            player.global_position = Vector3(0, 0.02, 4)
        Phase.STATION:
            _build_station()
            player.global_position = Vector3(-7, 0.02, 5)
        Phase.TRAIN:
            _build_train()
            player.global_position = Vector3(0, 4.1, -13)
        Phase.FOREST:
            _build_forest()
            player.global_position = Vector3(-8, 0.02, 0)
        Phase.BUNKER:
            _build_bunker()
            player.global_position = Vector3(0, 0.02, 4)
        Phase.OTHER_TRAIN:
            _build_other_train()
            player.global_position = Vector3(0, 4.1, -13)
        Phase.DEAD:
            _build_dead()
    _refresh_ui()

func _set_phase(next_phase: Phase) -> void:
    phase = next_phase
    if phase != Phase.TRAIN:
        player_on_train = false
    _build_phase()

func _add_lighting() -> void:
    var env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_mat := ProceduralSkyMaterial.new()
    sky_mat.sky_top_color = Color(0.12, 0.28, 0.48)
    sky_mat.sky_horizon_color = Color(0.62, 0.73, 0.78)
    sky.sky_material = sky_mat
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.62, 0.68, 0.75)
    environment.ambient_light_energy = 0.65
    env.environment = environment
    world_root.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    world_root.add_child(sun)

func _mat(color_value: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
    var m := StandardMaterial3D.new()
    m.albedo_color = color_value
    m.roughness = roughness
    m.metallic = metallic
    return m

func _box(parent: Node3D, pos: Vector3, size: Vector3, color_value: Color, collision := true, metallic := 0.0) -> MeshInstance3D:
    var body: Node3D = parent
    if collision:
        var static_body := StaticBody3D.new()
        static_body.position = pos
        parent.add_child(static_body)
        var mesh_instance := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = size
        mesh_instance.mesh = mesh
        mesh_instance.material_override = _mat(color_value, 0.75, metallic)
        static_body.add_child(mesh_instance)
        var shape_node := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = size
        shape_node.shape = shape
        static_body.add_child(shape_node)
        return mesh_instance
    var mesh_instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    mesh_instance.material_override = _mat(color_value, 0.75, metallic)
    body.add_child(mesh_instance)
    return mesh_instance

func _cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color_value: Color) -> void:
    var mesh_instance := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh_instance.mesh = mesh
    mesh_instance.position = pos
    mesh_instance.material_override = _mat(color_value, 0.65, 0.15)
    parent.add_child(mesh_instance)

func _floor(color_value: Color, dimensions := Vector3(70, 0.5, 70)) -> void:
    _box(world_root, Vector3(0, -0.3, 0), dimensions, color_value)

func _build_apartment() -> void:
    _floor(Color(0.32, 0.29, 0.26), Vector3(12, 0.5, 12))
    _box(world_root, Vector3(0, 2.0, -5.8), Vector3(12, 4, 0.35), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(-5.8, 2.0, 0), Vector3(0.35, 4, 12), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(5.8, 2.0, 0), Vector3(0.35, 4, 12), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(0, 2.0, 5.8), Vector3(12, 4, 0.35), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(-2.2, 0.6, -1.2), Vector3(3.2, 1.1, 1.7), Color(0.23, 0.19, 0.17))
    _box(world_root, Vector3(2.5, 1.1, -3.0), Vector3(2.2, 2.2, 0.12), Color(0.15, 0.27, 0.36), false)
    _box(world_root, Vector3(0, 1.35, 5.55), Vector3(1.7, 2.7, 0.18), Color(0.24, 0.13, 0.08), false)
    _label3d("КВАРТИРА", Vector3(-2.0, 3.1, -5.4), 0.35, Color.WHITE)
    _box(world_root, Vector3(0, 0.12, 5.15), Vector3(2.0, 0.2, 0.2), Color(0.85, 0.7, 0.3), false)

func _build_station() -> void:
    _floor(Color(0.22, 0.24, 0.26), Vector3(100, 0.5, 30))
    _box(world_root, Vector3(0, 5, -12), Vector3(100, 0.5, 4), Color(0.22, 0.29, 0.34), false)
    for i in range(18):
        var x := -45.0 + float(i) * 5.3
        _box(world_root, Vector3(x, 2.5, -10), Vector3(0.22, 5, 0.22), Color(0.12, 0.16, 0.19), false)
    _build_train_model(Vector3(0, 0.25, -2.0), false)
    _box(world_root, Vector3(-7, 0.3, 4), Vector3(1.4, 0.6, 1.4), Color(0.65, 0.66, 0.67))
    _make_ladder(Vector3(3.25, 0.0, -2.0))
    _label3d("ВОКЗАЛ • ПЛАТФОРМА", Vector3(-10, 4, -10), 0.42, Color.WHITE)

func _make_ladder(pos: Vector3) -> void:
    for side in [-1, 1]:
        var rail := MeshInstance3D.new()
        var rail_mesh := BoxMesh.new()
        rail_mesh.size = Vector3(0.12, 4.2, 0.12)
        rail.mesh = rail_mesh
        rail.position = pos + Vector3(float(side) * 0.65, 1.9, 0)
        rail.rotation.z = -0.12
        rail.material_override = _mat(Color(0.42, 0.46, 0.49), 0.45, 0.75)
        world_root.add_child(rail)
    for rung in range(9):
        var step := MeshInstance3D.new()
        var step_mesh := BoxMesh.new()
        step_mesh.size = Vector3(1.35, 0.09, 0.1)
        step.mesh = step_mesh
        step.position = pos + Vector3(0, 0.35 + float(rung) * 0.43, 0)
        step.material_override = _mat(Color(0.52, 0.55, 0.57), 0.4, 0.7)
        world_root.add_child(step)

func _build_train() -> void:
    _floor(Color(0.16, 0.18, 0.19), Vector3(100, 0.5, 100))
    _build_train_model(Vector3.ZERO, true)
    _build_forest_backdrop()
    _build_escape_area()
    _label3d("САПСАН • КРЫША", Vector3(-7, 6.0, -2.8), 0.4, Color.WHITE)
    player_on_train = true

func _build_train_model(origin: Vector3, roof_walkable: bool) -> void:
    var train := Node3D.new()
    train.position = origin
    world_root.add_child(train)
    var shell_color := Color(0.79, 0.82, 0.83)
    for car in range(3):
        var z := float(car) * 13.0 - 13.0
        _box(train, Vector3(0, 2.0, z), Vector3(5.6, 3.4, 12.5), shell_color)
        _box(train, Vector3(0, 3.77, z), Vector3(5.5, 0.18, 12.3), Color(0.69, 0.73, 0.75))
        for side in [-1, 1]:
            for win in range(4):
                _box(train, Vector3(float(side) * 2.82, 2.55, z - 4.5 + float(win) * 2.8), Vector3(0.08, 0.85, 1.65), Color(0.08, 0.23, 0.34), false)
        _box(train, Vector3(0, 0.25, z - 6.2), Vector3(5.4, 0.28, 0.35), Color(0.68, 0.04, 0.08), false)
        for side in [-1, 1]:
            for wheel in range(2):
                _cylinder(train, Vector3(float(side) * 2.15, 0.5, z - 3.8 + float(wheel) * 7.2), 0.58, 0.34, Color(0.09, 0.1, 0.11))
    _box(train, Vector3(0, 2.0, -20.0), Vector3(5.7, 3.0, 1.5), Color(0.76, 0.8, 0.82))
    var nose := MeshInstance3D.new()
    var nose_mesh := SphereMesh.new()
    nose_mesh.radius = 2.7
    nose_mesh.height = 3.2
    nose.mesh = nose_mesh
    nose.scale = Vector3(1.0, 0.62, 1.35)
    nose.position = Vector3(0, 2.0, -20.7)
    nose.material_override = _mat(Color(0.82, 0.85, 0.86), 0.35, 0.08)
    train.add_child(nose)
    _box(train, Vector3(0, 3.83, -13.0), Vector3(1.2, 0.22, 4.0), Color(0.14, 0.16, 0.18), false, 0.6)
    if roof_walkable:
        _box(train, Vector3(0, 4.0, 0), Vector3(5.4, 0.16, 38), Color(0.67, 0.7, 0.72), true)
        pantograph_frame = Node3D.new()
        pantograph_frame.position = Vector3(0, 4.12, -13.0)
        train.add_child(pantograph_frame)
        _box(pantograph_frame, Vector3(-0.65, 0.35, 0), Vector3(0.14, 0.8, 0.14), Color(0.13, 0.14, 0.15), false, 0.8)
        _box(pantograph_frame, Vector3(0.65, 0.35, 0), Vector3(0.14, 0.8, 0.14), Color(0.13, 0.14, 0.15), false, 0.8)
        _box(pantograph_frame, Vector3(0, 0.78, 0), Vector3(1.5, 0.12, 0.14), Color(0.12, 0.13, 0.14), false, 0.8)
        _box(pantograph_frame, Vector3(0, 1.15, 0), Vector3(2.2, 0.08, 0.12), Color(0.08, 0.09, 0.1), false, 0.6)

func _build_forest_backdrop() -> void:
    scenery_root = Node3D.new()
    world_root.add_child(scenery_root)
    for i in range(50):
        var x := rng.randf_range(-45, 45)
        var z := rng.randf_range(-35, 35)
        if absf(x) < 8 and absf(z) < 8:
            continue
        _tree(Vector3(x, 0, z), rng.randf_range(0.8, 1.5))

func _tree(pos: Vector3, scale_value: float) -> void:
    var tree_parent: Node3D = scenery_root if is_instance_valid(scenery_root) else world_root
    _cylinder(tree_parent, pos + Vector3(0, 2.0 * scale_value, 0), 0.28 * scale_value, 4.0 * scale_value, Color(0.24, 0.15, 0.08))
    var crown := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 1.8 * scale_value
    mesh.height = 3.4 * scale_value
    crown.mesh = mesh
    crown.position = pos + Vector3(0, 4.0 * scale_value, 0)
    crown.material_override = _mat(Color(0.07 + rng.randf() * 0.05, 0.22 + rng.randf() * 0.1, 0.1), 1.0)
    tree_parent.add_child(crown)

func _build_forest() -> void:
    _floor(Color(0.19, 0.24, 0.13), Vector3(110, 0.5, 110))
    _build_forest_backdrop()
    forest_bunker_x = rng.randf_range(13.0, 29.0)
    _box(world_root, Vector3(forest_bunker_x, 0.0, 0), Vector3(8, 0.25, 8), Color(0.24, 0.27, 0.27))
    _box(world_root, Vector3(forest_bunker_x, 2.0, -3.9), Vector3(8, 4, 0.25), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x - 3.9, 2.0, 0), Vector3(0.25, 4, 8), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x + 3.9, 2.0, 0), Vector3(0.25, 4, 8), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x - 2.45, 2.0, 3.9), Vector3(3.1, 4, 0.25), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x + 2.45, 2.0, 3.9), Vector3(3.1, 4, 0.25), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x, 4.0, 0), Vector3(8, 0.25, 8), Color(0.19, 0.22, 0.21))
    _box(world_root, Vector3(forest_bunker_x + 1.0, 0.85, -1.5), Vector3(0.9, 0.12, 0.65), Color(0.18, 0.22, 0.16), false)
    _box(world_root, Vector3(forest_bunker_x + 1.0, 1.25, -1.5), Vector3(0.55, 0.45, 0.45), Color(0.08, 0.12, 0.08), false)
    _label3d("УБЕЖИЩЕ", Vector3(forest_bunker_x - 2, 4.5, 3.4), 0.28, Color.WHITE)
    _label3d("ПРОТИВОГАЗ", Vector3(forest_bunker_x - 0.3, 2.0, -1.5), 0.22, Color.WHITE)
    if mask_worn:
        _build_train_model(transfer_train_pos, true)
        _label3d("ПОЕЗД НА СТАНЦИИ", transfer_train_pos + Vector3(-5, 6, 0), 0.34, Color.WHITE)
    _spawn_tb(Vector3(-16, 0, -5))

func _build_escape_area() -> void:
    forest_bunker_x = rng.randf_range(18.0, 30.0)
    _box(world_root, Vector3(forest_bunker_x, 1.2, 0), Vector3(6, 2.4, 6), Color(0.28, 0.31, 0.3))
    _box(world_root, Vector3(forest_bunker_x, 1.2, 3.08), Vector3(2.2, 2.2, 0.12), Color(0.035, 0.045, 0.05), false)
    _box(world_root, Vector3(forest_bunker_x, 2.5, 0), Vector3(6.4, 0.3, 6.4), Color(0.19, 0.22, 0.21), false)
    _label3d("УБЕЖИЩЕ", Vector3(forest_bunker_x - 2, 3.0, 3.4), 0.28, Color.WHITE)
    _spawn_tb(Vector3(-16, 0, -5))

func _spawn_tb(pos: Vector3) -> void:
    var monster := Node3D.new()
    monster.name = "TB"
    tb_node = monster
    monster.position = pos
    world_root.add_child(monster)
    _box(monster, Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.55), Color(0.12, 0.12, 0.14), false)
    _cylinder(monster, Vector3(0, 2.2, 0), 0.42, 0.75, Color(0.48, 0.45, 0.4))
    _box(monster, Vector3(0, 2.15, -0.32), Vector3(0.48, 0.13, 0.06), Color(0.8, 0.08, 0.04), false)
    _box(monster, Vector3(-0.62, 1.25, 0), Vector3(0.28, 1.0, 0.3), Color(0.11, 0.11, 0.13), false)
    _box(monster, Vector3(0.62, 1.25, 0), Vector3(0.28, 1.0, 0.3), Color(0.11, 0.11, 0.13), false)
    _box(monster, Vector3(-0.23, -0.08, 0), Vector3(0.28, 0.65, 0.32), Color(0.08, 0.08, 0.1), false)
    _box(monster, Vector3(0.23, -0.08, 0), Vector3(0.28, 0.65, 0.32), Color(0.08, 0.08, 0.1), false)
    for eye_x in [-0.13, 0.13]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.07
        eye_mesh.height = 0.14
        eye.mesh = eye_mesh
        eye.position = Vector3(eye_x, 2.25, -0.39)
        eye.material_override = _mat(Color(1.0, 0.04, 0.015), 0.2, 0.0)
        monster.add_child(eye)

func _build_bunker() -> void:
    _floor(Color(0.12, 0.13, 0.14), Vector3(24, 0.5, 24))
    _box(world_root, Vector3(0, 2.5, -8), Vector3(20, 5, 0.5), Color(0.27, 0.29, 0.3))
    _box(world_root, Vector3(-9.8, 2.5, 0), Vector3(0.5, 5, 16), Color(0.27, 0.29, 0.3))
    _box(world_root, Vector3(9.8, 2.5, 0), Vector3(0.5, 5, 16), Color(0.27, 0.29, 0.3))
    _box(world_root, Vector3(0, 2.5, 8), Vector3(20, 5, 0.5), Color(0.27, 0.29, 0.3))
    _box(world_root, Vector3(0, 4.9, 0), Vector3(20, 0.3, 16), Color(0.18, 0.2, 0.21))
    _box(world_root, Vector3(5, 1.0, -2), Vector3(1.0, 0.12, 0.7), Color(0.18, 0.22, 0.16), false)
    _box(world_root, Vector3(5, 1.35, -2), Vector3(0.65, 0.5, 0.5), Color(0.08, 0.12, 0.08), false)
    _label3d("ПРОТИВОГАЗ", Vector3(3.2, 2.1, -2), 0.28, Color.WHITE)
    _label3d("БОМБОУБЕЖИЩЕ", Vector3(-4, 3.7, -7.5), 0.4, Color.WHITE)

func _build_other_train() -> void:
    _floor(Color(0.18, 0.2, 0.21), Vector3(100, 0.5, 100))
    _build_train_model(Vector3.ZERO, true)
    _label3d("ДРУГОЙ ПОЕЗД • ТЫ СБИЛ ТБ СО СЛЕДА", Vector3(-12, 6, -5), 0.34, Color(0.55, 1.0, 0.65))
    threat = 0.0

func _build_dead() -> void:
    _floor(Color(0.07, 0.04, 0.05), Vector3(30, 0.5, 30))
    _label3d("ТБ ПОЙМАЛ ТЕБЯ", Vector3(-5, 3, -5), 0.75, Color(1.0, 0.12, 0.1))

func _label3d(text_value: String, pos: Vector3, scale_value: float, color_value: Color) -> void:
    var label := Label3D.new()
    label.text = text_value
    label.position = pos
    label.font_size = 48
    label.pixel_size = 0.004 * scale_value / 0.4
    label.modulate = color_value
    label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    world_root.add_child(label)

func _refresh_ui() -> void:
    speed_slider.visible = phase == Phase.TRAIN
    panto_button.visible = phase == Phase.TRAIN
    rope_button.visible = phase == Phase.TRAIN
    car_button.visible = phase == Phase.TRAIN
    forest_button.visible = phase == Phase.STATION
    transfer_button.visible = phase == Phase.TRAIN and speed_kmh > 120.0
    left_button.visible = phase == Phase.STATION or phase == Phase.FOREST
    right_button.visible = left_button.visible
    run_button.visible = phase == Phase.FOREST
    jump_button.visible = phase != Phase.DEAD
    interact_button.visible = phase != Phase.DEAD
    interact_button.text = _context_action()
    if phase == Phase.DEAD:
        interact_button.text = "РЕСТАРТ"
    panto_button.text = "ПАНТОГРАФ ОПУЩЕН" if pantograph_down else "ОПУСТИТЬ ПАНТОГРАФ"
    rope_button.text = "ВЕРЁВКА ЗАКРЕПЛЕНА" if rope_fixed else "ПРИВЯЗАТЬ ВЕРЁВКУ"
    car_button.text = "ВАГОН %d/3 • СМЕНИТЬ" % current_car
    speed_slider.value = speed_kmh
    _update_hud()

func _context_action() -> String:
    match phase:
        Phase.APARTMENT: return "ВЫЙТИ К ВОКЗАЛУ"
        Phase.STATION: return "ЗАЛЕЗТЬ НА САПСАН"
        Phase.TRAIN: return "СЛЕЗТЬ С ПОЕЗДА"
        Phase.FOREST:
            if mask_worn:
                return "ПРЫГНУТЬ НА ДРУГОЙ ПОЕЗД" if player.global_position.distance_to(transfer_train_pos) < 10.0 else "БЕЖАТЬ К ДРУГОМУ ПОЕЗДУ"
            return "ВОЙТИ В БУНКЕР" if player.global_position.distance_to(Vector3(forest_bunker_x, 0, 0)) < 6.5 else "БЕЖАТЬ К УКРЫТИЮ"
        Phase.BUNKER:
            if not mask_owned:
                return "ВЗЯТЬ ПРОТИВОГАЗ" if player.global_position.distance_to(Vector3(forest_bunker_x + 1.0, 0, -1.5)) < 3.5 else "ПОДОЙТИ К ПРОТИВОГАЗУ"
            if not mask_in_hand: return "ВЗЯТЬ В РУКУ"
            if not mask_worn: return "НАДЕТЬ ПРОТИВОГАЗ"
            return "ВЫЙТИ ИЗ БУНКЕРА"
        Phase.OTHER_TRAIN: return "ПОБЕГ УДАЛСЯ"
        Phase.DEAD: return "НАЧАТЬ ЗАНОВО"
    return "ДЕЙСТВИЕ"

func _interact() -> void:
    match phase:
        Phase.APARTMENT:
            if player.global_position.distance_to(Vector3(0, 0, 5.15)) < 3.5:
                _set_phase(Phase.STATION)
            else:
                status_label.text = "Подойди к входной двери!"
        Phase.STATION:
            if player.global_position.distance_to(Vector3(3.25, 0, -2.0)) < 5.0:
                speed_kmh = 80.0
                stopped_time = 0.0
                threat = 0.0
                current_car = 1
                _set_phase(Phase.TRAIN)
            else:
                status_label.text = "Найди лестницу у поезда и подойди к ней!"
        Phase.TRAIN:
            if speed_kmh <= 1.0:
                phase = Phase.FOREST
                player_on_train = false
                running = true
                player.global_position = Vector3(3.8, 4.0, -13.0)
                status_label.text = "СПУСКАЙСЯ С САПСАНА И БЕГИ! ТБ УЖЕ ПРЕСЛЕДУЕТ ТЕБЯ"
            else:
                status_label.text = "Сначала останови поезд!"
        Phase.FOREST:
            if mask_worn:
                if player.global_position.distance_to(transfer_train_pos) < 4.5:
                    phase = Phase.OTHER_TRAIN
                    threat = 0.0
                    status_label.text = "ТЫ ПЕРЕПРЫГНУЛ НА СОСЕДНИЙ ПОЕЗД!"
                else:
                    status_label.text = "Подойди вплотную к соседнему поезду и прыгни."
                else:
                    status_label.text = "Беги к поезду на станции!"
            elif player.global_position.distance_to(Vector3(forest_bunker_x, 0, 0)) < 7.0:
                phase = Phase.BUNKER
                status_label.text = "Ты внутри убежища. Найди противогаз на полке."
            else:
                status_label.text = "Бункер впереди — беги к нему!"
        Phase.BUNKER:
            if not mask_owned:
                if player.global_position.distance_to(Vector3(forest_bunker_x + 1.0, 0, -1.5)) < 3.5:
                    mask_owned = true
                else:
                    status_label.text = "Противогаз на полке справа!"
            elif not mask_in_hand:
                mask_in_hand = true
            elif not mask_worn:
                mask_worn = true
                mask_in_hand = false
                _build_train_model(transfer_train_pos, true)
                _label3d("СОСЕДНИЙ ПОЕЗД", transfer_train_pos + Vector3(-5, 6, 0), 0.34, Color.WHITE)
            else:
                phase = Phase.FOREST
                status_label.text = "Выходи из убежища и добеги до соседнего поезда!"
        Phase.OTHER_TRAIN:
            status_label.text = "Ты спасся от ТБ!"
        Phase.DEAD:
            _restart_game()
    _refresh_ui()

func _restart_game() -> void:
    speed_kmh = 80.0
    stopped_time = 0.0
    threat = 0.0
    pantograph_down = false
    rope_fixed = false
    mask_owned = false
    mask_in_hand = false
    mask_worn = false
    current_car = 1
    running = false
    _set_phase(Phase.APARTMENT)

func _stow_mask() -> void:
    if phase == Phase.BUNKER and mask_in_hand and not mask_worn:
        mask_in_hand = false
        _refresh_ui()

func _go_forest() -> void:
    if phase == Phase.STATION:
        status_label.text = "Сначала залезь на Сапсан. Сбежать в лес можно будет с остановленного поезда."

func _jump_train() -> void:
    if phase == Phase.FOREST and mask_worn and player.global_position.distance_to(transfer_train_pos) < 4.5:
        phase = Phase.OTHER_TRAIN
        threat = 0.0
        _refresh_ui()

func _toggle_shake() -> void:
    pantograph_shaking = not pantograph_shaking
    shake_button.text = "ОСТАНОВИТЬ РАСКАЧИВАНИЕ" if pantograph_shaking else "РАСКАЧАТЬ ПАНТОГРАФ"

func _set_pantograph_down(is_down: bool) -> void:
    pantograph_down = is_down
    if is_instance_valid(status_label):
        status_label.text = "Пантограф опущен" if pantograph_down else "Пантограф поднят"
    _refresh_ui()

func _toggle_pantograph() -> void:
    _set_pantograph_down(not pantograph_down)

func _toggle_rope() -> void:
    rope_fixed = not rope_fixed
    if not rope_fixed and is_instance_valid(rope_visual):
        rope_visual.queue_free()
        rope_visual = null
        rope_mesh = null
    _refresh_ui()

func _next_car() -> void:
    current_car = current_car % 3 + 1
    player.global_position.z = float(current_car - 2) * 13.0
    status_label.text = "Ты перешёл на вагон %d" % current_car
    _refresh_ui()

func _toggle_run() -> void:
    running = not running
    run_button.text = "БЕГ ВКЛЮЧЁН" if running else "БЕГ"

func _jump() -> void:
    if is_instance_valid(player) and player.is_on_floor():
        player.velocity.y = 8.0
    
func _move_left() -> void:
    move_axis.x = -1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.x = 0.0

func _move_right() -> void:
    move_axis.x = 1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.x = 0.0

func _move_forward() -> void:
    move_axis.y = -1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.y = 0.0

func _move_back() -> void:
    move_axis.y = 1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.y = 0.0

func _on_speed_changed(value: float) -> void:
    speed_kmh = clampf(value, 0.0, 10000000.0)

func _update_hud() -> void:
    if not is_instance_valid(status_label):
        return
    match phase:
        Phase.APARTMENT: status_label.text = "КВАРТИРА • Подойди к двери и выходи на вокзал"
        Phase.STATION: status_label.text = "ВОКЗАЛ • Найди лестницу и залезь на Сапсан"
        Phase.TRAIN:
            status_label.text = "СКОРОСТЬ: %s км/ч   |   ТБ: %d%%   |   ВАГОН %d/3" % [str(int(speed_kmh)), int(threat * 100.0), current_car]
        Phase.FOREST: status_label.text = "ЛЕС • Найди случайное бомбоубежище и спрячься"
        Phase.BUNKER:
            status_label.text = "БОМБОУБЕЖИЩЕ • ПРОТИВОГАЗ: %s" % ("НАДЕТ" if mask_worn else ("В РУКЕ" if mask_in_hand else ("ЕСТЬ" if mask_owned else "НА ПОЛКЕ")))
        Phase.OTHER_TRAIN: status_label.text = "ПЕРЕСАДКА • ТБ потерял твой след"
        Phase.DEAD: status_label.text = "ТЫ ПРОИГРАЛ • Нажми рестарт"

func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            if event.position.x < get_viewport().get_visible_rect().size.x * 0.48:
                joystick_touch = event.index
                joystick_origin = event.position
                dragging_joystick = true
                joystick_base.position = event.position - joystick_base.size * 0.5
                joystick_base.visible = true
                joystick_knob.position = (joystick_base.size - joystick_knob.size) * 0.5
            else:
                look_touch = event.index
        else:
            if event.index == joystick_touch:
                joystick_touch = -1
                dragging_joystick = false
                move_axis = Vector2.ZERO
                joystick_base.visible = false
            if event.index == look_touch:
                look_touch = -1
    elif event is InputEventScreenDrag:
        if event.index == joystick_touch:
            var offset := event.position - joystick_origin
            move_axis = (offset / 58.0).limit_length(1.0)
            var knob_offset := move_axis * 40.0
            joystick_knob.position = (joystick_base.size - joystick_knob.size) * 0.5 + knob_offset
        elif event.index == look_touch:
            look_delta += event.relative
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        look_delta += event.relative
