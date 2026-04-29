extends CharacterBody2D

@export_category("Statistique")
# speed of player
@export var speed: int = 400



#  State of player
enum State 
{
	bottom_idle,
	bottom_slide,
	left_idle,
	left_slide
}

# The direction the player can looking
enum Direction
{
	top,
	bottom,
	right,
	left
}

# init var
var state: State  = State.bottom_idle
var move_direction: Vector2 = Vector2.ZERO

# The direction the player is looking
var direction: Direction = Direction.bottom

# variable for stock precendent direction
var pending_direction: Direction = Direction.bottom

# for check if penguin move
var is_moving: bool = false

# load animation 
@onready var sprite: Sprite2D = $Sprite2D
@onready var animation_tree: AnimationTree = $Sprite2D/AnimationTreePlayer
@onready var animation_playback: AnimationNodeStateMachinePlayback = animation_tree["parameters/playback"]


func _ready() -> void:
	animation_tree.active = true


func _physics_process(delta: float) -> void:
	handle_movement()
	update_state()
	update_animation()
	
	# Applies mouvement of player in the game
	move_and_slide() 

# Create the mouvement direction and set Direction
func handle_movement() -> void:
	
	# detect touch
	var input_x = int(Input.is_action_just_pressed("right")) - int(Input.is_action_just_pressed("left"))
	var input_y = int(Input.is_action_just_pressed("bottom")) - int(Input.is_action_just_pressed("top"))
	
	# reset input if player is moving
	if is_moving:
		input_x = 0
		input_y = 0
	
	# check if player dont move and input != 0
	if input_x != 0 or input_y != 0 and not is_moving:
		
		# create a temp var for direction
		var new_direction: Direction
		
		# found direction for move left or right
		if input_x != 0:
			new_direction = Direction.right if input_x > 0 else Direction.left
			sprite.flip_h = input_x > 0
		else:
			new_direction = Direction.bottom if input_y > 0 else Direction.top
			sprite.flip_v = input_y < 0
		
		
		# Check if this is the first time you've pressed in this direction
		if new_direction == pending_direction and not is_moving:
			is_moving = true
			
		# Dont move and register
		else:
			is_moving = false
			pending_direction = new_direction
		
		# applies the direction
		direction = new_direction
		
		# create the direction of move
		move_direction = Vector2(input_x, input_y).normalized()
	
	# create the velocity of this moove
	if is_moving:
		velocity = move_direction * speed
	else:
		velocity = Vector2.ZERO


# update State based on player movement and direction.
func update_state() -> void:
	# applies animation for left and right direction
	if direction == Direction.left or direction == Direction.right:
		if velocity.x != 0:
			state = State.left_slide # moving horizontally
		else:
			state = State.left_idle # idle horizontal
			
	# applies animation for bottom and top direction
	else:
		if velocity.y != 0:
			state = State.bottom_slide # moving vertically
		else:
			state = State.bottom_idle # idle vertical
	
# applies animation based on player's state
func update_animation() -> void:
	match state:
		State.left_idle:
			# check if animation current is not this, if not we applies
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
		
