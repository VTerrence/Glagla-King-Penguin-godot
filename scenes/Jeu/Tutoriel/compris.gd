extends TextureButton




func _on_pressed() -> void:
	NodeManager.change_scene("home", {}, true, "free", false)
	
