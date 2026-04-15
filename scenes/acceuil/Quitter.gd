extends Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func _on_quitter_pressed():
	var confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Voulez-vous vraiment quitter ?"
	add_child(confirm)
	confirm.popup_centered()
	confirm.connect("confirmed", Callable(self, "_quit_game"))
	
func _quit_game():
	get_tree().quit()
	
