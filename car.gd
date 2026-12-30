extends CharacterBody3D

@export var acceleration: float = 12.0
@export var max_speed: float = 45.0
@export var braking: float = 25.0
@export var steering_speed: float = 1.8
@export var gravity: float = 9.8

var current_speed: float = 0.0

# Touch controls
var touch_steering: float = 0.0
var touch_gas: bool = false
var touch_brake: bool = false

func _ready():
    add_input("gas", KEY_W)
    add_input("brake", KEY_S)
    add_input("left", KEY_A)
    add_input("right", KEY_D)

func add_input(action_name: String, key: Key):
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)

        var event = InputEventKey.new()
        event.physical_keycode = key
        InputMap.action_add_event(action_name, event)

func _physics_process(delta):
    var gas = Input.is_action_pressed("gas") or touch_gas
    var brake = Input.is_action_pressed("brake") or touch_brake

    var steering = Input.get_axis("left", "right")
    steering += touch_steering
    steering = clamp(steering, -1.0, 1.0)

    if gas:
        current_speed += acceleration * delta
    elif brake:
        current_speed -= braking * delta
    else:
        current_speed = move_toward(current_speed, 0.0, 4.0 * delta)

    current_speed = clamp(current_speed, -12.0, max_speed)

    rotation.y -= steering * steering_speed * delta * clamp(abs(current_speed) / 10.0, 0.0, 1.0)

    velocity.x = -sin(rotation.y) * current_speed
    velocity.z = -cos(rotation.y) * current_speed

    if not is_on_floor():
        velocity.y -= gravity * delta
    else:
        velocity.y = 0.0

    move_and_slide()
