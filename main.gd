extends Node3D

@onready var car: CharacterBody3D = $Car
@onready var sun: DirectionalLight3D = $DirectionalLight3D
@onready var world_environment: WorldEnvironment = $WorldEnvironment

var speed_label: Label
var distance_label: Label
var status_label: Label
var dashboard_panel: Panel
var distance_m := 0.0
var night_mode := false
var rainy := false
var traffic: Array[Node3D] = []
var traffic_speed := 17.0
var wet_road_material: StandardMaterial3D

func _ready() -> void:
    _setup_environment()
    _build_hud()
    _spawn_traffic()
    _update_dashboard()

func _process(delta: float) -> void:
    distance_m += maxf(car.current_speed, 0.0) * delta
    speed_label.text = "سرعت  %03d km/h" % int(absf(car.current_speed) * 3.6)
    distance_label.text = "مسافت  %.2f km" % (distance_m / 1000.0)
    for vehicle in traffic:
        vehicle.position.z += traffic_speed * delta
        if vehicle.position.z > 18.0:
            vehicle.position.z = -150.0 - randf_range(0.0, 100.0)
            vehicle.position.x = [-3.0, 0.0, 3.0][randi() % 3]

func _setup_environment() -> void:
    var env := world_environment.environment
    env.background_mode = Environment.BG_SKY
    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()
    sky.sky_material = sky_material
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color(0.55, 0.62, 0.72)
    env.ambient_light_energy = 0.7
    env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
    env.glow_enabled = true
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 100.0

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    layer.add_child(root)

    var top := VBoxContainer.new()
    top.position = Vector2(18, 14)
    top.add_theme_constant_override("separation", 3)
    root.add_child(top)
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

    dashboard_panel = Panel.new()
    dashboard_panel.position = Vector2(18, 102)
    dashboard_panel.size = Vector2(190, 38)
    root.add_child(dashboard_panel)
    var dash_label := Label.new()
    dash_label.name = "DashboardText"
    dash_label.text = "IRAN 405  •  READY"
    dash_label.position = Vector2(10, 7)
    dash_label.add_theme_font_size_override("font_size", 14)
    dashboard_panel.add_child(dash_label)

    var controls := HBoxContainer.new()
    controls.anchor_left = 0.0
    controls.anchor_top = 1.0
    controls.anchor_right = 1.0
    controls.anchor_bottom = 1.0
    controls.offset_left = 14
    controls.offset_top = -112
    controls.offset_right = -14
    controls.offset_bottom = -14
    controls.alignment = BoxContainer.ALIGNMENT_CENTER
    controls.add_theme_constant_override("separation", 9)
    root.add_child(controls)

    var steer_box := VBoxContainer.new()
    steer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    controls.add_child(steer_box)
    var steer_title := Label.new()
    steer_title.text = "فرمان"
    steer_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    steer_box.add_child(steer_title)
    var steer_row := HBoxContainer.new()
    steer_row.alignment = BoxContainer.ALIGNMENT_CENTER
    steer_box.add_child(steer_row)
    _add_hold_button(steer_row, "⟲", "left", 64)
    _add_hold_button(steer_row, "⟳", "right", 64)

    var pedal_box := VBoxContainer.new()
    pedal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    controls.add_child(pedal_box)
    var pedal_title := Label.new()
    pedal_title.text = "رانندگی"
    pedal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pedal_box.add_child(pedal_title)
    var pedal_row := HBoxContainer.new()
    pedal_row.alignment = BoxContainer.ALIGNMENT_CENTER
    pedal_box.add_child(pedal_row)
    _add_hold_button(pedal_row, "ترمز", "brake", 76)
    _add_hold_button(pedal_row, "گاز", "gas", 76)

    var menu := HBoxContainer.new()
    menu.position = Vector2(18, 154)
    menu.add_theme_constant_override("separation", 6)
    root.add_child(menu)
    _add_action_button(menu, "چراغ", _toggle_headlights)
    _add_action_button(menu, "شب/روز", _toggle_day_night)
    _add_action_button(menu, "هوا", _toggle_weather)

func _add_hold_button(parent: Node, caption: String, action: String, width: float) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(width, 58)
    button.add_theme_font_size_override("font_size", 18)
    button.button_down.connect(func() -> void: _set_control(action, true))
    button.button_up.connect(func() -> void: _set_control(action, false))
    parent.add_child(button)

func _set_control(action: String, pressed: bool) -> void:
    match action:
        "gas": car.touch_gas = pressed
        "brake": car.touch_brake = pressed
        "left": car.touch_steering = -1.0 if pressed else 0.0
        "right": car.touch_steering = 1.0 if pressed else 0.0

func _add_action_button(parent: Node, caption: String, callback: Callable) -> void:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(76, 38)
    button.pressed.connect(callback)
    parent.add_child(button)

func _toggle_headlights() -> void:
    car.set_headlights(not car.headlights_on)
    _update_dashboard()

func _update_dashboard() -> void:
    var dash_text := dashboard_panel.get_node_or_null("DashboardText") as Label
    if dash_text:
        dash_text.add_theme_color_override("font_color", Color(0.35, 1.0, 0.55) if car.headlights_on else Color(0.55, 0.58, 0.62))
    if status_label:
        status_label.text = "چراغ جلو: روشن" if car.headlights_on else "چراغ جلو: خاموش"

func _toggle_day_night() -> void:
    night_mode = not night_mode
    if night_mode:
        world_environment.environment.background_mode = Environment.BG_COLOR
        sun.light_energy = 0.12
        sun.light_color = Color(0.45, 0.55, 0.9)
        world_environment.environment.ambient_light_energy = 0.18
        world_environment.environment.background_color = Color(0.015, 0.025, 0.07)
    else:
        world_environment.environment.background_mode = Environment.BG_SKY
        sun.light_energy = 1.2
        sun.light_color = Color(1.0, 0.92, 0.78)
        world_environment.environment.ambient_light_energy = 0.7
        world_environment.environment.background_color = Color(0.42, 0.65, 0.85)
    if status_label:
        status_label.text = "حالت شب" if night_mode else "حالت روز"

func _toggle_weather() -> void:
    rainy = not rainy
    var road_surface := get_node_or_null("Road/Surface") as MeshInstance3D
    if road_surface and road_surface.mesh:
        if wet_road_material == null:
            var source_material := road_surface.mesh.surface_get_material(0) as StandardMaterial3D
            if source_material:
                wet_road_material = source_material.duplicate() as StandardMaterial3D
                road_surface.set_surface_override_material(0, wet_road_material)
        if wet_road_material:
            wet_road_material.roughness = 0.12 if rainy else 0.42
            wet_road_material.metallic = 0.25 if rainy else 0.0
    if status_label:
        status_label.text = "هوا: بارانی" if rainy else "هوا: صاف"

func _spawn_traffic() -> void:
    for i in range(5):
        var vehicle := Node3D.new()
        vehicle.position = Vector3([-3.0, 0.0, 3.0][i % 3], 0.65, -55.0 - float(i) * 28.0)
        var body := MeshInstance3D.new()
        var mesh := BoxMesh.new()
        mesh.size = Vector3(1.7, 1.1, 3.6)
        body.mesh = mesh
        var material := StandardMaterial3D.new()
        material.albedo_color = [Color(0.72, 0.12, 0.08), Color(0.12, 0.25, 0.65), Color(0.7, 0.7, 0.68)][i % 3]
        material.metallic = 0.45
        material.roughness = 0.28
        body.material_override = material
        vehicle.add_child(body)
        add_child(vehicle)
        traffic.append(vehicle)
