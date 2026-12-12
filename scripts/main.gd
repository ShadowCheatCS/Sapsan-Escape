extends Node3D

enum Phase { LOBBY, APARTMENT, TOWN, HOUSE, STATION, TRAIN, FOREST, BUNKER, OTHER_TRAIN, DEAD }

var phase: Phase = Phase.LOBBY
var selected_train := 0
var selected_map := 0
var graphics_level := 0
var resolution_mode := 0
var render_distance_mode := 0
var return_door_position := Vector3.ZERO
var material_cache: Dictionary = {}
var return_position := Vector3.ZERO
var door_pivot: Node3D
var door_pivots: Array[Node3D] = []
var active_door: Node3D
var door_opening := false
var guards: Array[Node3D] = []
var train_root: Node3D
var train_moving := false
var guard_alert := false
var lobby_title: Label
var lobby_start: Button
var lobby_train: Button
var lobby_map: Button
var lobby_settings: Button
var lobby_resolution: Button
var lobby_graphics: Button
var lobby_back: Button
var lobby_render_distance: Button
var lobby_settings_open := false
var train_names := ["САПСАН", "ЛАСТОЧКА", "ЭЛЕКТРИЧКА", "ЧС7", "ГРУЗОВОЙ", "МЕТРО", "ПАРОВОЗ", "ДИЗЕЛЬ-ПОЕЗД"]
var train_top_speeds := [300.0, 160.0, 120.0, 160.0, 90.0, 100.0, 80.0, 120.0]
var world_root: Node3D
var scenery_root: Node3D
var tb_node: Node3D
var player: CharacterBody3D
var camera: Camera3D
var move_axis := Vector2.ZERO
var look_delta := Vector2.ZERO
var yaw := 0.0
var pitch := 0.16
var speed_kmh := 80.0
var target_speed_kmh := 80.0
var door_open := false
var door_angle := 0.0
var stopped_time := 0.0
var route_distance := 0.0
var station_stop_active := false
var station_stop_timer := 0.0
var station_stop_index := 0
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
var run_button: Button
var interact_button: Button
var jump_button: Button
var joystick_base: Panel
var joystick_knob: Panel
var action_hold := false
var jump_requested := false
var world_time := 0.0
var rng := RandomNumberGenerator.new()
var cash_rubles := 250
var inventory_items: Array[String] = ["Складной нож"]
var house_loot_positions: Array[Vector3] = []
var house_loot_taken: Array[bool] = []
var current_house_id := -1
var building_serial := 0
var shop_item_index := 0
var shop_items := [{"name":"Фонарик","price":80},{"name":"Монтировка","price":140},{"name":"Аптечка","price":180},{"name":"Охотничий нож","price":220},{"name":"Рюкзак","price":300}]

const WALK_SPEED := 5.2
const RUN_SPEED := 9.0
const TRAIN_LENGTH := 28.0
const TRAIN_MODEL_FILES := ["red-high-speed-train.glb", "commuter-electric-train.glb", "diesel-passenger-railcar.glb", "blue-freight-diesel-locomotive.glb", "blue-freight-diesel-locomotive.glb", "blue-metro-train-car.glb", "red-steam-locomotive.glb", "diesel-passenger-railcar.glb"]
const TRAIN_ROOF_HEIGHTS := [4.05, 3.28, 2.98, 3.36, 3.36, 3.49, 4.96, 2.98]

func _ready() -> void:
    rng.randomize()
    _make_world_root()
    _make_player()
    _make_ui()
    get_viewport().scaling_3d_scale = 0.75
    phase = Phase.LOBBY
    _build_phase()

func _process(delta: float) -> void:
    world_time += delta
    for door in door_pivots:
        if is_instance_valid(door):
            var open_now: bool = door.get_meta("open", false)
            door.rotation.y = move_toward(door.rotation.y, 1.42 if open_now else 0.0, delta * 3.2)
    if phase == Phase.TOWN or phase == Phase.HOUSE or phase == Phase.STATION:
        _refresh_context_button()
    if phase == Phase.TRAIN:
        target_speed_kmh = clampf(target_speed_kmh, 0.0, train_top_speeds[selected_train])
        if train_moving and is_instance_valid(train_root):
            if station_stop_active:
                station_stop_timer += delta
                target_speed_kmh = 0.0
                if station_stop_timer >= 7.0:
                    station_stop_active = false
                    station_stop_timer = 0.0
                    station_stop_index += 1
                    target_speed_kmh = train_top_speeds[selected_train]
                    status_label.text = "ОТПРАВЛЕНИЕ • СЛЕДУЮЩАЯ СТАНЦИЯ"
            else:
                var next_stop_distance := 700.0
                var distance_to_stop := next_stop_distance - fposmod(route_distance, next_stop_distance)
                var safe_speed := sqrt(maxf(0.0, 2.0 * 8.5 * distance_to_stop)) * 3.6
                target_speed_kmh = minf(train_top_speeds[selected_train], safe_speed)
            speed_kmh = move_toward(speed_kmh, target_speed_kmh, 34.0 * delta)
            var travelled := (speed_kmh / 3.6) * delta
            train_root.position.z -= travelled
            route_distance += travelled
            if not station_stop_active and fposmod(route_distance, 700.0) < 1.0 and speed_kmh <= 2.0:
                station_stop_active = true
                station_stop_timer = 0.0
                speed_kmh = 0.0
                target_speed_kmh = 0.0
                status_label.text = "СТАНЦИЯ %d • ПОЕЗД ОСТАНОВИЛСЯ" % (station_stop_index + 1)
        else:
            speed_kmh = move_toward(speed_kmh, target_speed_kmh, 28.0 * delta)
        if is_instance_valid(scenery_root) and speed_kmh > 1.0:
            var world_speed := speed_kmh / 10.8
            scenery_root.position.z = fposmod(scenery_root.position.z + world_speed * delta, 70.0) - 35.0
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
    if jump_requested and player.is_on_floor():
        player.velocity.y = 8.5
        jump_requested = false
    elif not player.is_on_floor():
        player.velocity.y -= 22.0 * delta
    else:
        player.velocity.y = -0.1
        jump_requested = false
    player.move_and_slide()
    if phase == Phase.TRAIN and player_on_train and player.get_parent() == train_root:
        # Keep bounds in train-local coordinates while the train carries the player.
        player.position.x = clampf(player.position.x, -2.15, 2.15)
        player.position.z = clampf(player.position.z, -18.5, 18.5)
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
        yaw -= look_delta.x * 0.006
        pitch = clampf(pitch - look_delta.y * 0.0045, -0.62, 0.62)
        player.rotation.y = yaw
        camera.rotation.x = pitch
        look_delta = Vector2.ZERO
    if phase == Phase.TOWN:
        _update_guards(delta)

func _make_world_root() -> void:
    world_root = Node3D.new()
    world_root.name = "GeneratedWorld"
    add_child(world_root)

    # A consistent outdoor lighting rig shared by every streamed city sector.
    var world_env := WorldEnvironment.new()
    var environment := Environment.new()
    environment.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.27, 0.46)
    sky_material.sky_horizon_color = Color(0.62, 0.72, 0.78)
    sky_material.ground_bottom_color = Color(0.10, 0.12, 0.11)
    sky_material.ground_horizon_color = Color(0.48, 0.54, 0.53)
    sky.sky_material = sky_material
    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    environment.ambient_light_energy = 0.62
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.fog_enabled = true
    environment.fog_light_color = Color(0.58, 0.67, 0.72)
    environment.fog_density = 0.0018
    environment.volumetric_fog_enabled = false
    world_env.environment = environment
    world_root.add_child(world_env)

    var sun := DirectionalLight3D.new()
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
    sun.light_color = Color(1.0, 0.91, 0.78)
    sun.light_energy = 1.15
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 110.0
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    world_root.add_child(sun)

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

    # Real CC0 humanoid model downloaded by the Android build workflow.
    var character_scene := load("res://assets/people/character-a.glb") as PackedScene
    if character_scene != null:
        var character := character_scene.instantiate() as Node3D
        if character != null:
            character.name = "PlayerCharacter"
            character.scale = Vector3.ONE * 1.35
            # The imported Kenney character faces the opposite local direction.
            # Align its back with the follow camera so the camera never frames its face.
            character.rotation.y = PI
            player.add_child(character)

    camera = Camera3D.new()
    camera.name = "ThirdPersonCamera"
    camera.position = Vector3(0, 2.15, 5.35)
    camera.rotation.x = 0.16
    camera.current = true
    camera.fov = 68.0
    camera.near = 0.08
    camera.far = 900.0
    player.add_child(camera)
    add_child(player)

func _make_ui() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui = Control.new()
    ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(ui)
    status_label = Label.new()
    status_label.position = Vector2(24, 18)
    status_label.add_theme_font_size_override("font_size", 22)
    status_label.add_theme_color_override("font_color", Color.WHITE)
    ui.add_child(status_label)
    lobby_title = Label.new()
    lobby_title.text = "САПСАН: ПОБЕГ ОТ ТБ"
    lobby_title.position = Vector2(350, 70)
    lobby_title.size = Vector2(580, 70)
    lobby_title.add_theme_font_size_override("font_size", 38)
    lobby_title.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
    ui.add_child(lobby_title)
    lobby_start = _add_button("ИГРАТЬ", Vector2(470, 190), Vector2(340, 62), _lobby_start)
    lobby_train = _add_button("ПОЕЗД", Vector2(470, 270), Vector2(340, 54), _lobby_cycle_train)
    lobby_map = _add_button("КАРТА", Vector2(470, 340), Vector2(340, 54), _lobby_cycle_map)
    lobby_settings = _add_button("НАСТРОЙКИ", Vector2(470, 410), Vector2(340, 54), _lobby_toggle_settings)
    lobby_resolution = _add_button("РАЗРЕШЕНИЕ", Vector2(470, 280), Vector2(340, 54), _lobby_cycle_resolution)
    lobby_graphics = _add_button("ГРАФИКА", Vector2(470, 350), Vector2(340, 54), _lobby_cycle_graphics)
    lobby_render_distance = _add_button("ПРОРИСОВКА КАРТЫ", Vector2(470, 410), Vector2(340, 54), _lobby_cycle_render_distance)
    lobby_back = _add_button("НАЗАД", Vector2(470, 480), Vector2(340, 54), _lobby_toggle_settings)
    speed_slider = HSlider.new()
    speed_slider.min_value = 0
    speed_slider.max_value = 300
    speed_slider.step = 1
    speed_slider.custom_minimum_size = Vector2(360, 42)
    speed_slider.value = speed_kmh
    speed_slider.editable = phase == Phase.TRAIN
    speed_slider.position = Vector2(360, 24)
    speed_slider.size = Vector2(540, 34)
    speed_slider.value_changed.connect(_on_speed_changed)
    ui.add_child(speed_slider)
    joystick_base = Panel.new()
    joystick_base.position = Vector2(58, 500)
    joystick_base.size = Vector2(156, 156)
    joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_base.add_theme_stylebox_override("panel", _joystick_style(Color(0.08, 0.13, 0.18, 0.42), Color(0.65, 0.78, 0.86, 0.72)))
    ui.add_child(joystick_base)
    joystick_knob = Panel.new()
    joystick_knob.size = Vector2(64, 64)
    joystick_knob.position = Vector2(42, 42)
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    joystick_knob.add_theme_stylebox_override("panel", _joystick_style(Color(0.35, 0.58, 0.72, 0.88), Color(0.82, 0.92, 1.0, 0.95)))
    joystick_base.add_child(joystick_knob)
    joystick_base.visible = true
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
    _refresh_ui()
    ui.resized.connect(_layout_mobile_ui)
    _layout_mobile_ui()

func _layout_mobile_ui() -> void:
    if not is_instance_valid(ui):
        return
    var view_size := ui.get_rect().size
    if view_size.x <= 0.0 or view_size.y <= 0.0:
        return
    var sx := view_size.x / 1280.0
    var sy := view_size.y / 720.0
    var scale_factor := clampf(minf(sx, sy), 0.72, 1.35)
    status_label.position = Vector2(22, 16) * scale_factor
    status_label.add_theme_font_size_override("font_size", int(19 * scale_factor))
    lobby_title.position = Vector2(view_size.x * 0.5 - 290 * scale_factor, 58 * scale_factor)
    lobby_title.size = Vector2(580, 70) * scale_factor
    lobby_title.add_theme_font_size_override("font_size", int(36 * scale_factor))
    var center_x := (view_size.x - 320 * scale_factor) * 0.5
    lobby_start.position = Vector2(center_x, 190 * scale_factor)
    lobby_train.position = Vector2(center_x, 270 * scale_factor)
    lobby_map.position = Vector2(center_x, 340 * scale_factor)
    lobby_settings.position = Vector2(center_x, 410 * scale_factor)
    lobby_resolution.position = Vector2(center_x, 280 * scale_factor)
    lobby_graphics.position = Vector2(center_x, 350 * scale_factor)
    lobby_render_distance.position = Vector2(center_x, 420 * scale_factor)
    lobby_back.position = Vector2(center_x, 490 * scale_factor)
    for b in [lobby_start, lobby_train, lobby_map, lobby_settings, lobby_resolution, lobby_graphics, lobby_render_distance, lobby_back]:
        b.size = Vector2(320, 54) * scale_factor
    joystick_base.position = Vector2(42 * scale_factor, view_size.y - 190 * scale_factor)
    joystick_base.size = Vector2(150, 150) * scale_factor
    joystick_knob.size = Vector2(62, 62) * scale_factor
    if not dragging_joystick:
        joystick_knob.position = (joystick_base.size - joystick_knob.size) * 0.5
    run_button.position = Vector2(view_size.x - 360 * scale_factor, view_size.y - 184 * scale_factor)
    run_button.size = Vector2(112, 48) * scale_factor
    jump_button.position = Vector2(view_size.x - 252 * scale_factor, view_size.y - 104 * scale_factor)
    jump_button.size = Vector2(112, 70) * scale_factor
    interact_button.position = Vector2(view_size.x - 132 * scale_factor, view_size.y - 110 * scale_factor)
    interact_button.size = Vector2(120, 76) * scale_factor
    for b in [panto_button, rope_button, car_button, forest_button, transfer_button]:
        b.size = Vector2(250, 48) * scale_factor
        b.position.x = view_size.x - 270 * scale_factor
    panto_button.position.y = view_size.y - 300 * scale_factor
    rope_button.position.y = view_size.y - 246 * scale_factor
    car_button.position.y = view_size.y - 192 * scale_factor
    forest_button.position.y = view_size.y - 138 * scale_factor
    transfer_button.position.y = view_size.y - 354 * scale_factor
    speed_slider.position = Vector2(view_size.x * 0.34, 18 * scale_factor)
    speed_slider.size = Vector2(view_size.x * 0.32, 34 * scale_factor)

func _touch_over_button(point: Vector2) -> bool:
    for control in [run_button, jump_button, interact_button, panto_button, rope_button, car_button, forest_button, transfer_button, speed_slider]:
        if is_instance_valid(control) and control.visible and control.get_global_rect().has_point(point):
            return true
    return false

func _add_button(text_value: String, pos: Vector2, dimensions: Vector2, callback: Callable) -> Button:
    var b := Button.new()
    b.text = text_value
    b.focus_mode = Control.FOCUS_NONE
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
    scenery_root = null
    pantograph_frame = null
    tb_node = null
    rope_visual = null
    rope_mesh = null
    door_pivot = null
    active_door = null
    door_pivots.clear()
    guards.clear()
    train_root = null
    train_moving = false
    player_on_train = false

func _build_phase() -> void:
    _clear_world()
    _add_lighting()
    player.velocity = Vector3.ZERO
    yaw = 0.0
    pitch = 0.16
    player.rotation = Vector3.ZERO
    camera.rotation.x = pitch
    match phase:
        Phase.LOBBY:
            _build_lobby_world()
            player.global_position = Vector3(0, 0.02, 4)
        Phase.APARTMENT:
            _build_apartment()
            player.global_position = Vector3(0, 0.02, 4)
            yaw = PI
            player.rotation.y = yaw
            camera.rotation.x = pitch
        Phase.TOWN:
            _build_town()
            player.global_position = Vector3(16.0, 0.02, 32.0)
            yaw = 0.0
            player.rotation.y = yaw
            camera.rotation.x = pitch
        Phase.HOUSE:
            _build_house()
            player.global_position = Vector3(0, 0.02, 3.0)
        Phase.STATION:
            _build_station()
            player.global_position = Vector3(-1.0, 0.02, 3.0)
        Phase.TRAIN:
            _build_train()
            player.global_position = train_root.to_global(Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.18, -13))
            player.reparent(train_root, true)
            player.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.18, -13)
        Phase.FOREST:
            _build_forest()
            player.global_position = Vector3(-8, 0.02, 0)
        Phase.BUNKER:
            _build_bunker()
            player.global_position = Vector3(0, 0.02, 4)
        Phase.OTHER_TRAIN:
            _build_other_train()
            player.global_position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.18, -13)
        Phase.DEAD:
            _build_dead()
    _apply_render_distance()
    _refresh_ui()

func _board_train() -> void:
    if not is_instance_valid(train_root) or player_on_train:
        return
    player.reparent(train_root, true)
    player.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.22, -13.0)
    player.velocity = Vector3.ZERO
    player_on_train = true
    phase = Phase.TRAIN
    speed_kmh = 0.0
    target_speed_kmh = train_top_speeds[selected_train]
    stopped_time = 0.0
    threat = 0.0
    train_moving = true
    route_distance = 0.0
    station_stop_active = false
    station_stop_timer = 0.0
    guard_alert = false
    status_label.text = "ТЫ НА ПОЕЗДЕ • ОТПРАВЛЕНИЕ"
    _refresh_ui()

func _set_phase(next_phase: Phase) -> void:
    if next_phase != Phase.TRAIN and is_instance_valid(train_root) and player.get_parent() == train_root:
        player.reparent(self, true)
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
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.environment = environment
    world_root.add_child(env)
    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-48, -32, 0)
    sun.light_energy = 1.15
    sun.shadow_enabled = graphics_level >= 2
    world_root.add_child(sun)

func _mat(color_value: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
    var key := "%s|%.3f|%.3f" % [str(color_value), roughness, metallic]
    if material_cache.has(key):
        return material_cache[key] as StandardMaterial3D
    var m := StandardMaterial3D.new()
    m.albedo_color = color_value
    m.roughness = roughness
    m.metallic = metallic
    material_cache[key] = m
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
        mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
    mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mesh_instance)

func _floor(color_value: Color, dimensions := Vector3(70, 0.5, 70)) -> void:
    _box(world_root, Vector3(0, -0.3, 0), dimensions, color_value)

func _build_lobby_world() -> void:
    _floor(Color(0.035, 0.075, 0.12), Vector3(42, 0.5, 42))
    _box(world_root, Vector3(0, 2, -8), Vector3(24, 4, 0.4), Color(0.08, 0.17, 0.25), false)
    _label3d("САПСАН • ПОБЕГ ОТ ТБ", Vector3(-8, 3.2, -7.5), 0.7, Color(0.8, 0.92, 1))

func _build_town() -> void:
    # The streamed city loads sector-by-sector. Keep a collision-safe spawn
    # platform under the initial player position so physics never starts over void.
    guards.clear()
    door_pivots.clear()
    active_door = null
    building_serial = 0
    var spawn_floor := StaticBody3D.new()
    spawn_floor.name = "TownSpawnFloor"
    spawn_floor.position = Vector3(16.0, -0.25, 32.0)
    var spawn_shape := CollisionShape3D.new()
    var spawn_box := BoxShape3D.new()
    spawn_box.size = Vector3(48.0, 0.5, 48.0)
    spawn_shape.shape = spawn_box
    spawn_floor.add_child(spawn_shape)
    world_root.add_child(spawn_floor)
    _label3d("ОТКРЫТЫЙ ГОРОД • 5 × 5 КМ", Vector3(-20, 2.4, -18), 0.42, Color(0.94, 0.97, 1.0))

func _build_district_building(center: Vector3, wall_color: Color, wooden: bool, index: int) -> void:
    var x := center.x
    var z := center.z
    var w := 17.0
    var d := 17.0
    var base := Color(0.22,0.18,0.14) if wooden else Color(0.36,0.34,0.30)
    _box(world_root,Vector3(x,0.12,z),Vector3(w+0.8,0.24,d+0.8),base)
    for floor_index in range(3):
        var y := 2.0+float(floor_index)*3.0
        _box(world_root,Vector3(x,y,z-d*0.5),Vector3(w,3,0.34),wall_color)
        _box(world_root,Vector3(x-w*0.5,y,z),Vector3(0.34,3,d),wall_color)
        _box(world_root,Vector3(x+w*0.5,y,z),Vector3(0.34,3,d),wall_color)
        _box(world_root,Vector3(x-5.0,y,z+d*0.5),Vector3(7.0,3,0.34),wall_color)
        _box(world_root,Vector3(x+5.0,y,z+d*0.5),Vector3(7.0,3,0.34),wall_color)
        for wx in [-5.0,0.0,5.0]:
            _box(world_root,Vector3(x+wx,y+0.25,z+d*0.5+0.19),Vector3(1.7,1.25,0.08),Color(0.055,0.19,0.27),false)
            _box(world_root,Vector3(x+wx,y-0.55,z+d*0.5+0.24),Vector3(2,0.10,0.35),Color(0.26,0.22,0.17),false)
        _box(world_root,Vector3(x,y+1.48,z),Vector3(w+0.25,0.16,d+0.25),base,false)
    _box(world_root,Vector3(x,9.2,z),Vector3(w+0.7,0.4,d+0.7),Color(0.16,0.15,0.14),false)
    if wooden:
        for bx in [-7.8,7.8]: _box(world_root,Vector3(x+bx,4.5,z+d*0.5+0.22),Vector3(0.22,8.8,0.18),Color(0.20,0.12,0.07),false)
    var door := _make_hinged_door(Vector3(x-1,0,z+d*0.5),2,2.7,Color(0.20,0.11,0.06),"house")
    door.set_meta("house_id",building_serial)
    door.set_meta("wooden",wooden)
    building_serial += 1

func _build_city_shop(center: Vector3) -> void:
    _box(world_root,center+Vector3(0,0.12,0),Vector3(15,0.24,12),Color(0.27,0.24,0.20))
    _box(world_root,center+Vector3(0,2,-6),Vector3(15,4,0.3),Color(0.43,0.39,0.31))
    _box(world_root,center+Vector3(-7.35,2,0),Vector3(0.3,4,12),Color(0.43,0.39,0.31))
    _box(world_root,center+Vector3(7.35,2,0),Vector3(0.3,4,12),Color(0.43,0.39,0.31))
    _box(world_root,center+Vector3(-2,2,6),Vector3(6,4,0.3),Color(0.43,0.39,0.31))
    _box(world_root,center+Vector3(5,2,6),Vector3(4,4,0.3),Color(0.43,0.39,0.31))
    _box(world_root,center+Vector3(0,3.8,0),Vector3(15.4,0.3,12.4),Color(0.16,0.13,0.10),false)
    _box(world_root,center+Vector3(0,1.1,2),Vector3(8,1.1,1.3),Color(0.19,0.13,0.08))
    for i in range(4): _box(world_root,center+Vector3(-5+float(i)*3.2,2.4,-3),Vector3(0.8,0.16,2),Color(0.10,0.12,0.14),false,0.6)
    _label3d("ОРУЖЕЙНЫЙ МАГАЗИН • ПОКУПКА СНАРЯЖЕНИЯ",center+Vector3(-7,4.6,5.4),0.25,Color(1,0.83,0.42))

func _build_apartment_block() -> void:
    var center := Vector3(17.0, 0, 31.0)
    var wall := Color(0.72, 0.68, 0.59)
    _box(world_root, center + Vector3(0, -0.12, 0), Vector3(10, 0.24, 10), Color(0.34, 0.29, 0.24))
    _box(world_root, center + Vector3(0, 2.0, -5.0), Vector3(10, 4, 0.28), wall)
    _box(world_root, center + Vector3(-5.0, 2.0, 0), Vector3(0.28, 4, 10), wall)
    _box(world_root, center + Vector3(5.0, 2.0, 0), Vector3(0.28, 4, 10), wall)
    _box(world_root, center + Vector3(-3.0, 2.0, 5.0), Vector3(4.0, 4, 0.28), wall)
    _box(world_root, center + Vector3(3.0, 2.0, 5.0), Vector3(4.0, 4, 0.28), wall)
    _box(world_root, center + Vector3(0, 3.95, 0), Vector3(10.2, 0.22, 10.2), Color(0.25, 0.22, 0.19), false)
    _box(world_root, center + Vector3(-2.2, 0.65, -1.5), Vector3(3.0, 1.2, 1.7), Color(0.24, 0.18, 0.14))
    _box(world_root, center + Vector3(2.4, 1.0, -3.2), Vector3(2.2, 2.0, 0.12), Color(0.12, 0.28, 0.39), false)
    _make_hinged_door(center + Vector3(-1.0, 0, 5.0), 2.0, 2.7, Color(0.22, 0.12, 0.07), "apartment")
    _label3d("КВАРТИРА • ВЫХОД НА УЛИЦУ", center + Vector3(-3.6, 3.3, 4.5), 0.27, Color.WHITE)

func _build_city_house(center: Vector3, wall_color: Color, index: int) -> void:
    var x := center.x
    var z := center.z
    var door_width := 2.0
    _box(world_root, Vector3(x, -0.1, z), Vector3(9.2, 0.22, 11.2), Color(0.38, 0.32, 0.26))
    _box(world_root, Vector3(x, 2.05, z - 5.5), Vector3(9.2, 4.1, 0.28), wall_color)
    _box(world_root, Vector3(x - 4.5, 2.05, z), Vector3(0.28, 4.1, 11.0), wall_color)
    _box(world_root, Vector3(x + 4.5, 2.05, z), Vector3(0.28, 4.1, 11.0), wall_color)
    _box(world_root, Vector3(x - 2.75, 2.05, z + 5.5), Vector3(3.5, 4.1, 0.28), wall_color)
    _box(world_root, Vector3(x + 2.75, 2.05, z + 5.5), Vector3(3.5, 4.1, 0.28), wall_color)
    _box(world_root, Vector3(x, 3.55, z + 5.5), Vector3(door_width, 1.1, 0.34), wall_color)
    _box(world_root, Vector3(x - 1.04, 1.45, z + 5.5), Vector3(0.12, 2.9, 0.42), Color(0.28, 0.22, 0.17), false)
    _box(world_root, Vector3(x + 1.04, 1.45, z + 5.5), Vector3(0.12, 2.9, 0.42), Color(0.28, 0.22, 0.17), false)
    _box(world_root, Vector3(x, 4.2, z), Vector3(9.8, 0.32, 11.8), Color(0.18, 0.16, 0.15), false)
    _box(world_root, Vector3(x, 0.02, z), Vector3(8.7, 0.06, 10.5), Color(0.36, 0.29, 0.22), false)
    _box(world_root, Vector3(x, 3.96, z), Vector3(8.9, 0.12, 10.8), Color(0.30, 0.27, 0.24), false)
    for side in [-1, 1]:
        _box(world_root, Vector3(x + float(side) * 2.55, 2.55, z + 5.67), Vector3(1.25, 1.1, 0.08), Color(0.08, 0.24, 0.33), false)
        _box(world_root, Vector3(x + float(side) * 2.55, 2.55, z - 5.68), Vector3(1.25, 1.1, 0.08), Color(0.08, 0.24, 0.33), false)
    _box(world_root, Vector3(x - 2.0, 0.55, z - 1.4), Vector3(2.4, 1.0, 1.4), Color(0.26, 0.18, 0.13))
    _box(world_root, Vector3(x + 2.0, 0.45, z - 2.6), Vector3(1.5, 0.8, 1.0), Color(0.32, 0.29, 0.23))
    var door := _make_hinged_door(Vector3(x - 1.0, 0, z + 5.5), door_width, 2.7, Color(0.22, 0.12, 0.07), "house")
    door.set_meta("house_id", building_serial)
    building_serial += 1
    if index % 2 == 0:
        _box(world_root, Vector3(x, 4.42, z), Vector3(1.8, 0.2, 1.8), Color(0.24, 0.22, 0.2), false)

func _make_hinged_door(pos: Vector3, width: float, height: float, door_color: Color, kind: String) -> Node3D:
    var pivot := Node3D.new()
    pivot.position = pos
    pivot.set_meta("open", false)
    pivot.set_meta("kind", kind)
    world_root.add_child(pivot)
    var body := StaticBody3D.new()
    pivot.add_child(body)
    var mesh := MeshInstance3D.new()
    var shape_mesh := BoxMesh.new()
    shape_mesh.size = Vector3(width, height, 0.16)
    mesh.mesh = shape_mesh
    mesh.position = Vector3(width * 0.5, height * 0.5, 0)
    mesh.material_override = _mat(door_color, 0.58)
    body.add_child(mesh)
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = shape_mesh.size
    collision.shape = shape
    collision.position = mesh.position
    body.add_child(collision)
    _box(pivot, Vector3(width - 0.18, height * 0.52, -0.11), Vector3(0.08, 0.08, 0.08), Color(0.82, 0.68, 0.34), false, 0.7)
    door_pivots.append(pivot)
    if kind == "apartment":
        door_pivot = pivot
    return pivot

func _nearest_door() -> Node3D:
    var best: Node3D = null
    var best_distance := 999.0
    for door in door_pivots:
        if not is_instance_valid(door): continue
        var d := player.global_position.distance_to(door.global_position)
        if d < best_distance:
            best_distance = d
            best = door
    return best if best_distance <= 3.35 else null

func _build_house() -> void:
    house_loot_positions.clear()
    house_loot_taken.clear()
    _floor(Color(0.34,0.28,0.21),Vector3(18,0.5,18))
    var wall := Color(0.58,0.52,0.43)
    _box(world_root,Vector3(0,2,-9),Vector3(18,4,0.3),wall)
    _box(world_root,Vector3(-9,2,0),Vector3(0.3,4,18),wall)
    _box(world_root,Vector3(9,2,0),Vector3(0.3,4,18),wall)
    # Leave a wide, unobstructed doorway on the south wall.
    _box(world_root,Vector3(-5.75,2,9),Vector3(6.5,4,0.3),wall)
    _box(world_root,Vector3(5.75,2,9),Vector3(6.5,4,0.3),wall)
    _box(world_root,Vector3(0,4,0),Vector3(18,0.3,18),Color(0.20,0.17,0.14),false)
    _box(world_root,Vector3(-5,0.65,-3),Vector3(3.2,1.3,1.6),Color(0.24,0.16,0.10))
    _box(world_root,Vector3(4.5,0.9,-5),Vector3(2.4,1.8,1.2),Color(0.28,0.20,0.13))
    _box(world_root,Vector3(0,0.55,1),Vector3(2.8,1.1,1.4),Color(0.30,0.22,0.15))
    var spots := [Vector3(-5,0,-3),Vector3(4.5,0,-5),Vector3(0,0,1)]
    var labels := ["ШКАФ","КОМОД","СЕЙФ"]
    for i in range(spots.size()):
        house_loot_positions.append(spots[i])
        house_loot_taken.append(false)
        _label3d(labels[i]+" • ОБЫСКАТЬ",spots[i]+Vector3(-1.5,1.8,0),0.22,Color(1,0.83,0.45))
    _label3d("ВЫХОД • НАЖМИ ВЗАИМОДЕЙСТВИЕ",Vector3(-3.2,2.6,7.2),0.24,Color.WHITE)

func _near_house_door() -> bool:
    active_door = _nearest_door()
    return is_instance_valid(active_door)

func _build_trackside_greenery() -> void:
    for i in range(14):
        var z := -5.0 - float(i) * 8.0
        _tree(Vector3(-12.0 - rng.randf_range(0, 5), 0, z), rng.randf_range(0.9, 1.45))
        _tree(Vector3(12.0 + rng.randf_range(0, 5), 0, z - 1.8), rng.randf_range(0.9, 1.45))
    for side in [-1, 1]:
        for i in range(9):
            var z := -8.0 - float(i) * 12.0
            _cylinder(world_root, Vector3(float(side) * 5.0, 3.2, z), 0.08, 6.4, Color(0.17, 0.19, 0.2))
            _box(world_root, Vector3(float(side) * 5.0, 6.4, z), Vector3(0.9, 0.12, 0.16), Color(0.12, 0.13, 0.14), false)

func _build_station_area() -> void:
    _box(world_root, Vector3(0, 0.05, -57), Vector3(42, 0.22, 72), Color(0.31, 0.32, 0.32), false)
    _box(world_root, Vector3(0, 0.18, -57), Vector3(7.5, 0.12, 118), Color(0.22, 0.23, 0.24), false)
    for x in [-1.25, 1.25]:
        _box(world_root, Vector3(x, 0.34, -57), Vector3(0.14, 0.22, 118), Color(0.12, 0.13, 0.14), false, 0.9)
    for tie in range(58):
        _box(world_root, Vector3(0, 0.27, -1.0 - float(tie) * 2.0), Vector3(3.6, 0.12, 0.32), Color(0.24, 0.16, 0.11), false)
    _box(world_root, Vector3(0, 0.12, -57), Vector3(8.5, 0.28, 118), Color(0.22, 0.23, 0.24), false)
    _box(world_root, Vector3(0, 5.2, -57), Vector3(30, 0.38, 68), Color(0.19, 0.23, 0.27), false, 0.35)
    for canopy_panel in range(10):
        _box(world_root, Vector3(-13.0 + float(canopy_panel) * 2.9, 5.42, -57), Vector3(2.65, 0.04, 66), Color(0.25, 0.29, 0.32), false, 0.25)
    for x in [-14.0, -7.0, 7.0, 14.0]:
        _box(world_root, Vector3(x, 2.55, -57), Vector3(0.28, 5.1, 0.28), Color(0.17, 0.2, 0.22), false, 0.65)
    for z in [ -27.0, -42.0, -57.0, -72.0, -87.0 ]:
        _box(world_root, Vector3(0, 0.5, z), Vector3(28, 0.22, 0.8), Color(0.72, 0.62, 0.38), false)
    _box(world_root, Vector3(0, 6.0, -96), Vector3(48, 12, 1.2), Color(0.35, 0.39, 0.42))
    _box(world_root, Vector3(0, 12.2, -96), Vector3(50, 0.45, 2.0), Color(0.19, 0.23, 0.26), false)
    for x in range(-20, 21, 5):
        _box(world_root, Vector3(float(x), 6.2, -95.35), Vector3(3.8, 6.2, 0.08), Color(0.08, 0.25, 0.34), false)
        _box(world_root, Vector3(float(x), 2.8, -95.25), Vector3(3.8, 0.18, 0.12), Color(0.2, 0.22, 0.23), false)
    _label3d("ЖЕЛЕЗНОДОРОЖНЫЙ ВОКЗАЛ", Vector3(-12, 10.5, -95.0), 0.5, Color.WHITE)
    _box(world_root, Vector3(-17, 1.6, -48), Vector3(6, 3.2, 6), Color(0.22, 0.26, 0.29))
    _box(world_root, Vector3(-17, 3.4, -48), Vector3(6.5, 0.25, 6.5), Color(0.14, 0.17, 0.2), false)
    _label3d("ПОСТ ОХРАНЫ", Vector3(-19, 4.0, -45), 0.3, Color(1, 0.85, 0.3))
    _build_train_model(Vector3(0, 0.25, -57), true)
    _make_ladder(Vector3(3.25, 0.0, -57))
    _build_trackside_greenery()
    for i in range(3):
        _make_guard(Vector3(-12.0 + float(i) * 12.0, 0, -43.0 - float(i % 2) * 7.0))
    _label3d("ПЛАТФОРМА • САПСАН", Vector3(-9, 2.6, -27), 0.35, Color.WHITE)
    _decorate_station()

func _make_guard(pos: Vector3) -> void:
    var guard := CharacterBody3D.new()
    guard.position = pos
    guard.set_meta("patrol_origin", pos)
    guard.set_meta("phase", rng.randf_range(0.0, TAU))
    guard.set_meta("alert", false)
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.32
    capsule.height = 1.8
    var collision := CollisionShape3D.new()
    collision.shape = capsule
    collision.position.y = 0.9
    guard.add_child(collision)
    world_root.add_child(guard)
    _cylinder(guard, Vector3(0, 0.68, 0), 0.34, 1.15, Color(0.10, 0.16, 0.22))
    _box(guard, Vector3(0, 0.78, -0.02), Vector3(0.72, 0.42, 0.42), Color(0.13, 0.21, 0.29), false)
    _box(guard, Vector3(-0.43, 0.72, 0), Vector3(0.16, 0.7, 0.18), Color(0.12, 0.18, 0.25), false)
    _box(guard, Vector3(0.43, 0.72, 0), Vector3(0.16, 0.7, 0.18), Color(0.12, 0.18, 0.25), false)
    _box(guard, Vector3(0, 0.2, -0.04), Vector3(0.68, 0.25, 0.34), Color(0.06, 0.08, 0.1), false)
    _box(guard, Vector3(0, 1.48, 0), Vector3(0.54, 0.12, 0.5), Color(0.08, 0.13, 0.19), false)
    _box(guard, Vector3(0, 1.57, -0.02), Vector3(0.62, 0.12, 0.56), Color(0.07, 0.11, 0.16), false)
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.22
    head.mesh = head_mesh
    head.position = Vector3(0, 1.32, 0)
    head.material_override = _mat(Color(0.72, 0.55, 0.42))
    guard.add_child(head)
    _box(guard, Vector3(0, 1.02, -0.23), Vector3(0.48, 0.12, 0.08), Color(0.88, 0.68, 0.12), false)
    _box(guard, Vector3(-0.12, 1.02, -0.29), Vector3(0.08, 0.08, 0.05), Color(0.82, 0.84, 0.86), false)
    _box(guard, Vector3(0.12, 1.02, -0.29), Vector3(0.08, 0.08, 0.05), Color(0.82, 0.84, 0.86), false)
    _box(guard, Vector3(0, 0.98, 0.24), Vector3(0.22, 0.26, 0.12), Color(0.05, 0.06, 0.07), false)
    guards.append(guard)

func _update_guards(delta: float) -> void:
    if phase != Phase.TOWN or not is_instance_valid(player): return
    var player_pos := player.global_position
    if player_pos.z > 8.0:
        guard_alert = false
    for guard in guards:
        if not is_instance_valid(guard): continue
        var eye := guard.global_position + Vector3(0, 1.48, 0)
        var target_eye := player_pos + Vector3(0, 1.05, 0)
        var to_player := target_eye - eye
        var distance := to_player.length()
        var facing := -guard.global_transform.basis.z
        var in_fov := distance < 18.0 and facing.normalized().dot(to_player.normalized()) > 0.45
        var can_see := false
        if in_fov:
            var sight_query := PhysicsRayQueryParameters3D.create(eye, target_eye)
            sight_query.exclude = [guard.get_rid()]
            sight_query.collide_with_areas = false
            var sight_hit := get_world_3d().direct_space_state.intersect_ray(sight_query)
            can_see = sight_hit.size() > 0 and sight_hit.get("collider") == player
        guard.set_meta("alert", can_see)
        var move_dir := Vector3.ZERO
        if can_see:
            guard_alert = true
            var chase := player_pos - guard.global_position
            chase.y = 0.0
            if chase.length() > 0.2:
                move_dir = chase.normalized()
                guard.look_at(Vector3(player_pos.x, guard.global_position.y, player_pos.z), Vector3.UP)
        else:
            var origin: Vector3 = guard.get_meta("patrol_origin")
            var phase_offset: float = guard.get_meta("phase")
            var patrol_target := origin + Vector3(sin(world_time * 0.45 + phase_offset) * 3.0, 0, cos(world_time * 0.35 + phase_offset) * 2.0)
            var patrol := patrol_target - guard.global_position
            patrol.y = 0.0
            if patrol.length() > 0.25:
                move_dir = patrol.normalized()
                guard.look_at(Vector3(patrol_target.x, guard.global_position.y, patrol_target.z), Vector3.UP)
        guard.velocity.x = move_dir.x * (5.0 if can_see else 1.5)
        guard.velocity.z = move_dir.z * (5.0 if can_see else 1.5)
        guard.velocity.y = -0.1
        guard.move_and_slide()
        if distance < 1.35 and can_see:
            _set_phase(Phase.DEAD)
            return

func _lobby_start() -> void:
    door_opening = false
    return_position = Vector3.ZERO
    guard_alert = false
    _set_phase(Phase.TOWN)

func _lobby_cycle_train() -> void:
    selected_train = (selected_train + 1) % train_names.size()
    _refresh_ui()

func _lobby_cycle_map() -> void:
    selected_map = (selected_map + 1) % 3
    _refresh_ui()

func _lobby_toggle_settings() -> void:
    lobby_settings_open = not lobby_settings_open
    _refresh_ui()

func _lobby_cycle_resolution() -> void:
    resolution_mode = (resolution_mode + 1) % 3
    get_viewport().scaling_3d_scale = [0.75, 0.85, 1.0][resolution_mode]
    _refresh_ui()

func _lobby_cycle_render_distance() -> void:
    render_distance_mode = (render_distance_mode + 1) % 3
    _apply_render_distance()
    _refresh_ui()

func _apply_render_distance() -> void:
    var distances := [300.0, 600.0, 900.0]
    if is_instance_valid(camera): camera.far = distances[render_distance_mode]
    for node in world_root.get_children():
        if node is MeshInstance3D:
            node.visibility_range_end = distances[render_distance_mode]
            node.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED

func _lobby_cycle_graphics() -> void:
    graphics_level = (graphics_level + 1) % 3
    _apply_graphics_settings()
    _refresh_ui()

func _apply_graphics_settings() -> void:
    var env_node := world_root.get_node_or_null("WorldEnvironment") as WorldEnvironment
    if env_node and env_node.environment:
        env_node.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC if graphics_level > 0 else Environment.TONE_MAPPER_LINEAR
    for node in world_root.get_children():
        if node is DirectionalLight3D:
            node.shadow_enabled = graphics_level >= 2

func _build_apartment() -> void:
    _floor(Color(0.32, 0.29, 0.26), Vector3(12, 0.5, 12))
    _box(world_root, Vector3(0, 2.0, -5.8), Vector3(12, 4, 0.35), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(-5.8, 2.0, 0), Vector3(0.35, 4, 12), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(5.8, 2.0, 0), Vector3(0.35, 4, 12), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(-4.2, 2.0, 5.8), Vector3(3.6, 4, 0.35), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(4.2, 2.0, 5.8), Vector3(3.6, 4, 0.35), Color(0.72, 0.68, 0.58))
    _box(world_root, Vector3(-2.2, 0.6, -1.2), Vector3(3.2, 1.1, 1.7), Color(0.23, 0.19, 0.17))
    _box(world_root, Vector3(2.5, 1.1, -3.0), Vector3(2.2, 2.2, 0.12), Color(0.15, 0.27, 0.36), false)
    door_opening = false
    door_pivot = Node3D.new()
    door_pivot.position = Vector3(-0.85, 0, 5.62)
    world_root.add_child(door_pivot)
    var door_body := StaticBody3D.new()
    door_pivot.add_child(door_body)
    var door_mesh := MeshInstance3D.new()
    var door_shape := BoxMesh.new()
    door_shape.size = Vector3(1.7, 2.7, 0.18)
    door_mesh.mesh = door_shape
    door_mesh.position = Vector3(0.85, 1.35, 0)
    door_mesh.material_override = _mat(Color(0.24, 0.13, 0.08), 0.55)
    door_body.add_child(door_mesh)
    var door_collision := CollisionShape3D.new()
    var door_box := BoxShape3D.new()
    door_box.size = door_shape.size
    door_collision.shape = door_box
    door_collision.position = Vector3(0.85, 1.35, 0)
    door_body.add_child(door_collision)
    _label3d("КВАРТИРА", Vector3(-2.0, 3.1, -5.4), 0.35, Color.WHITE)
    _box(world_root, Vector3(0, 0.12, 5.15), Vector3(2.0, 0.2, 0.2), Color(0.85, 0.7, 0.3), false)

func _build_station() -> void:
    _floor(Color(0.22, 0.24, 0.26), Vector3(100, 0.5, 30))
    _box(world_root, Vector3(0, 5, -12), Vector3(100, 0.5, 4), Color(0.22, 0.29, 0.34), false)
    for i in range(18):
        var x := -45.0 + float(i) * 5.3
        _box(world_root, Vector3(x, 2.5, -10), Vector3(0.22, 5, 0.22), Color(0.12, 0.16, 0.19), false)
    _build_train_model(Vector3(0, 0.25, -2.0), true)
    _box(world_root, Vector3(-7, 0.3, 4), Vector3(1.4, 0.6, 1.4), Color(0.65, 0.66, 0.67))
    _make_ladder(Vector3(3.25, 0.0, -2.0))
    _label3d("ВОКЗАЛ • ПЛАТФОРМА", Vector3(-10, 4, -10), 0.42, Color.WHITE)

func _make_ladder(pos: Vector3) -> void:
    var ramp_body := StaticBody3D.new()
    ramp_body.position = pos + Vector3(2.25, 2.15, 0)
    ramp_body.rotation.z = -0.62
    world_root.add_child(ramp_body)
    var ramp_mesh := MeshInstance3D.new()
    var ramp_shape := BoxShape3D.new()
    ramp_shape.size = Vector3(7.4, 0.24, 2.0)
    var ramp_collision := CollisionShape3D.new()
    ramp_collision.shape = ramp_shape
    ramp_body.add_child(ramp_collision)
    var ramp_visual := BoxMesh.new()
    ramp_visual.size = ramp_shape.size
    ramp_mesh.mesh = ramp_visual
    ramp_mesh.material_override = _mat(Color(0.32, 0.37, 0.40), 0.42, 0.65)
    ramp_body.add_child(ramp_mesh)
    for side in [-1, 1]:
        var rail := MeshInstance3D.new()
        var rail_mesh := BoxMesh.new()
        rail_mesh.size = Vector3(7.4, 0.12, 0.12)
        rail.mesh = rail_mesh
        rail.position = pos + Vector3(5.5, 2.15, float(side) * 0.82)
        rail.rotation.z = -0.62
        rail.material_override = _mat(Color(0.42, 0.46, 0.49), 0.45, 0.75)
        world_root.add_child(rail)
    for rung in range(9):
        var step := MeshInstance3D.new()
        var step_mesh := BoxMesh.new()
        step_mesh.size = Vector3(0.12, 0.09, 1.5)
        step.mesh = step_mesh
        step.position = pos + Vector3(5.5 - float(rung) * 0.75, 0.25 + float(rung) * 0.5, 0)
        step.material_override = _mat(Color(0.52, 0.55, 0.57), 0.4, 0.7)
        world_root.add_child(step)

func _build_train() -> void:
    _floor(Color(0.16, 0.18, 0.19), Vector3(100, 0.5, 100))
    _build_train_model(Vector3.ZERO, true)
    _build_forest_backdrop()
    _build_escape_area()
    _label3d("САПСАН • КРЫША", Vector3(-7, 6.0, -2.8), 0.4, Color.WHITE)
    player_on_train = true
    train_moving = true
    speed_kmh = 0.0
    target_speed_kmh = train_top_speeds[selected_train]
    stopped_time = 0.0

func _build_train_model(origin: Vector3, roof_walkable: bool) -> void:
    var train := Node3D.new()
    train.name = "MovingTrain" if roof_walkable else "StaticTrain"
    train.position = origin
    world_root.add_child(train)
    if roof_walkable:
        train_root = train
    var model_path: String = "res://assets/trains/" + str(TRAIN_MODEL_FILES[selected_train])
    var real_train_scene: PackedScene = null
    if ResourceLoader.exists(model_path):
        real_train_scene = load(model_path) as PackedScene
    if real_train_scene != null:
        for car in range(3):
            var car_z := float(car) * 10.0 - 10.0
            var real_car := real_train_scene.instantiate() as Node3D
            real_car.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] * 0.5, car_z)
            real_car.scale = Vector3.ONE * 4.4
            train.add_child(real_car)

        if roof_walkable:
            # Imported GLB trains also need real physics surfaces; visuals alone have no collision.
            var imported_roof_body := AnimatableBody3D.new()
            imported_roof_body.name = "TrainRoofCollision"
            imported_roof_body.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train], 0)
            imported_roof_body.sync_to_physics = true
            train.add_child(imported_roof_body)
            var imported_roof_shape := CollisionShape3D.new()
            var imported_roof_box := BoxShape3D.new()
            imported_roof_box.size = Vector3(5.35, 0.30, 39.0)
            imported_roof_shape.shape = imported_roof_box
            imported_roof_body.add_child(imported_roof_shape)
            # Visible roof walkway sits directly over the collision surface.
            var roof_deck := MeshInstance3D.new()
            var roof_deck_mesh := BoxMesh.new()
            roof_deck_mesh.size = Vector3(5.15, 0.10, 38.6)
            roof_deck.mesh = roof_deck_mesh
            roof_deck.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.17, 0)
            roof_deck.material_override = _mat(Color(0.42, 0.46, 0.49), 0.72, 0.35)
            roof_deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
            train.add_child(roof_deck)
            for side in [-1, 1]:
                var imported_side_body := AnimatableBody3D.new()
                imported_side_body.position = Vector3(float(side) * 2.58, TRAIN_ROOF_HEIGHTS[selected_train] - 0.65, 0)
                imported_side_body.sync_to_physics = true
                train.add_child(imported_side_body)
                var imported_side_shape := CollisionShape3D.new()
                var imported_side_box := BoxShape3D.new()
                imported_side_box.size = Vector3(0.18, 1.25, 38.0)
                imported_side_shape.shape = imported_side_box
                imported_side_body.add_child(imported_side_shape)
            pantograph_frame = Node3D.new()
            pantograph_frame.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.08, -10.0)
            train.add_child(pantograph_frame)
            _box(pantograph_frame, Vector3(-0.65, 0.35, 0), Vector3(0.14, 0.8, 0.14), Color(0.13, 0.14, 0.15), false, 0.8)
            _box(pantograph_frame, Vector3(0.65, 0.35, 0), Vector3(0.14, 0.8, 0.14), Color(0.13, 0.14, 0.15), false, 0.8)
            _box(pantograph_frame, Vector3(0, 0.78, 0), Vector3(1.5, 0.12, 0.14), Color(0.12, 0.13, 0.14), false, 0.8)
            _box(pantograph_frame, Vector3(0, 1.15, 0), Vector3(2.2, 0.08, 0.12), Color(0.08, 0.09, 0.1), false, 0.6)
        return
    var shell_color: Color = [Color(0.79, 0.82, 0.83), Color(0.76, 0.85, 0.91), Color(0.77, 0.78, 0.73), Color(0.2, 0.23, 0.27), Color(0.28, 0.3, 0.32), Color(0.66, 0.7, 0.72), Color(0.12, 0.14, 0.16), Color(0.34, 0.38, 0.4)][selected_train]
    for car in range(3):
        var z := float(car) * 13.0 - 13.0
        _box(train, Vector3(0, 2.0, z), Vector3(5.6, 3.4, 12.5), shell_color)
        _box(train, Vector3(0, 3.77, z), Vector3(5.5, 0.18, 12.3), Color(0.69, 0.73, 0.75))
        var stripe_colors := [Color(0.72, 0.04, 0.08), Color(0.05, 0.32, 0.62), Color(0.12, 0.48, 0.28), Color(0.32, 0.34, 0.37), Color(0.52, 0.55, 0.58), Color(0.06, 0.28, 0.58), Color(0.08, 0.09, 0.1), Color(0.58, 0.28, 0.08)]
        _box(train, Vector3(0, 1.0, z), Vector3(5.62, 0.22, 12.45), stripe_colors[selected_train], false)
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
    if selected_train == 1:
        nose.scale = Vector3(0.9, 0.7, 1.05)
    elif selected_train == 2:
        var commuter_front := BoxMesh.new()
        commuter_front.size = Vector3(5.2, 2.7, 1.9)
        nose.mesh = commuter_front
        nose.scale = Vector3.ONE
    elif selected_train == 3 or selected_train == 4 or selected_train == 5 or selected_train == 7:
        var alternate_front := BoxMesh.new()
        alternate_front.size = Vector3(5.6, 3.0, 2.3) if selected_train == 4 else Vector3(5.1, 2.6, 1.7)
        nose.mesh = alternate_front
        nose.scale = Vector3.ONE
    elif selected_train == 6:
        nose.scale = Vector3(1.0, 0.95, 0.9)
    nose.position = Vector3(0, 2.0, -20.7)
    nose.material_override = _mat(Color(0.82, 0.85, 0.86), 0.35, 0.08)
    train.add_child(nose)
    _box(train, Vector3(0, 3.83, -13.0), Vector3(1.2, 0.22, 4.0), Color(0.14, 0.16, 0.18), false, 0.6)
    if roof_walkable:
        # Continuous synchronized roof deck: no gaps between the three cars.
        var roof_body := AnimatableBody3D.new()
        roof_body.name = "TrainRoofCollision"
        roof_body.position = Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train], 0)
        roof_body.sync_to_physics = true
        train.add_child(roof_body)
        var roof_collision := CollisionShape3D.new()
        var roof_shape := BoxShape3D.new()
        roof_shape.size = Vector3(5.35, 0.30, 39.0)
        roof_collision.shape = roof_shape
        roof_body.add_child(roof_collision)
        for side in [-1, 1]:
            var side_body := AnimatableBody3D.new()
            side_body.position = Vector3(float(side) * 2.58, TRAIN_ROOF_HEIGHTS[selected_train] - 0.65, 0)
            side_body.sync_to_physics = true
            train.add_child(side_body)
            var side_collision := CollisionShape3D.new()
            var side_shape := BoxShape3D.new()
            side_shape.size = Vector3(0.18, 1.25, 38.0)
            side_collision.shape = side_shape
            side_body.add_child(side_collision)
        _box(train, Vector3(0, TRAIN_ROOF_HEIGHTS[selected_train] + 0.03, 0), Vector3(5.4, 0.06, 38), Color(0.67, 0.7, 0.72), true)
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
    for i in range(22):
        var x := rng.randf_range(-45, 45)
        var z := rng.randf_range(-35, 35)
        if absf(x) < 8 and absf(z) < 8:
            continue
        _tree(Vector3(x, 0, z), rng.randf_range(0.8, 1.5))

func _tree(pos: Vector3, scale_value: float) -> void:
    var tree_parent: Node3D = scenery_root if is_instance_valid(scenery_root) else world_root
    _cylinder(tree_parent, pos + Vector3(0, 2.0 * scale_value, 0), 0.28 * scale_value, 4.0 * scale_value, Color(0.20, 0.12, 0.065))
    for branch in range(1):
        var branch_mesh := MeshInstance3D.new()
        var branch_shape := CylinderMesh.new()
        branch_shape.top_radius = 0.035 * scale_value
        branch_shape.bottom_radius = 0.11 * scale_value
        branch_shape.height = 1.5 * scale_value
        branch_mesh.mesh = branch_shape
        branch_mesh.position = pos + Vector3(cos(float(branch) * TAU / 3.0) * 0.5 * scale_value, 2.8 * scale_value, sin(float(branch) * TAU / 3.0) * 0.5 * scale_value)
        branch_mesh.rotation.z = cos(float(branch) * TAU / 3.0) * 0.5
        branch_mesh.rotation.x = sin(float(branch) * TAU / 3.0) * 0.5
        branch_mesh.material_override = _mat(Color(0.22, 0.13, 0.07), 1.0)
        tree_parent.add_child(branch_mesh)
    for crown_index in range(2):
        var crown := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radius = (1.25 if crown_index == 0 else 1.05) * scale_value
        mesh.height = (2.5 if crown_index == 0 else 2.0) * scale_value
        crown.mesh = mesh
        var angle := float(crown_index) * TAU / 3.0
        crown.position = pos + Vector3(cos(angle) * 0.72 * scale_value, (3.5 if crown_index == 0 else 4.25) * scale_value, sin(angle) * 0.72 * scale_value)
        crown.material_override = _mat(Color(0.055, 0.22, 0.075), 1.0)
        crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        crown.visibility_range_end = 85.0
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
    var in_lobby := phase == Phase.LOBBY
    lobby_title.visible = in_lobby
    lobby_start.visible = in_lobby and not lobby_settings_open
    lobby_train.visible = in_lobby and not lobby_settings_open
    lobby_map.visible = in_lobby and not lobby_settings_open
    lobby_settings.visible = in_lobby and not lobby_settings_open
    lobby_resolution.visible = in_lobby and lobby_settings_open
    lobby_graphics.visible = in_lobby and lobby_settings_open
    lobby_back.visible = in_lobby and lobby_settings_open
    lobby_render_distance.visible = in_lobby and lobby_settings_open
    status_label.visible = not in_lobby
    joystick_base.visible = not in_lobby and phase != Phase.DEAD
    speed_slider.visible = phase == Phase.TRAIN
    panto_button.visible = phase == Phase.TRAIN
    rope_button.visible = phase == Phase.TRAIN
    car_button.visible = phase == Phase.TRAIN
    forest_button.visible = phase == Phase.STATION
    transfer_button.visible = phase == Phase.TRAIN and speed_kmh > 120.0
    run_button.visible = phase == Phase.FOREST or phase == Phase.TOWN
    jump_button.visible = phase != Phase.DEAD
    interact_button.visible = phase != Phase.LOBBY and _can_interact()
    interact_button.text = _context_action()
    if phase == Phase.DEAD:
        interact_button.text = "РЕСТАРТ"
    panto_button.text = "ПАНТОГРАФ ОПУЩЕН" if pantograph_down else "ОПУСТИТЬ ПАНТОГРАФ"
    rope_button.text = "ВЕРЁВКА ЗАКРЕПЛЕНА" if rope_fixed else "ПРИВЯЗАТЬ ВЕРЁВКУ"
    car_button.text = "ВАГОН %d/3 • СМЕНИТЬ" % current_car
    speed_slider.max_value = train_top_speeds[selected_train]
    speed_slider.value = speed_kmh
    lobby_train.text = "ПОЕЗД: %s  ›" % train_names[selected_train]
    lobby_map.text = "КАРТА: %s  ›" % (["ГОРОД И ВОКЗАЛ", "ЛЕСНАЯ ЛИНИЯ", "ПРИГОРОД"][selected_map])
    lobby_resolution.text = "РАЗРЕШЕНИЕ: %s" % (["ЭКОНОМ", "СТАНДАРТ", "ВЫСОКОЕ"][resolution_mode])
    lobby_render_distance.text = "ПРОРИСОВКА: %s" % (["60 М • МАКС. FPS", "120 М • БАЛАНС", "220 М • ДАЛЬНО"][render_distance_mode])
    lobby_render_distance.text = "ПРОРИСОВКА: %s" % (["60 М • МАКС. FPS", "120 М • БАЛАНС", "220 М • ДАЛЬНО"][render_distance_mode])
    lobby_graphics.text = "ГРАФИКА: %s" % (["НИЗКАЯ", "СРЕДНЯЯ", "ВЫСОКАЯ"][graphics_level])
    _update_hud()

func _can_interact() -> bool:
    if phase == Phase.DEAD or phase == Phase.OTHER_TRAIN:
        return true
    if phase == Phase.TRAIN:
        return speed_kmh <= 1.0
    if phase == Phase.FOREST:
        var target := transfer_train_pos if mask_worn else Vector3(forest_bunker_x, 0, 0)
        return player.global_position.distance_to(target) < (4.5 if mask_worn else 7.0)
    if phase == Phase.BUNKER:
        if not mask_owned:
            return player.global_position.distance_to(Vector3(forest_bunker_x + 1.0, 0, -1.5)) < 3.5
        return true
    if phase == Phase.TOWN:
        if player.global_position.distance_to(Vector3(7, 0, 18)) < 9.0: return true
        return _near_house_door()
    if phase == Phase.HOUSE:
        if player.global_position.distance_to(Vector3(0, 0, 8.7)) < 2.8: return true
        for i in range(house_loot_positions.size()):
            if not house_loot_taken[i] and player.global_position.distance_to(house_loot_positions[i]) < 3.4: return true
        return false
    if phase == Phase.APARTMENT:
        return player.global_position.distance_to(Vector3(17.0, 0, 36.0)) < 3.5
    if phase == Phase.STATION:
        return is_instance_valid(train_root) and player.global_position.distance_to(Vector3(0, 0, -2.0)) < 13.0
    return false

func _refresh_context_button() -> void:
    if not is_instance_valid(interact_button) or phase == Phase.LOBBY: return
    var can_use := _can_interact()
    interact_button.visible = can_use
    if can_use:
        interact_button.text = _context_action()

func _context_action() -> String:
    match phase:
        Phase.LOBBY: return "НАЧАТЬ ИГРУ"
        Phase.APARTMENT: return "ЗАКРЫТЬ ДВЕРЬ" if door_opening else "ОТКРЫТЬ ДВЕРЬ"
        Phase.TOWN:
            if _near_house_door():
                if active_door.get_meta("open", false):
                    return "ЗАКРЫТЬ ДВЕРЬ"
                return "ОТКРЫТЬ ДВЕРЬ" if active_door.get_meta("kind", "") == "apartment" else "ВОЙТИ В ДОМ"
            return "ОТКРЫТЬ ДВЕРЬ"
        Phase.HOUSE:
            for i in range(house_loot_positions.size()):
                if not house_loot_taken[i] and player.global_position.distance_to(house_loot_positions[i]) < 3.4: return "ОБЫСКАТЬ: %s" % ["ШКАФ","КОМОД","СЕЙФ"][i]
            if player.global_position.distance_to(Vector3(0, 0, 8.7)) < 2.8: return "ВЫЙТИ НА УЛИЦУ"
            return "ПОДОЙДИ К ШКАФУ ИЛИ К ВЫХОДУ"
        Phase.STATION: return "ЗАПРЫГНУТЬ НА ПОЕЗД И ПОЕХАТЬ"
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
        Phase.LOBBY:
            _lobby_start()
        Phase.APARTMENT:
            if player.global_position.distance_to(Vector3(0, 0, 5.15)) < 3.5:
                door_opening = not door_opening
                status_label.text = "ДВЕРЬ ОТКРЫТА • ВЫХОДИ ЧЕРЕЗ НЕЁ" if door_opening else "ДВЕРЬ ЗАКРЫТА"
            else:
                status_label.text = "ПОДОЙДИ К ВХОДНОЙ ДВЕРИ"
        Phase.TOWN:
            if player.global_position.distance_to(Vector3(7,0,18)) < 9.0:
                var item: Dictionary = shop_items[shop_item_index]
                if cash_rubles >= int(item.price):
                    cash_rubles -= int(item.price)
                    inventory_items.append(str(item.name))
                    status_label.text = "КУПЛЕНО: %s • ОСТАТОК %d ₽" % [item.name,cash_rubles]
                    shop_item_index = (shop_item_index+1)%shop_items.size()
                else: status_label.text = "НЕ ХВАТАЕТ ДЕНЕГ • НУЖНО %d ₽" % int(item.price)
            elif _near_house_door():
                if active_door.get_meta("kind", "") == "apartment":
                    var is_open: bool = active_door.get_meta("open", false)
                    active_door.set_meta("open", not is_open)
                    status_label.text = "ДВЕРЬ КВАРТИРЫ ОТКРЫТА • ВЫХОДИ НА УЛИЦУ" if not is_open else "ДВЕРЬ КВАРТИРЫ ЗАКРЫТА"
                else:
                    current_house_id = int(active_door.get_meta("house_id",0))
                    return_door_position = active_door.global_position
                    var outward: Vector3 = (player.global_position - active_door.global_position).normalized()
                    if outward.length() < 0.1: outward = Vector3(0, 0, 1)
                    return_position = active_door.global_position + outward * 7.0
                    return_position.y = 0.02
                    _set_phase(Phase.HOUSE)
                    status_label.text = "ЧУЖОЙ ДОМ • ОБЫЩИ КОМНАТЫ И ВЫХОДИ"
            else: status_label.text = "ИССЛЕДУЙ ГОРОД • ИЩИ ДОМА И ОРУЖЕЙНЫЙ МАГАЗИН"
        Phase.HOUSE:
            var searched := false
            for i in range(house_loot_positions.size()):
                if not house_loot_taken[i] and player.global_position.distance_to(house_loot_positions[i]) < 3.4:
                    house_loot_taken[i] = true
                    var amount := rng.randi_range(35,180) if i < 2 else rng.randi_range(120,350)
                    cash_rubles += amount
                    status_label.text = "НАЙДЕНО %d ₽ • ВСЕГО %d ₽" % [amount,cash_rubles]
                    searched = true
                    break
            if not searched:
                if player.global_position.distance_to(Vector3(0,0,8.7)) < 2.8:
                    _set_phase(Phase.TOWN)
                    player.global_position = return_position
                    player.velocity = Vector3.ZERO
                    status_label.text = "ТЫ ВЕРНУЛСЯ НА УЛИЦУ"
                else:
                    status_label.text = "ПОДОЙДИ К СЕЙФУ, ШКАФУ ИЛИ К ВЫХОДУ"
        Phase.STATION:
            if is_instance_valid(train_root) and player.global_position.distance_to(Vector3(0, 0, -2.0)) < 13.0:
                current_car = 1
                _board_train()
            else:
                status_label.text = "ПОДОЙДИ К ПОЕЗДУ И НАЖМИ «ЗАПРЫГНУТЬ»"
        Phase.TRAIN:
            if speed_kmh <= 1.0:
                running = true
                _set_phase(Phase.FOREST)
                status_label.text = "ТЫ В ЛЕСУ! БЕГИ К УКРЫТИЮ, ТБ ПРЕСЛЕДУЕТ ТЕБЯ"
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
    if player.get_parent() == train_root:
        player.reparent(self, true)
    speed_kmh = 0.0
    target_speed_kmh = 0.0
    stopped_time = 0.0
    threat = 0.0
    pantograph_down = false
    rope_fixed = false
    mask_owned = false
    mask_in_hand = false
    mask_worn = false
    current_car = 1
    running = false
    door_opening = false
    guard_alert = false
    lobby_settings_open = false
    _set_phase(Phase.LOBBY)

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
    player.position.z = float(current_car - 2) * 13.0
    status_label.text = "Ты перешёл на вагон %d" % current_car
    _refresh_ui()

func _toggle_run() -> void:
    running = not running
    run_button.text = "БЕГ ВКЛЮЧЁН" if running else "БЕГ"

func _jump() -> void:
    if is_instance_valid(player):
        jump_requested = true

func _move_forward() -> void:
    move_axis.y = -1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.y = 0.0

func _move_back() -> void:
    move_axis.y = 1.0
    await get_tree().create_timer(0.18).timeout
    move_axis.y = 0.0

func _on_speed_changed(value: float) -> void:
    target_speed_kmh = clampf(value, 0.0, train_top_speeds[selected_train])

func _update_hud() -> void:
    if not is_instance_valid(status_label):
        return
    match phase:
        Phase.LOBBY: status_label.text = "ЛОББИ • ВЫБЕРИ ПОЕЗД И КАРТУ"
        Phase.APARTMENT: status_label.text = "КВАРТИРА • ОТКРОЙ ДВЕРЬ И ВЫЙДИ НОГАМИ"
        Phase.TOWN: status_label.text = "ГОРОД • ИДИ К ВОКЗАЛУ • ЗАЛЕЗАЙ ПО ЛЕСТНИЦЕ НА ПОЕЗД"
        Phase.HOUSE: status_label.text = "ЧУЖОЙ ДОМ • ОБЫСКАЙ ШКАФЫ И СЕЙФ"
        Phase.STATION: status_label.text = "ВОКЗАЛ • Найди лестницу и залезь на Сапсан"
        Phase.TRAIN:
            status_label.text = "%s • %d км/ч / %d   |   ТБ: %d%%   |   ВАГОН %d/3" % [train_names[selected_train], int(speed_kmh), int(train_top_speeds[selected_train]), int(threat * 100.0), current_car]
        Phase.FOREST: status_label.text = "ЛЕС • Найди случайное бомбоубежище и спрячься"
        Phase.BUNKER:
            status_label.text = "БОМБОУБЕЖИЩЕ • ПРОТИВОГАЗ: %s" % ("НАДЕТ" if mask_worn else ("В РУКЕ" if mask_in_hand else ("ЕСТЬ" if mask_owned else "НА ПОЛКЕ")))
        Phase.OTHER_TRAIN: status_label.text = "ПЕРЕСАДКА • ТБ потерял твой след"
        Phase.DEAD: status_label.text = "ТЫ ПРОИГРАЛ • Нажми рестарт"
    if phase == Phase.TOWN or phase == Phase.HOUSE: status_label.text += "   |   ДЕНЬГИ: %d ₽" % cash_rubles

func _input(event: InputEvent) -> void:
    if phase == Phase.LOBBY:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            var viewport_size := get_viewport().get_visible_rect().size
            if event.position.x < viewport_size.x * 0.42 and event.position.y > viewport_size.y * 0.48 and not _touch_over_button(event.position):
                joystick_touch = event.index
                joystick_origin = joystick_base.get_global_rect().get_center()
                dragging_joystick = true
                joystick_base.visible = true
                joystick_knob.position = (joystick_base.size - joystick_knob.size) * 0.5
            elif event.position.x >= viewport_size.x * 0.42 and not _touch_over_button(event.position):
                look_touch = event.index
        else:
            if event.index == joystick_touch:
                joystick_touch = -1
                dragging_joystick = false
                move_axis = Vector2.ZERO
                joystick_base.visible = true
            if event.index == look_touch:
                look_touch = -1
    elif event is InputEventScreenDrag:
        if event.index == joystick_touch:
            var offset: Vector2 = event.position - joystick_origin
            move_axis = (offset / 62.0).limit_length(1.0)
            var knob_offset := move_axis * 43.0
            joystick_knob.position = (joystick_base.size - joystick_knob.size) * 0.5 + knob_offset
        elif event.index == look_touch:
            look_delta += event.relative
    elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
        look_delta += event.relative


func _decorate_station() -> void:
    # Improve the track bed so sleepers and rail hardware remain visible.
    _box(world_root, Vector3(0, -0.02, -57), Vector3(10.0, 0.10, 120), Color(0.30, 0.29, 0.27), false)
    for tie in range(60):
        var tz := 1.0 - float(tie) * 2.0
        _box(world_root, Vector3(0, 0.31, tz), Vector3(4.0, 0.10, 0.28), Color(0.18, 0.12, 0.08), false)
        for rx in [-1.25, 1.25]:
            _box(world_root, Vector3(rx, 0.43, tz), Vector3(0.25, 0.05, 0.10), Color(0.08, 0.09, 0.10), false, 0.7)
    # Platform tactile paving, benches, bins and passenger information.
    for side in [-1, 1]:
        var sx := float(side)
        _box(world_root, Vector3(sx * 4.65, 0.49, -57), Vector3(0.34, 0.06, 116), Color(0.91, 0.69, 0.20), false)
        for n in range(28):
            _box(world_root, Vector3(sx * 4.65, 0.53, -2.0 - float(n) * 4.0), Vector3(0.30, 0.025, 0.12), Color(0.98, 0.84, 0.42), false)
        for z in [-22.0, -49.0, -76.0]:
            _box(world_root, Vector3(sx * 8.5, 0.93, z), Vector3(2.0, 0.13, 0.48), Color(0.28, 0.17, 0.10), false)
            for leg in [-0.72, 0.72]:
                _box(world_root, Vector3(sx * 8.5 + leg, 0.58, z), Vector3(0.10, 0.65, 0.10), Color(0.10, 0.13, 0.15), false, 0.6)
        for z in [-35.0, -68.0]:
            _cylinder(world_root, Vector3(sx * 10.0, 0.70, z), 0.28, 0.88, Color(0.12, 0.25, 0.20))
            _cylinder(world_root, Vector3(sx * 10.0, 1.16, z), 0.31, 0.08, Color(0.08, 0.10, 0.11))
    # Steel canopy supports, crossbeams and overhead lamps.
    for z in [-25.0, -40.0, -55.0, -70.0, -85.0]:
        for x in [-13.0, 13.0]:
            _box(world_root, Vector3(x, 2.65, z), Vector3(0.22, 5.3, 0.22), Color(0.12, 0.16, 0.19), false, 0.65)
        _box(world_root, Vector3(0, 5.28, z), Vector3(26.0, 0.18, 0.22), Color(0.14, 0.18, 0.21), false, 0.65)
        for x in [-9.0, 0.0, 9.0]:
            _box(world_root, Vector3(x, 5.12, z), Vector3(1.0, 0.07, 0.28), Color(0.96, 0.84, 0.61), false)
    # More recognizable station facade and glazed entrance.
    _box(world_root, Vector3(0, 5.0, -105.0), Vector3(46.0, 10.0, 0.8), Color(0.31, 0.36, 0.39))
    for x in range(-20, 21, 5):
        _box(world_root, Vector3(float(x), 4.9, -104.55), Vector3(4.1, 7.8, 0.08), Color(0.055, 0.20, 0.28), false, 0.15)
        _box(world_root, Vector3(float(x), 0.95, -104.48), Vector3(4.1, 0.12, 0.12), Color(0.18, 0.22, 0.24), false)
    _box(world_root, Vector3(0, 9.3, -104.4), Vector3(18.0, 1.1, 0.12), Color(0.08, 0.18, 0.23), false)
    _label3d("ВОКЗАЛ • ГЛАВНЫЙ ВХОД", Vector3(-8.0, 9.4, -104.1), 0.42, Color.WHITE)
    _label3d("КАССЫ  →     ВЫХОД  →     ПЛАТФОРМЫ", Vector3(-10.0, 2.8, -102.8), 0.22, Color(0.94, 0.90, 0.72))
    # Platform lighting and overhead catenary structures.
    for z in [-18.0, -42.0, -66.0, -90.0]:
        for x in [-16.0, 16.0]:
            _cylinder(world_root, Vector3(x, 3.4, z), 0.10, 6.8, Color(0.13, 0.16, 0.18))
            _box(world_root, Vector3(x, 6.85, z), Vector3(1.0, 0.16, 0.40), Color(0.95, 0.82, 0.55), false)
        _box(world_root, Vector3(0, 8.0, z), Vector3(34.0, 0.12, 0.14), Color(0.18, 0.20, 0.22), false, 0.7)
    _label3d("ПЛАТФОРМА 1", Vector3(-11.0, 2.2, -18.0), 0.28, Color.WHITE)
    _label3d("САПСАН • ПОСАДКА", Vector3(5.5, 2.2, -27.0), 0.26, Color(1.0, 0.82, 0.38))


func _decorate_town() -> void:
    # Sidewalks and curbs give the road a readable street profile.
    for side in [-1, 1]:
        var sx := float(side)
        _box(world_root, Vector3(sx * 9.2, 0.10, -22.0), Vector3(3.0, 0.22, 174.0), Color(0.47, 0.47, 0.44), false)
        _box(world_root, Vector3(sx * 10.8, 0.18, -22.0), Vector3(0.22, 0.35, 174.0), Color(0.66, 0.64, 0.57), false)
        for z in range(50, -95, -8):
            _box(world_root, Vector3(sx * 9.2, 0.225, float(z)), Vector3(2.8, 0.018, 0.035), Color(0.35, 0.36, 0.35), false)
    # Road markings and pedestrian crossings.
    for z in range(40, -85, -12):
        _box(world_root, Vector3(0, 0.075, float(z)), Vector3(0.16, 0.018, 4.0), Color(0.88, 0.84, 0.68), false)
    for stripe in range(7):
        _box(world_root, Vector3(-4.5 + float(stripe) * 1.5, 0.08, 12.0), Vector3(1.0, 0.025, 4.0), Color(0.90, 0.89, 0.82), false)
    # Streetlights with arms and warm light housings.
    for z in [42.0, 18.0, -6.0, -30.0, -54.0, -78.0]:
        for side in [-1, 1]:
            var lx := float(side) * 12.0
            _cylinder(world_root, Vector3(lx, 3.1, z), 0.10, 6.2, Color(0.12, 0.14, 0.16))
            _box(world_root, Vector3(lx - float(side) * 0.65, 6.15, z), Vector3(1.35, 0.12, 0.12), Color(0.15, 0.17, 0.18), false, 0.45)
            _box(world_root, Vector3(lx - float(side) * 1.2, 6.0, z), Vector3(0.52, 0.16, 0.36), Color(0.95, 0.82, 0.57), false)
    # Parked cars with separate glass, bumpers and wheels.
    for car_index in range(4):
        var cz := 31.0 - float(car_index) * 25.0
        var cx := -11.5 if car_index % 2 == 0 else 11.5
        var car_color: Color = [Color(0.58, 0.10, 0.09), Color(0.12, 0.22, 0.30), Color(0.65, 0.66, 0.62), Color(0.16, 0.18, 0.19)][car_index]
        _box(world_root, Vector3(cx, 0.72, cz), Vector3(2.0, 0.82, 4.2), car_color, false)
        _box(world_root, Vector3(cx, 1.30, cz - 0.25), Vector3(1.65, 0.55, 2.0), Color(0.08, 0.18, 0.24), false)
        _box(world_root, Vector3(cx, 0.38, cz - 2.12), Vector3(2.05, 0.24, 0.18), Color(0.12, 0.13, 0.14), false)
        _box(world_root, Vector3(cx, 0.38, cz + 2.12), Vector3(2.05, 0.24, 0.18), Color(0.12, 0.13, 0.14), false)
        for wheel_x in [-0.88, 0.88]:
            for wheel_z in [-1.3, 1.3]:
                _cylinder(world_root, Vector3(cx + wheel_x, 0.42, cz + wheel_z), 0.38, 0.22, Color(0.055, 0.06, 0.065))
        for lamp_x in [-0.62, 0.62]:
            _box(world_root, Vector3(cx + lamp_x, 0.84, cz - 2.16), Vector3(0.32, 0.18, 0.06), Color(0.95, 0.88, 0.65), false)
    # Shopfronts, awnings, balconies and fenced yards break up blank facades.
    for side in [-1, 1]:
        for n in range(4):
            var hx := float(side) * 15.0
            var hz := 20.0 - float(n) * 22.0
            _box(world_root, Vector3(hx, 2.95, hz + 5.78), Vector3(3.2, 0.16, 0.65), Color(0.20, 0.28, 0.34), false)
            _box(world_root, Vector3(hx, 2.48, hz + 5.72), Vector3(2.5, 0.9, 0.08), Color(0.07, 0.23, 0.31), false)
            for post_x in [-1.4, 1.4]:
                _box(world_root, Vector3(hx + post_x, 1.2, hz + 5.85), Vector3(0.12, 2.4, 0.12), Color(0.24, 0.22, 0.19), false)
            _box(world_root, Vector3(hx, 4.38, hz), Vector3(9.0, 0.16, 11.0), Color(0.22, 0.20, 0.18), false)
    # Roadside power poles and overhead cables.
    for z in [48.0, 18.0, -12.0, -42.0, -72.0]:
        _cylinder(world_root, Vector3(-23.0, 4.2, z), 0.12, 8.4, Color(0.23, 0.18, 0.13))
        _box(world_root, Vector3(-23.0, 8.0, z), Vector3(2.2, 0.14, 0.14), Color(0.20, 0.17, 0.13), false)
        for wire_x in [-0.8, 0.0, 0.8]:
            _cylinder(world_root, Vector3(-23.0 + wire_x, 7.8, z), 0.045, 0.55, Color(0.16, 0.17, 0.17))
    _label3d("ОСТОРОЖНО • ЖЕЛЕЗНОДОРОЖНЫЙ ПЕРЕЕЗД", Vector3(-6.0, 2.8, -5.0), 0.22, Color(1.0, 0.80, 0.28))
