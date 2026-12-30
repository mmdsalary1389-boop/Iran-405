extends Node3D

@onready var car: CharacterBody3D = $Car
@onready var sun: DirectionalLight3D = $DirectionalLight3D
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var speed_label: Label
var distance_label: Label
var status_label: Label
var touch_actions: Dictionary = {}
var traffic: Array[Node3D] = []
var distance_m := 0.0
var night_mode := false
var rainy := false
var driving := false
var traffic_pause: Dictionary = {}
var wet_road_material: StandardMaterial3D
var ui_root: Control
var lobby: Control
var game_hud: Control
var sun_mesh: MeshInstance3D
var city_limit := 230.0

func _ready() -> void:
    _setup_environment()
    _build_city()
    _build_hud()
    _spawn_traffic()
    _show_lobby()

func _process(delta: float) -> void:
    if not driving:
        return
    distance_m += maxf(car.current_speed, 0.0) * delta
    speed_label.text = "سرعت  %03d km/h" % int(absf(car.current_speed) * 3.6)
    distance_label.text = "مسافت  %.2f km" % (distance_m / 1000.0)
    _update_traffic(delta)
    _check_traffic_collisions()
    _keep_car_in_city()

func _input(event: InputEvent) -> void:
    if not driving:
        return
    if event is InputEventScreenTouch:
        if event.pressed:
            var action := _touch_action_at(event.position)
            if action != "":
                touch_actions[event.index] = {"action": action, "position": event.position}
        else:
            touch_actions.erase(event.index)
        _apply_touch_actions()
    elif event is InputEventScreenDrag and touch_actions.has(event.index):
        var touch: Dictionary = touch_actions[event.index]
        touch["position"] = event.position
        touch_actions[event.index] = touch
        _apply_touch_actions()

func _touch_action_at(point: Vector2) -> String:
    var size := get_viewport().get_visible_rect().size
    if point.y < size.y * 0.62:
        return ""
    if point.x < size.x * 0.48:
        return "steer"
    return "brake" if point.x < size.x * 0.74 else "gas"

func _apply_touch_actions() -> void:
    var steering := 0.0
    var size := get_viewport().get_visible_rect().size
    var wheel_center := size.x * 0.24
    var wheel_range := size.x * 0.20
    car.touch_gas = false
    car.touch_brake = false
    for touch_value in touch_actions.values():
        var touch: Dictionary = touch_value
        var action: String = touch.get("action", "")
        var point: Vector2 = touch.get("position", Vector2.ZERO)
        if action == "steer":
            steering = clampf((point.x - wheel_center) / wheel_range, -1.0, 1.0)
        elif action == "gas":
            car.touch_gas = true
        elif action == "brake":
            car.touch_brake = true
    car.touch_steer = steering
    car.touch_left = false
    car.touch_right = false

func _setup_environment() -> void:
    var env := world_environment.environment
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky_material.sky_top_color = Color(0.12, 0.35, 0.68)
    sky_material.sky_horizon_color = Color(0.72, 0.78, 0.84)
    sky_material.ground_bottom_color = Color(0.18, 0.2, 0.17)
    sky_material.ground_horizon_color = Color(0.55, 0.58, 0.52)
    sky.sky_material = sky_material
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.62, 0.68, 0.78)
    env.ambient_light_energy = 0.72
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = true
    # High-quality ambient occlusion (rendered by supported Forward+ devices).
    env.ssao_enabled = true
    env.ssao_radius = 2.0
    env.ssao_intensity = 1.35
    env.ssao_power = 1.4
    sun.rotation_degrees = Vector3(-12.0, -28.0, 0.0)
    sun.shadow_enabled = true
    sun.shadow_blur = 4
    sun.directional_shadow_max_distance = 160.0
    sun.light_energy = 1.05
    sun.light_color = Color(1.0, 0.68, 0.42)
    _make_sun_disc()
    _add_city_reflection_probe()

func _make_sun_disc() -> void:
    sun_mesh = MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 7.0
    sphere.height = 14.0
    sun_mesh.mesh = sphere
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color(1.0, 0.78, 0.34)
    mat.emission_enabled = true
    mat.emission = Color(1.0, 0.55, 0.18)
    mat.emission_energy_multiplier = 2.2
    sun_mesh.material_override = mat
    sun_mesh.position = Vector3(-95, 105, -175)
    add_child(sun_mesh)

func _build_city() -> void:
    var ground := StaticBody3D.new()
    ground.name = "CityGround"
    var ground_mesh := MeshInstance3D.new()
    var plane := BoxMesh.new()
    plane.size = Vector3(520, 1.0, 520)
    ground_mesh.mesh = plane
    var ground_mat := StandardMaterial3D.new()
    ground_mat.albedo_color = Color(0.25, 0.31, 0.22)
    ground_mat.roughness = 1.0
    ground_mesh.material_override = ground_mat
    ground.add_child(ground_mesh)
    var ground_shape := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = plane.size
    ground_shape.shape = box
    ground.add_child(ground_shape)
    ground.position.y = -0.65
    add_child(ground)

    var road_mat := _make_asphalt_material(false)
    var line_mat := StandardMaterial3D.new()
    line_mat.albedo_color = Color(0.88, 0.82, 0.62)
    line_mat.emission_enabled = true
    line_mat.emission = Color(0.12, 0.1, 0.04)
    for i in range(-4, 5):
        _add_city_box("RoadEastWest", Vector3(0, -0.08, i * 48.0), Vector3(520, 0.12, 13), road_mat, false)
        _add_city_box("RoadNorthSouth", Vector3(i * 48.0, -0.075, 0), Vector3(13, 0.13, 520), road_mat, false)
        for j in range(-10, 11):
            _add_city_box("LaneMark", Vector3(j * 23.0, 0.01, i * 48.0), Vector3(5.0, 0.025, 0.18), line_mat, false)
            _add_city_box("LaneMark", Vector3(i * 48.0, 0.01, j * 23.0), Vector3(0.18, 0.025, 5.0), line_mat, false)
    _add_asphalt_cracks(road_mat)
    _add_wet_puddles()
    _add_city_buildings()

func _add_city_box(node_name: String, pos: Vector3, dimensions: Vector3, material: Material, solid: bool) -> void:
    var holder: Node3D
    if solid:
        holder = StaticBody3D.new()
        var shape := CollisionShape3D.new()
        var collision := BoxShape3D.new()
        collision.size = dimensions
        shape.shape = collision
        holder.add_child(shape)
    else:
        holder = Node3D.new()
    holder.name = node_name
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    mesh_node.mesh = mesh
    mesh_node.material_override = material
    holder.add_child(mesh_node)
    holder.position = pos
    add_child(holder)


func _make_asphalt_material(wet: bool) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.19, 0.20, 0.21) if wet else Color(0.075, 0.082, 0.09)
    material.roughness = 0.2 if wet else 0.86
    material.metallic = 0.12 if wet else 0.0

    var albedo_noise := NoiseTexture2D.new()
    var noise := FastNoiseLite.new()
    noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
    noise.frequency = 0.075
    noise.fractal_octaves = 4
    albedo_noise.noise = noise
    albedo_noise.width = 512
    albedo_noise.height = 512
    albedo_noise.seamless = true
    material.albedo_texture = albedo_noise

    var normal_noise := NoiseTexture2D.new()
    var normal_source := FastNoiseLite.new()
    normal_source.noise_type = FastNoiseLite.TYPE_SIMPLEX
    normal_source.frequency = 0.11
    normal_source.fractal_octaves = 3
    normal_noise.noise = normal_source
    normal_noise.width = 512
    normal_noise.height = 512
    normal_noise.as_normal_map = true
    normal_noise.bump_strength = 0.7
    material.normal_enabled = true
    material.normal_texture = normal_noise

    var rough_noise := NoiseTexture2D.new()
    var rough_source := FastNoiseLite.new()
    rough_source.noise_type = FastNoiseLite.TYPE_CELLULAR
    rough_source.frequency = 0.045
    rough_noise.noise = rough_source
    rough_noise.width = 512
    rough_noise.height = 512
    material.roughness_texture = rough_noise
    return material

func _add_wet_puddles() -> void:
    var puddle_material := StandardMaterial3D.new()
    puddle_material.albedo_color = Color(0.12, 0.16, 0.19, 0.82)
    puddle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    puddle_material.roughness = 0.07
    puddle_material.metallic = 0.28
    for i in range(46):
        var puddle := MeshInstance3D.new()
        var mesh := SphereMesh.new()
        mesh.radial_segments = 24
        mesh.rings = 12
        mesh.radius = randf_range(0.45, 1.8)
        mesh.height = 0.025
        puddle.mesh = mesh
        puddle.material_override = puddle_material
        var x := randf_range(-220.0, 220.0)
        var z := randf_range(-220.0, 220.0)
        if minf(absf(x - roundf(x / 48.0) * 48.0), absf(z - roundf(z / 48.0) * 48.0)) > 6.0:
            continue
        puddle.position = Vector3(x, 0.025, z)
        puddle.scale = Vector3(randf_range(1.0, 1.8), 1.0, randf_range(0.65, 1.2))
        add_child(puddle)

func _add_city_reflection_probe() -> void:
    var probe := ReflectionProbe.new()
    probe.name = "WetRoadReflectionProbe"
    probe.position = Vector3(0.0, 4.0, 0.0)
    probe.size = Vector3(220.0, 35.0, 220.0)
    probe.intensity = 1.15
    probe.max_distance = 180.0
    probe.update_mode = ReflectionProbe.UPDATE_ALWAYS
    add_child(probe)

func _add_asphalt_cracks(road_mat: Material) -> void:
    var crack_mat := StandardMaterial3D.new()
    crack_mat.albedo_color = Color(0.025, 0.027, 0.03)
    crack_mat.roughness = 1.0
    for i in range(65):
        var x := randf_range(-220.0, 220.0)
        var z := randf_range(-220.0, 220.0)
        if absf(fposmod(x + 24.0, 48.0) - 24.0) > 7.0 and absf(fposmod(z + 24.0, 48.0) - 24.0) > 7.0:
            continue
        var crack := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(randf_range(0.6, 2.8), 0.018, 0.045)
        crack.mesh = mesh
        crack.material_override = crack_mat
        crack.position = Vector3(x, 0.015, z)
        crack.rotation.y = randf_range(-0.8, 0.8)
        add_child(crack)

func _add_city_buildings() -> void:
    var palette := [Color(0.62, 0.54, 0.43), Color(0.72, 0.68, 0.58), Color(0.48, 0.52, 0.55), Color(0.75, 0.7, 0.61)]
    for x in range(-4, 5):
        for z in range(-4, 5):
            if x == 0 and z == 0:
                continue
            var bx := float(x) * 48.0
            var bz := float(z) * 48.0
            for side_x in [-1.0, 1.0]:
                for side_z in [-1.0, 1.0]:
                    var h := randf_range(8.0, 24.0)
                    var building_mat := StandardMaterial3D.new()
                    building_mat.albedo_color = palette[randi() % palette.size()]
                    building_mat.roughness = 0.92
                    var dims := Vector3(randf_range(11.0, 15.0), h, randf_range(12.0, 16.0))
                    var pos := Vector3(bx + side_x * 15.5, h * 0.5, bz + side_z * 15.5)
                    _add_city_box("CityBuilding", pos, dims, building_mat, true)
                    _add_windows(pos, dims)

func _add_windows(center: Vector3, dims: Vector3) -> void:
    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color(0.18, 0.35, 0.42)
    glass.metallic = 0.18
    glass.roughness = 0.28
    for floor_i in range(1, int(dims.y / 3.5)):
        for side in [-1.0, 1.0]:
            var window := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(0.9, 1.25, 0.08)
            window.mesh = mesh
            window.material_override = glass
            window.position = center + Vector3(side * dims.x * 0.28, -dims.y * 0.5 + floor_i * 3.0, -dims.z * 0.5 - 0.05)
            add_child(window)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    ui_root = Control.new()
    ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(ui_root)

    game_hud = Control.new()
    game_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    game_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
    ui_root.add_child(game_hud)

    var top := VBoxContainer.new()
    top.position = Vector2(18, 14)
    game_hud.add_child(top)
    speed_label = Label.new()
    speed_label.add_theme_font_size_override("font_size", 25)
    speed_label.add_theme_color_override("font_color", Color.WHITE)
    top.add_child(speed_label)
    distance_label = Label.new()
    distance_label.add_theme_font_size_override("font_size", 15)
    distance_label.add_theme_color_override("font_color", Color(0.8, 0.9, 1.0))
    top.add_child(distance_label)
    status_label = Label.new()
    status_label.add_theme_font_size_override("font_size", 14)
    status_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
    top.add_child(status_label)

    _add_touch_visual(game_hud, "◉ فرمان", 0.01, 0.60, 0.49, 0.99)
    _add_touch_visual(game_hud, "ترمز / عقب", 0.50, 0.60, 0.75, 0.99)
    _add_touch_visual(game_hud, "گاز", 0.76, 0.60, 0.99, 0.99)

    var actions := HBoxContainer.new()
    actions.position = Vector2(16, 108)
    game_hud.add_child(actions)
    _add_action_button(actions, "چراغ", _toggle_headlights)
    _add_action_button(actions, "شب/روز", _toggle_day_night)
    _add_action_button(actions, "هوا", _toggle_weather)
    _add_action_button(actions, "کابین", _toggle_camera)
    _add_action_button(actions, "منو", _show_lobby)

    lobby = Panel.new()
    lobby.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    lobby.mouse_filter = Control.MOUSE_FILTER_STOP
    ui_root.add_child(lobby)
    var center := VBoxContainer.new()
    center.anchor_left = 0.18
    center.anchor_top = 0.24
    center.anchor_right = 0.82
    center.anchor_bottom = 0.78
    center.add_theme_constant_override("separation", 18)
    lobby.add_child(center)
    var title := Label.new()
    title.text = "IRAN 405"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 38)
    center.add_child(title)
    var subtitle := Label.new()
    subtitle.text = "رانندگی آزاد در شهر"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 21)
    center.add_child(subtitle)
    var start := Button.new()
    start.text = "شروع رانندگی"
    start.custom_minimum_size = Vector2(0, 64)
    start.add_theme_font_size_override("font_size", 24)
    start.pressed.connect(_start_driving)
    center.add_child(start)
    var hint := Label.new()
    hint.text = "کنترل لمسی • نمای کابین • ترافیک شهری"
    hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    hint.add_theme_font_size_override("font_size", 15)
    center.add_child(hint)

func _add_touch_visual(parent: Control, caption: String, left: float, top: float, right: float, bottom: float) -> void:
    var button := Button.new()
    button.text = caption
    button.anchor_left = left
    button.anchor_top = top
    button.anchor_right = right
    button.anchor_bottom = bottom
    button.offset_left = 4
    button.offset_top = 4
    button.offset_right = -4
    button.offset_bottom = -4
    button.mouse_filter = Control.MOUSE_FILTER_IGNORE
    button.add_theme_font_size_override("font_size", 30)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)
    parent.add_child(button)

func _add_action_button(parent: Node, caption: String, callback: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(76, 42)
    button.add_theme_font_size_override("font_size", 15)
    button.pressed.connect(callback)
    parent.add_child(button)

func _show_lobby() -> void:
    driving = false
    touch_actions.clear()
    _apply_touch_actions()
    if lobby:
        lobby.visible = true
    if game_hud:
        game_hud.visible = false

func _start_driving() -> void:
    driving = true
    if lobby:
        lobby.visible = false
    if game_hud:
        game_hud.visible = true
    car.global_position = Vector3(0, -0.33, 0)
    car.rotation = Vector3.ZERO
    car.current_speed = 0.0
    car.set_camera_inside(false)

func _toggle_camera() -> void:
    car.set_camera_inside(not car.camera_inside)
    status_label.text = "نمای کابین" if car.camera_inside else "نمای بیرونی"

func _toggle_headlights() -> void:
    car.set_headlights(not car.headlights_on)
    status_label.text = "چراغ جلو: روشن" if car.headlights_on else "چراغ جلو: خاموش"

func _toggle_day_night() -> void:
    night_mode = not night_mode
    sun.visible = not night_mode
    sun_mesh.visible = not night_mode
    world_environment.environment.ambient_light_energy = 0.2 if night_mode else 0.8
    world_environment.environment.background_color = Color(0.012, 0.02, 0.06) if night_mode else Color(0.42, 0.65, 0.85)
    if night_mode:
        world_environment.environment.background_mode = Environment.BG_COLOR
    else:
        world_environment.environment.background_mode = Environment.BG_SKY
    status_label.text = "حالت شب" if night_mode else "حالت روز"

func _toggle_weather() -> void:
    rainy = not rainy
    var road_mat := _make_asphalt_material(rainy)
    for node in get_children():
        if node is Node3D and (node.name == "RoadEastWest" or node.name == "RoadNorthSouth"):
            var road_mesh := node.get_node_or_null("MeshInstance3D") as MeshInstance3D
            if road_mesh:
                road_mesh.material_override = road_mat
    status_label.text = "هوا: بارانی" if rainy else "هوا: صاف"

func _spawn_traffic() -> void:
    for i in range(16):
        var vehicle := StaticBody3D.new()
        vehicle.name = "TrafficVehicle"
        var body := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(1.85, 1.0, 3.8)
        body.mesh = mesh
        var paint := StandardMaterial3D.new()
        paint.albedo_color = [Color(0.72, 0.12, 0.08), Color(0.12, 0.25, 0.65), Color(0.72, 0.7, 0.62), Color(0.12, 0.13, 0.14)][i % 4]
        paint.metallic = 0.35
        paint.roughness = 0.3
        body.material_override = paint
        body.position.y = 0.65
        vehicle.add_child(body)
        var shape_node := CollisionShape3D.new()
        var shape := BoxShape3D.new()
        shape.size = Vector3(2.0, 1.4, 4.1)
        shape_node.shape = shape
        shape_node.position.y = 0.65
        vehicle.add_child(shape_node)
        var lane := [-3.0, 0.0, 3.0][i % 3]
        vehicle.position = Vector3(lane, 0.0, -30.0 - float(i) * 17.0)
        vehicle.set_meta("lane", lane)
        vehicle.set_meta("speed", randf_range(7.0, 15.0))
        vehicle.set_meta("heading", Vector3.FORWARD)
        add_child(vehicle)
        traffic.append(vehicle)

func _update_traffic(delta: float) -> void:
    for vehicle in traffic:
        var pause := float(traffic_pause.get(vehicle.get_instance_id(), 0.0))
        if pause > 0.0:
            traffic_pause[vehicle.get_instance_id()] = maxf(0.0, pause - delta)
            continue
        var lane := float(vehicle.get_meta("lane"))
        var speed := float(vehicle.get_meta("speed"))
        vehicle.position.z += speed * delta
        if vehicle.position.z > 235.0:
            vehicle.position.z = -235.0 - randf_range(0.0, 65.0)
            vehicle.position.x = lane + randf_range(-0.25, 0.25)

func _check_traffic_collisions() -> void:
    for vehicle in traffic:
        var delta := vehicle.global_position - car.global_position
        if absf(delta.x) < 1.75 and absf(delta.z) < 3.3 and absf(delta.y) < 1.5:
            car.current_speed = move_toward(car.current_speed, 0.0, 24.0)
            traffic_pause[vehicle.get_instance_id()] = 1.0
            status_label.text = "برخورد با خودرو! سرعت کم شد"
            vehicle.position.z -= 5.0
            break

func _keep_car_in_city() -> void:
    car.global_position.x = clampf(car.global_position.x, -city_limit, city_limit)
    car.global_position.z = clampf(car.global_position.z, -city_limit, city_limit)
    if car.global_position.y < -0.2:
        car.global_position.y = 0.2
        car.velocity.y = 0.0
