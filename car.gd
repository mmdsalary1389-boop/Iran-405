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
    set_camera_inside(false)

func _add_input(action_name: String, key: Key) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
        var event := InputEventKey.new()
        event.physical_keycode = key
        InputMap.action_add_event(action_name, event)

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

func set_camera_inside(enabled: bool) -> void:
    camera_inside = enabled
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
