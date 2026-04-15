extends CharacterBody2D

const SPEED := 150.0
const ANIM_FPS := 10.0

var current_frame := 0
var frame_timer := 0.0
var facing := "down"
var state := "idle"

var sprites := {}

@onready var sprite: Sprite2D = $Sprite2D

func _ready():
	sprites = {
		"idle_down": load("res://Character/Main/Idle/Character_down_idle-Sheet6.png"),
		"idle_up": load("res://Character/Main/Idle/Character_up_idle-Sheet6.png"),
		"idle_side": load("res://Character/Main/Idle/Character_side_idle-Sheet6.png"),
		"idle_side-left": load("res://Character/Main/Idle/Character_side-left_idle-Sheet6.png"),
		"run_down": load("res://Character/Main/Run/Character_down_run-Sheet6.png"),
		"run_up": load("res://Character/Main/Run/Character_up_run-Sheet6.png"),
		"run_side": load("res://Character/Main/Run/Character_side_run-Sheet6.png"),
		"run_side-left": load("res://Character/Main/Run/Character_side-left_run-Sheet6.png"),
	}
	_update_sprite()

func _physics_process(delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	velocity = input_dir * SPEED

	if input_dir != Vector2.ZERO:
		state = "run"
		if abs(input_dir.x) > abs(input_dir.y):
			facing = "side" if input_dir.x > 0 else "side-left"
		else:
			facing = "down" if input_dir.y > 0 else "up"
	else:
		state = "idle"

	_update_sprite()
	_animate(delta)
	move_and_slide()

func _update_sprite() -> void:
	var key := state + "_" + facing
	if sprites.has(key) and sprite.texture != sprites[key]:
		sprite.texture = sprites[key]
		current_frame = 0

func _animate(delta: float) -> void:
	frame_timer += delta
	if frame_timer >= 1.0 / ANIM_FPS:
		frame_timer -= 1.0 / ANIM_FPS
		current_frame = (current_frame + 1) % sprite.hframes
		sprite.frame = current_frame
