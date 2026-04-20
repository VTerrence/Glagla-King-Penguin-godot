extends Node

# ============================================================================
# SCENE MANAGER — Autoload Godot 4
# Features: transition, pause/close, visibility, data transfer
# ============================================================================

const SCENES = {
	"home":     "res://scenes/home/home.tscn",
	"tutorial": "res://scenes/Jeu/Tutoriel/tutoriel.tscn"
	# Add your scenes here
}

# ---- Node references ----
@onready var _world: Node = get_node("/root/SceneManager/WorldContainer")

# ---- Internal state ----
# FIX: no more @onready pointing at home scene in the editor.
# These two variables are managed exclusively by change_scene().
var _active_scene: Node = null
var _current_scene_name: String = ""
var _paused_scenes: Dictionary = {}   # { scene_name: Node }
var _in_transition: bool = false

# ---- Dynamically created UI ----
var _transition_layer: CanvasLayer = null
var _color_rect: ColorRect = null
var _input_blocker: Control = null

# ---- Exportable parameters ----
@export var fade_duration: float = 0.3
@export var transition_color: Color = Color.BLACK
@export var start_scene: String = "home"

# ============================================================================
# INITIALIZATION
# ============================================================================

func _ready() -> void:
	_setup_ui()
	# without transition to avoid a black flash on startup.
	# Make sure home is NOT a child of WorldContainer in the editor.
	change_scene(start_scene, {}, false)
	print("[SceneManager] Ready.")


func _setup_ui() -> void:
	_transition_layer = CanvasLayer.new()
	_transition_layer.layer = 100
	add_child(_transition_layer)

	_color_rect = ColorRect.new()
	_color_rect.color = transition_color
	_color_rect.color.a = 0.0
	_color_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_color_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_transition_layer.add_child(_color_rect)

	_input_blocker = Control.new()
	_input_blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
	_input_blocker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_input_blocker)

# ============================================================================
# MAIN SCENE CHANGE
# ============================================================================

## Changes the scene with all available options.
##
## [param scene_name]      Key in the SCENES dictionary.
## [param data]            Data passed to init_scene() of the new scene.
## [param use_transition]  Enables the visual fade.
## [param previous_action] "free" (default) or "pause".
## [param hide_previous]   If paused, hides the previous scene (ignored if "free").
func change_scene(
		scene_name: String,
		data: Dictionary = {},
		use_transition: bool = true,
		previous_action: String = "free",
		hide_previous: bool = true
) -> void:

	if _in_transition:
		push_warning("[SceneManager] Transition already in progress, request ignored.")
		return

	if not SCENES.has(scene_name):
		push_error("[SceneManager] Unknown scene: '%s'" % scene_name)
		return

	_in_transition = true
	_set_input_block(true)

	# --- Fade out ---
	if use_transition:
		await _fade_out()

	# --- Handle the active scene ---
	_handle_previous_scene(previous_action, hide_previous)

	# --- Load ---
	var new_scene: Node = _load_scene(scene_name)
	if not new_scene:
		push_error("[SceneManager] Failed to load '%s'." % scene_name)
		_in_transition = false
		_set_input_block(false)
		if use_transition:
			await _fade_in()
		return

	# --- Inject data before _ready() ---
	if new_scene.has_method("init_scene"):
		new_scene.init_scene(data)

	# --- Add to the tree ---
	_world.add_child(new_scene)
	_active_scene = new_scene
	_current_scene_name = scene_name

	# --- Fade in ---
	if use_transition:
		await _fade_in()

	_set_input_block(false)
	_in_transition = false
	print("[SceneManager] Active scene: '%s'" % scene_name)

# ============================================================================
# PREVIOUS SCENE HANDLING
# ============================================================================

func _handle_previous_scene(action: String, hide: bool) -> void:
	if not _active_scene:
		return

	match action:
		"free":
			_active_scene.queue_free()
			print("[SceneManager] Scene '%s' destroyed." % _current_scene_name)

		"pause":
			_active_scene.set_process(false)
			_active_scene.set_physics_process(false)
			_active_scene.set_process_input(false)
			_active_scene.set_process_unhandled_input(false)

			if hide:
				if _active_scene.has_method("hide"):
					_active_scene.hide()
				else:
					_active_scene.visible = false

			_paused_scenes[_current_scene_name] = _active_scene
			_world.remove_child(_active_scene)
			print("[SceneManager] Scene '%s' paused (hidden: %s)." % [_current_scene_name, hide])

		_:
			push_warning("[SceneManager] Unknown previous_action: '%s'. Use 'free' or 'pause'." % action)
			_active_scene.queue_free()

	_active_scene = null

# ============================================================================
# RESUMING A PAUSED SCENE
# ============================================================================

## Resumes a previously paused scene.
## The scene becomes active again; the previously active scene is handled
## according to [param previous_action].
##
## [param scene_name]      Key of the scene to resume.
## [param use_transition]  Enables the visual fade.
## [param previous_action] "free" or "pause" for the previously active scene.
## [param hide_previous]   Hides the previous scene if it is paused.
func resume_scene(
		scene_name: String,
		use_transition: bool = true,
		previous_action: String = "free",
		hide_previous: bool = true
) -> void:

	if _in_transition:
		push_warning("[SceneManager] Transition already in progress.")
		return

	if not _paused_scenes.has(scene_name):
		push_error("[SceneManager] No paused scene named '%s'." % scene_name)
		return

	_in_transition = true
	_set_input_block(true)

	if use_transition:
		await _fade_out()

	_handle_previous_scene(previous_action, hide_previous)

	var scene: Node = _paused_scenes[scene_name]
	_paused_scenes.erase(scene_name)

	scene.set_process(true)
	scene.set_physics_process(true)
	scene.set_process_input(true)
	scene.set_process_unhandled_input(true)

	if scene.has_method("show"):
		scene.show()
	else:
		scene.visible = true

	_world.add_child(scene)
	_active_scene = scene
	_current_scene_name = scene_name

	if use_transition:
		await _fade_in()

	_set_input_block(false)
	_in_transition = false
	print("[SceneManager] Scene '%s' resumed." % scene_name)

# ============================================================================
# LOADING
# ============================================================================

func _load_scene(scene_name: String) -> Node:
	var path: String = SCENES[scene_name]
	var packed: PackedScene = load(path)
	if packed:
		return packed.instantiate()
	push_error("[SceneManager] Unable to load '%s'." % path)
	return null

# ============================================================================
# VISUAL TRANSITIONS
# ============================================================================

func _fade_out() -> void:
	var tween := create_tween()
	tween.tween_property(_color_rect, "color:a", 1.0, fade_duration)
	await tween.finished

func _fade_in() -> void:
	var tween := create_tween()
	tween.tween_property(_color_rect, "color:a", 0.0, fade_duration)
	await tween.finished

# ============================================================================
# INPUT BLOCKING
# ============================================================================

func _set_input_block(blocked: bool) -> void:
	_input_blocker.mouse_filter = (
		Control.MOUSE_FILTER_STOP if blocked else Control.MOUSE_FILTER_IGNORE
	)

# ============================================================================
# UTILITIES
# ============================================================================

func get_scene_name() -> String:
	return _current_scene_name

func get_scene() -> Node:
	return _active_scene

func is_transitioning() -> bool:
	return _in_transition

func get_paused_scenes() -> Array:
	return _paused_scenes.keys()

func reload_scene(use_transition: bool = true) -> void:
	if _current_scene_name:
		await change_scene(_current_scene_name, {}, use_transition)
