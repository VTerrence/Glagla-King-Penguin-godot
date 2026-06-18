extends TileMapLayer



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var tileset = load("res://scenes/Game/Levels/ground.tres")
	generate_ground(1000)




# Génération procédurale inchangée
func generate_ground(size: int):
	for x in range(size):
		for y in range(size):
			var atlas_x = (x % 64)
			var atlas_y = ((y % 64)-0.5)
			set_cell(Vector2i(x, y), 0, Vector2i(atlas_x, atlas_y))
