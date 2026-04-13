extends Node

# ============================================================================
# SCENE MANAGER — Autoload Godot 4
# Fonctionnalités : transition, pause/fermeture, visibilité, transfert de données
# ============================================================================

const SCENES = {
	"acceuil":   "res://scenes/acceuil/acceuil.tscn",
	"tutoriel":  "res://scenes/Jeu/Tutoriel/tutoriel.tscn"
	# Ajoute tes scènes ici
}

# ---- Références nœuds ----
@onready var _world: Node = get_node("/root/SceneManager/WorldContainer")
@onready var _scene_active: Node = get_node("/root/SceneManager/WorldContainer/acceuil")
# ---- État interne ----

var _current_scene_name: String = ""
var _scenes_pausees: Dictionary = {}   # { nom_scene: Node }
var _en_transition: bool = false

# ---- UI créée dynamiquement ----
var _transition_layer: CanvasLayer = null
var _color_rect: ColorRect = null
var _input_blocker: Control = null

# ---- Paramètres exportables ----
@export var fade_duration: float = 0.3
@export var transition_color: Color = Color.BLACK

# ============================================================================
# INITIALISATION
# ============================================================================

func _ready() -> void:
	_setup_ui()
	print("[SceneManager] Prêt.")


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
# CHANGEMENT DE SCÈNE PRINCIPAL
# ============================================================================

## Change de scène avec toutes les options.
##
## [param scene_name]      Clé dans le dictionnaire SCENES.
## [param data]            Données transmises à init_scene() de la nouvelle scène.
## [param use_transition]  Active le fondu visuel.
## [param previous_action] "free" (défaut) ou "pause".
## [param hide_previous]   Si pause, cache la scène précédente (ignoré si "free").
func changer_scene(
		scene_name: String,
		data: Dictionary = {},
		use_transition: bool = true,
		previous_action: String = "free",
		hide_previous: bool = true
) -> void:

	if _en_transition:
		push_warning("[SceneManager] Transition déjà en cours, requête ignorée.")
		return

	if not SCENES.has(scene_name):
		push_error("[SceneManager] Scène inconnue : '%s'" % scene_name)
		return

	_en_transition = true
	_set_input_block(true)

	# --- Fondu sortant ---
	if use_transition:
		await _fade_out()

	# --- Gestion de la scène active ---
	_gerer_scene_precedente(previous_action, hide_previous)

	# --- Chargement ---
	var nouvelle_scene: Node = _charger_scene(scene_name)
	if not nouvelle_scene:
		push_error("[SceneManager] Échec du chargement de '%s'." % scene_name)
		_en_transition = false
		_set_input_block(false)
		if use_transition:
			await _fade_in()
		return

	# --- Injection des données avant _ready() ---
	if nouvelle_scene.has_method("init_scene"):
		nouvelle_scene.init_scene(data)

	# --- Ajout à l'arbre ---
	_world.add_child(nouvelle_scene)
	_scene_active = nouvelle_scene
	_current_scene_name = scene_name

	# --- Fondu entrant ---
	if use_transition:
		await _fade_in()

	_set_input_block(false)
	_en_transition = false
	print("[SceneManager] Scène active : '%s'" % scene_name)

# ============================================================================
# GESTION DE LA SCÈNE PRÉCÉDENTE
# ============================================================================

func _gerer_scene_precedente(action: String, hide: bool) -> void:
	if not _scene_active:
		return

	match action:
		"free":
			_scene_active.queue_free()
			print("[SceneManager] Scène '%s' détruite." % _current_scene_name)

		"pause":
			# Désactive le traitement et les inputs de la scène
			_scene_active.set_process(false)
			_scene_active.set_physics_process(false)
			_scene_active.set_process_input(false)
			_scene_active.set_process_unhandled_input(false)

			if hide:
				if _scene_active.has_method("hide"):
					_scene_active.hide()
				else:
					_scene_active.visible = false

			# Enregistrement pour réactivation future
			_scenes_pausees[_current_scene_name] = _scene_active
			# On retire de l'arbre sans détruire
			_world.remove_child(_scene_active)
			print("[SceneManager] Scène '%s' mise en pause (cachée : %s)." % [_current_scene_name, hide])

		_:
			push_warning("[SceneManager] previous_action inconnu : '%s'. Utilise 'free' ou 'pause'." % action)
			_scene_active.queue_free()

	_scene_active = null

# ============================================================================
# RÉACTIVATION D'UNE SCÈNE EN PAUSE
# ============================================================================

## Réactive une scène précédemment mise en pause.
## La scène redevient active ; l'ancienne scène active est gérée selon [param previous_action].
##
## [param scene_name]      Clé de la scène à réactiver.
## [param use_transition]  Active le fondu visuel.
## [param previous_action] "free" ou "pause" pour l'ancienne scène active.
## [param hide_previous]   Cache l'ancienne scène si elle est mise en pause.
func reactiver_scene(
		scene_name: String,
		use_transition: bool = true,
		previous_action: String = "free",
		hide_previous: bool = true
) -> void:

	if _en_transition:
		push_warning("[SceneManager] Transition déjà en cours.")
		return

	if not _scenes_pausees.has(scene_name):
		push_error("[SceneManager] Aucune scène en pause nommée '%s'." % scene_name)
		return

	_en_transition = true
	_set_input_block(true)

	if use_transition:
		await _fade_out()

	# Gestion de la scène courante
	_gerer_scene_precedente(previous_action, hide_previous)

	# Récupération et remise en scène
	var scene: Node = _scenes_pausees[scene_name]
	_scenes_pausees.erase(scene_name)

	scene.set_process(true)
	scene.set_physics_process(true)
	scene.set_process_input(true)
	scene.set_process_unhandled_input(true)

	if scene.has_method("show"):
		scene.show()
	else:
		scene.visible = true

	_world.add_child(scene)
	_scene_active = scene
	_current_scene_name = scene_name

	if use_transition:
		await _fade_in()

	_set_input_block(false)
	_en_transition = false
	print("[SceneManager] Scène '%s' réactivée." % scene_name)

# ============================================================================
# CHARGEMENT
# ============================================================================

func _charger_scene(scene_name: String) -> Node:
	var chemin: String = SCENES[scene_name]
	var packed: PackedScene = load(chemin)
	if packed:
		return packed.instantiate()
	push_error("[SceneManager] Impossible de charger '%s'." % chemin)
	return null

# ============================================================================
# TRANSITIONS VISUELLES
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
# BLOCAGE D'INPUTS
# ============================================================================

func _set_input_block(blocked: bool) -> void:
	_input_blocker.mouse_filter = (
		Control.MOUSE_FILTER_STOP if blocked else Control.MOUSE_FILTER_IGNORE
	)

# ============================================================================
# UTILITAIRES
# ============================================================================

func get_scene_name() -> String:
	return _current_scene_name

func get_scene() -> Node:
	return _scene_active

func is_transitioning() -> bool:
	return _en_transition

func get_scenes_pausees() -> Array:
	return _scenes_pausees.keys()

func recharger_scene(use_transition: bool = true) -> void:
	if _current_scene_name:
		await changer_scene(_current_scene_name, {}, use_transition)
