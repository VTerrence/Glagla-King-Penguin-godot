extends CharacterBody2D

@export_category("Statistique")
@export var speed: int = 400

enum State 
{
	bottom_idle,
	bottom_slide,
	left_idle,
	left_slide
}

enum Direction
{
	top,
	bottom,
	right,
	left
}

var state: State  = State.bottom_idle
var move_direction: Vector2 = Vector2.ZERO
var direction: Direction = Direction.bottom

@onready var sprite: Sprite2D = $Sprite2D
@onready var animation_tree: AnimationTree = $Sprite2D/AnimationTreePlayer
@onready var animation_playback: AnimationNodeStateMachinePlayback = animation_tree["parameters/playback"]


func _ready() -> void:
	animation_tree.active = true

func _physics_process(delta: float) -> void:
	handle_movement()
	update_state()
	update_animation()
	move_and_slide()

# condition to add later
func handle_movement() -> void:
	if velocity.y == 0:
		move_direction.x = int(Input.is_action_pressed("right")) - int(Input.is_action_pressed("left"))
		velocity.x = move_direction.x * speed
	
	if velocity.x == 0:
		move_direction.y = int(Input.is_action_pressed("bottom")) - int(Input.is_action_pressed("top"))
		velocity.y = move_direction.y * speed
	
	
	if move_direction.x > 0:
		sprite.flip_h = true
		direction = Direction.right
	elif move_direction.x < 0:
		sprite.flip_h = false
		direction = Direction.left
		
	# Flip du sprite
	if move_direction.y < 0:
		sprite.flip_v = true
		direction = Direction.top
	elif move_direction.y > 0:
		sprite.flip_v = false
		direction = Direction.bottom

# to finish use direction
func update_state() -> void:
	if direction == Direction.left or direction == Direction.right:
		if velocity.x != 0:
			state = State.left_slide
		else:
			state = State.left_idle
	else:
		if velocity.y != 0:
			state = State.bottom_slide
		else:
			state = State.bottom_idle
	

func update_animation() -> void:
	match state:
		State.left_idle:
			if animation_playback.get_current_node() != "left_idle":
				animation_playback.travel("left_idle")
				
		State.left_slide:
			if animation_playback.get_current_node() != "left_slide":
				animation_playback.travel("left_slide")

		State.bottom_idle:
			if animation_playback.get_current_node() != "bottom_idle":
				animation_playback.travel("bottom_idle")
				
		State.bottom_slide:
			if animation_playback.get_current_node() != "bottom_slide":
				animation_playback.travel("bottom_slide")
		
