extends CharacterBody3D

@export var acceleration: float = 11.0
@export var max_speed: float = 42.0
@export var reverse_speed: float = 9.0
@export var braking: float = 26.0
@export var steering_speed: float = 1.75
@export var gravity: float = 9.8

var current_speed: float = 0.0
var touch_left := false
var touch_right := false
var touch_steer := 0.0
var touch_gas := false
var touch_brake := false
var headlights_on := false
var camera_inside := false
var left_headlight: SpotLight3D
var right_headlight: SpotLight3D
@onready var outside_camera: Camera3D = $OutsideCamera
@onready var inside_camera: Camera3D = $InsideCamera

func _ready() -> void:
    _add_input("gas", KEY_W)
    _add_input("brake", KEY_S)
    _add_input("left", KEY_A)
    _add_input("right", KEY_D)
    _create_headlights()
    _add_405_body_details()
    _create_cabin_dashboard()
    set_camera_inside(false)

func _add_input(action_name: String, key: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
        var event := InputEventKey.new()
        event.physical_keycode = key
        InputMap.action_add_event(action_name, event)


func _add_405_body_details() -> void:
    var chrome := StandardMaterial3D.new()
    chrome.albedo_color = Color(0.58, 0.61, 0.64)
    chrome.metallic = 0.88
    chrome.roughness = 0.2

    var black := StandardMaterial3D.new()
    black.albedo_color = Color(0.012, 0.016, 0.02)
    black.roughness = 0.42

    var glass := StandardMaterial3D.new()
    glass.albedo_color = Color(0.025, 0.09, 0.14)
    glass.metallic = 0.22
    glass.roughness = 0.16

    # Classic 405 front grille and horizontal chrome trim.
    _add_detail_box("FrontGrille", Vector3(0, 0.79, -2.23), Vector3(0.82, 0.18, 0.055), black)
    for x in [-0.27, -0.09, 0.09, 0.27]:
        _add_detail_box("GrilleBar", Vector3(x, 0.79, -2.265), Vector3(0.025, 0.15, 0.018), chrome)
    _add_detail_box("FrontChromeTrim", Vector3(0, 0.61, -2.235), Vector3(1.55, 0.035, 0.035), chrome)
    _add_detail_box("RearChromeTrim", Vector3(0, 0.61, 2.235), Vector3(1.55, 0.035, 0.035), chrome)

    # Door handles, side mouldings and mirrors preserve the sedan silhouette.
    for side in [-1.0, 1.0]:
        for z in [-0.68, 0.72]:
            _add_detail_box("DoorHandle", Vector3(side * 0.925, 1.02, z), Vector3(0.035, 0.055, 0.22), chrome)
        _add_detail_box("SideMoulding", Vector3(side * 0.925, 0.68, 0.05), Vector3(0.035, 0.055, 2.45), chrome)
        _add_detail_box("SideMirrorStem", Vector3(side * 0.86, 1.23, -0.82), Vector3(0.16, 0.045, 0.06), black)
        _add_detail_box("SideMirror", Vector3(side * 0.98, 1.28, -0.82), Vector3(0.18, 0.12, 0.22), chrome)

    # Windscreen and rear-window frames add definition to the 405 cabin.
    _add_detail_box("WindscreenLowerTrim", Vector3(0, 1.12, -1.06), Vector3(1.43, 0.035, 0.045), chrome)
    _add_detail_box("RearGlassLowerTrim", Vector3(0, 1.12, 1.22), Vector3(1.40, 0.035, 0.045), chrome)
    _add_detail_box("FrontPlate", Vector3(0, 0.55, -2.255), Vector3(0.48, 0.13, 0.025), chrome)
    _add_detail_box("RearPlate", Vector3(0, 0.55, 2.255), Vector3(0.48, 0.13, 0.025), chrome)

    # Hub caps on all four wheels.
    for x in [-0.92, 0.92]:
        for z in [-1.3, 1.3]:
            var hub := MeshInstance3D.new()
            var hub_mesh := CylinderMesh.new()
            hub_mesh.top_radius = 0.16
            hub_mesh.bottom_radius = 0.16
            hub_mesh.height = 0.035
            hub_mesh.radial_segments = 32
            hub.mesh = hub_mesh
            hub.material_override = chrome
            hub.position = Vector3(x * 1.012, 0.34, z)
            hub.rotation_degrees = Vector3(0, 0, 90)
            add_child(hub)

func _add_detail_box(node_name: String, pos: Vector3, dimensions: Vector3, material: Material) -> void:
    var detail := MeshInstance3D.new()
    detail.name = node_name
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    detail.mesh = mesh
    detail.material_override = material
    detail.position = pos
    add_child(detail)

func _create_headlights() -> void:
    left_headlight = SpotLight3D.new()
    right_headlight = SpotLight3D.new()
    for lamp in [left_headlight, right_headlight]:
        lamp.light_color = Color(0.78, 0.88, 1.0)
        lamp.light_energy = 3.2
        lamp.spot_range = 42.0
        lamp.spot_angle = 29.0
        lamp.shadow_enabled = true
        lamp.visible = false
        add_child(lamp)
    left_headlight.position = Vector3(-0.58, 0.62, -1.9)
    right_headlight.position = Vector3(0.58, 0.62, -1.9)

func _create_cabin_dashboard() -> void:
    var dash := MeshInstance3D.new()
    var dash_mesh := BoxMesh.new()
    dash_mesh.size = Vector3(1.35, 0.22, 0.48)
    dash.mesh = dash_mesh
    var dash_mat := StandardMaterial3D.new()
    dash_mat.albedo_color = Color(0.055, 0.06, 0.065)
    dash.material_override = dash_mat
    dash.position = Vector3(0, 1.03, -1.15)
    add_child(dash)
    var wheel := MeshInstance3D.new()
    var wheel_mesh := TorusMesh.new()
    wheel_mesh.inner_radius = 0.22
    wheel_mesh.outer_radius = 0.28
    wheel.mesh = wheel_mesh
    wheel.material_override = dash_mat
    wheel.position = Vector3(-0.38, 1.28, -0.72)
    wheel.rotation.x = deg_to_rad(65.0)
    add_child(wheel)

func set_camera_inside(enabled: bool) -> void:
    camera_inside = enabled
    var cabin := get_node_or_null("Cabin") as MeshInstance3D
    if cabin:
        cabin.visible = not enabled
    if is_instance_valid(outside_camera):
        outside_camera.current = not enabled
    if is_instance_valid(inside_camera):
        inside_camera.current = enabled

func set_headlights(enabled: bool) -> void:
    headlights_on = enabled
    if is_instance_valid(left_headlight):
        left_headlight.visible = enabled
        right_headlight.visible = enabled

func _physics_process(delta: float) -> void:
    var gas := Input.is_action_pressed("gas") or touch_gas
    var brake := Input.is_action_pressed("brake") or touch_brake
    var steering := Input.get_axis("left", "right")
    if absf(touch_steer) > 0.02:
        steering = touch_steer
    else:
        if touch_left:
            steering -= 1.0
        if touch_right:
            steering += 1.0
    steering = clampf(steering, -1.0, 1.0)

    if gas and not brake:
        current_speed = move_toward(current_speed, max_speed, acceleration * delta)
    elif brake:
        current_speed = move_toward(current_speed, -reverse_speed, braking * delta)
    else:
        current_speed = move_toward(current_speed, 0.0, 3.5 * delta)

    var speed_factor := clampf(absf(current_speed) / 8.0, 0.0, 1.0)
    rotation.y -= steering * steering_speed * delta * speed_factor
    velocity.x = -sin(rotation.y) * current_speed
    velocity.z = -cos(rotation.y) * current_speed
    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0
    move_and_slide()
