extends SceneTree

const CityGridScript = preload("res://scripts/city_grid.gd")

func _initialize() -> void:
	var grid = CityGridScript.new(4, 3, 2.0)
	assert(grid.contains(Vector2i(0, 0)))
	assert(not grid.contains(Vector2i(4, 0)))
	assert(grid.set_zone(Vector2i(1, 1), 1))
	assert(grid.set_zone(Vector2i(1, 0), 1))
	assert(grid.road_connection_mask(Vector2i(1, 1), 1) == 1)
	assert(grid.set_elevation(Vector2i(1, 1), 3.5))
	assert(is_equal_approx(grid.world_position(Vector2i(1, 1)).y, 3.5))
	var snapshot: Dictionary = grid.to_dictionary()
	var restored = CityGridScript.new(4, 3, 2.0)
	assert(restored.load_dictionary(snapshot))
	assert(restored.get_cell(Vector2i(1, 1)).get("zone", -1) == 1)
	var invalid := snapshot.duplicate(true)
	invalid["cells"] = []
	assert(not restored.load_dictionary(invalid))
	print("CityGrid tests passed.")
	quit()
