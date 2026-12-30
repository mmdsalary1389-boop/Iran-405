extends CharacterBody3D

@export var acceleration: float = 12.0
@export var max_speed: float = 45.0
@export var braking: float = 25.0
@export var steering_speed: float = 1.8
@export var gravity: float = 9.8

var current_speed: float = 0.0
var touch_steering: float = 0.0
var touch_left: bool = false
var touch_right: bool = false
var touch_gas: bool = false
var touch_brake: bool = false
var headlights_on: bool = false
var left_headlight: SpotLight3D
var right_headlight: SpotLight3D

func _ready() -> void:
    _add_input("gas", KEY_W)
    _add_input("brake", KEY_S)
    _add_input("left", KEY_A)
    _add_input("right", KEY_D)
    _create_headlights()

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
        lamp.spot_range = 38.0
        lamp.spot_angle = 27.0
        lamp.shadow_enabled = true
        lamp.visible = false
        add_child(lamp)
    left_headlight.position = Vector3(-0.58, 0.62, -1.9)
    right_headlight.position = Vector3(0.58, 0.62, -1.9)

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
        current_speed = move_toward(current_speed, -8.0, braking * delta)
    else:
        current_speed = move_toward(current_speed, 0.0, 3.5 * delta)

    var speed_factor := clampf(absf(current_speed) / 10.0, 0.0, 1.0)
    rotation.y -= steering * steering_speed * delta * speed_factor
    velocity.x = -sin(rotation.y) * current_speed
    velocity.z = -cos(rotation.y) * current_speed

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0

    move_and_slide()
    if global_position.x < -6.0:
        global_position.x = -6.0
        velocity.x = maxf(velocity.x, 0.0)
    elif global_position.x > 6.0:
        global_position.x = 6.0
        velocity.x = minf(velocity.x, 0.0)
