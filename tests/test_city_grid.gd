extends SceneTree

const CityGridScript = preload("res://scripts/city_grid.gd")

func _initialize() -> void:
	var grid = CityGridScript.new(4, 3, 2.0)
	assert(grid.contains(Vector2i(0, 0)))
	assert(not grid.contains(Vector2i(4, 0)))
	assert(grid.set_zone(Vector2i(1, 1), 1))
	assert(grid.set_zone(Vector2i(1, 0), 1))
	assert(grid.road_connection_mask(Vector2i(1, 1), 1) == 1)
	assert(grid.road_degree(Vector2i(1, 1), 1) == 1)
	assert(grid.road_shape(Vector2i(1, 1), 1) == "end")
	assert(grid.set_zone(Vector2i(2, 1), 1))
	assert(grid.road_shape(Vector2i(1, 1), 1) == "corner")
	assert(grid.set_zone(Vector2i(1, 2), 1))
	assert(grid.road_shape(Vector2i(1, 1), 1) == "t_junction")
	assert(grid.set_zone(Vector2i(0, 1), 1))
	assert(grid.road_shape(Vector2i(1, 1), 1) == "cross")
	assert(grid.set_elevation(Vector2i(1, 1), 3.5))
	assert(grid.set_terrain(Vector2i(2, 2), CityGridScript.Terrain.WATER, -0.15))
	assert(grid.get_cell(Vector2i(2, 2)).get("terrain") == CityGridScript.Terrain.WATER)
	assert(is_equal_approx(grid.world_position(Vector2i(1, 1)).y, 3.5))
	var snapshot: Dictionary = grid.to_dictionary()
	var restored = CityGridScript.new(4, 3, 2.0)
	assert(restored.load_dictionary(snapshot))
	assert(restored.get_cell(Vector2i(1, 1)).get("zone", -1) == 1)
	assert(restored.get_cell(Vector2i(2, 2)).get("terrain") == CityGridScript.Terrain.WATER)
	assert(is_equal_approx(restored.world_position(Vector2i(2, 2)).y, -0.15))
	var invalid := snapshot.duplicate(true)
	invalid["cells"] = []
	assert(not restored.load_dictionary(invalid))
	var invalid_terrain := snapshot.duplicate(true)
	invalid_terrain["cells"][0]["terrain"] = 99
	assert(not restored.load_dictionary(invalid_terrain))
	assert(restored.get_cell(Vector2i(2, 2)).get("terrain") == CityGridScript.Terrain.WATER)
	var invalid_elevation := snapshot.duplicate(true)
	invalid_elevation["cells"][0]["elevation"] = "high"
	assert(not restored.load_dictionary(invalid_elevation))
	var infinite_elevation := snapshot.duplicate(true)
	infinite_elevation["cells"][0]["elevation"] = INF
	assert(not restored.load_dictionary(infinite_elevation))
	print("CityGrid tests passed.")
	quit()
