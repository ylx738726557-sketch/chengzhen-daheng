extends RefCounted
class_name CityGrid

## Shared grid data for terrain, zoning and road connectivity.
## World coordinates are centered around the origin; grid coordinates are zero-based.

enum Terrain { PLAIN, HILL, WATER, COAST }

const DEFAULT_SIZE := 20
const DEFAULT_TILE_SIZE := 2.0
const CARDINALS := [
	Vector2i(0, -1), # north
	Vector2i(1, 0),  # east
	Vector2i(0, 1),  # south
	Vector2i(-1, 0)  # west
]

var width: int
var height: int
var tile_size: float
var cells: Array[Dictionary] = []

func _init(map_width: int = DEFAULT_SIZE, map_height: int = DEFAULT_SIZE, size: float = DEFAULT_TILE_SIZE) -> void:
	width = maxi(1, map_width)
	height = maxi(1, map_height)
	tile_size = maxf(0.25, size)
	cells.resize(width * height)
	for z in range(height):
		for x in range(width):
			cells[_index(Vector2i(x, z))] = {
				"terrain": Terrain.PLAIN,
				"elevation": 0.0,
				"road_mask": 0
			}

func contains(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < width and cell.y < height

func _index(cell: Vector2i) -> int:
	return cell.y * width + cell.x

func get_cell(cell: Vector2i) -> Dictionary:
	if not contains(cell):
		return {}
	return cells[_index(cell)].duplicate(true)

func set_terrain(cell: Vector2i, terrain: int, elevation: float = 0.0) -> bool:
	if not contains(cell) or terrain < Terrain.PLAIN or terrain > Terrain.COAST or not is_finite(elevation):
		return false
	var data: Dictionary = cells[_index(cell)]
	data["terrain"] = terrain
	data["elevation"] = clampf(elevation, -20.0, 40.0)
	return true

func set_elevation(cell: Vector2i, elevation: float) -> bool:
	if not contains(cell) or not is_finite(elevation):
		return false
	cells[_index(cell)]["elevation"] = clampf(elevation, -20.0, 40.0)
	return true

func world_position(cell: Vector2i) -> Vector3:
	if not contains(cell):
		return Vector3.ZERO
	var elevation := float(cells[_index(cell)].get("elevation", 0.0))
	return Vector3(
		(cell.x - width / 2.0 + 0.5) * tile_size,
		elevation,
		(cell.y - height / 2.0 + 0.5) * tile_size
	)

## Bit order follows CARDINALS: north=1, east=2, south=4, west=8.
func road_connection_mask(cell: Vector2i, road_mode: int) -> int:
	if not contains(cell):
		return 0
	var mask := 0
	for i in range(CARDINALS.size()):
		var neighbor: Vector2i = cell + CARDINALS[i]
		if contains(neighbor) and int(cells[_index(neighbor)].get("zone", -1)) == road_mode:
			mask |= 1 << i
	return mask

func road_degree(cell: Vector2i, road_mode: int) -> int:
	return _bit_count(road_connection_mask(cell, road_mode))

func road_shape(cell: Vector2i, road_mode: int) -> String:
	return _connection_shape(road_connection_mask(cell, road_mode))

## Absolute elevation change per world unit between adjacent road cells.
## Returns INF for invalid or non-adjacent cells.
func road_grade(cell: Vector2i, neighbor: Vector2i) -> float:
	if not contains(cell) or not contains(neighbor):
		return INF
	var offset: Vector2i = neighbor - cell
	if absi(offset.x) + absi(offset.y) != 1:
		return INF
	var from_height := float(cells[_index(cell)].get("elevation", 0.0))
	var to_height := float(cells[_index(neighbor)].get("elevation", 0.0))
	return absf(to_height - from_height) / tile_size

func road_slope_class(cell: Vector2i, neighbor: Vector2i) -> String:
	var grade := road_grade(cell, neighbor)
	if not is_finite(grade):
		return "invalid"
	if grade <= 0.01:
		return "flat"
	if grade <= 0.10:
		return "gentle"
	if grade <= 0.25:
		return "steep"
	return "extreme"

## Water cells use the same cardinal bit order as roads: north=1, east=2, south=4, west=8.
func water_connection_mask(cell: Vector2i) -> int:
	if not contains(cell):
		return 0
	var mask := 0
	for i in range(CARDINALS.size()):
		var neighbor: Vector2i = cell + CARDINALS[i]
		if contains(neighbor) and int(cells[_index(neighbor)].get("terrain", Terrain.PLAIN)) == Terrain.WATER:
			mask |= 1 << i
	return mask

func water_shape(cell: Vector2i) -> String:
	return _connection_shape(water_connection_mask(cell))

## Returns the bridge direction when a continuous water strip is joined by roads on both banks.
## Water cells between the same two road banks all receive the same axis.
func bridge_axis(cell: Vector2i, road_mode: int) -> String:
	if not contains(cell):
		return "none"
	if int(cells[_index(cell)].get("terrain", Terrain.PLAIN)) != Terrain.WATER:
		return "none"
	if _has_road_bank(cell, Vector2i(0, -1), road_mode) and _has_road_bank(cell, Vector2i(0, 1), road_mode):
		return "north_south"
	if _has_road_bank(cell, Vector2i(-1, 0), road_mode) and _has_road_bank(cell, Vector2i(1, 0), road_mode):
		return "east_west"
	return "none"

## A tunnel crosses a continuous elevated hill strip between two road banks.
func tunnel_axis(cell: Vector2i, road_mode: int) -> String:
	if not contains(cell):
		return "none"
	var data: Dictionary = cells[_index(cell)]
	if int(data.get("terrain", Terrain.PLAIN)) != Terrain.HILL or float(data.get("elevation", 0.0)) <= 1.0:
		return "none"
	if _has_tunnel_road_bank(cell, Vector2i(0, -1), road_mode) and _has_tunnel_road_bank(cell, Vector2i(0, 1), road_mode):
		return "north_south"
	if _has_tunnel_road_bank(cell, Vector2i(-1, 0), road_mode) and _has_tunnel_road_bank(cell, Vector2i(1, 0), road_mode):
		return "east_west"
	return "none"

func tunnel_span(cell: Vector2i, road_mode: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var axis := tunnel_axis(cell, road_mode)
	if axis == "none":
		return result
	var direction := Vector2i(0, 1) if axis == "north_south" else Vector2i(1, 0)
	var first := cell
	while contains(first - direction) and _is_tunnel_hill(first - direction):
		first -= direction
	var last := cell
	while contains(last + direction) and _is_tunnel_hill(last + direction):
		last += direction
	if not _has_tunnel_road_bank(first, -direction, road_mode) or not _has_tunnel_road_bank(last, direction, road_mode):
		return result
	var cursor := first
	while true:
		result.append(cursor)
		if cursor == last:
			break
		cursor += direction
	return result

func _is_tunnel_hill(cell: Vector2i) -> bool:
	if not contains(cell):
		return false
	var data: Dictionary = cells[_index(cell)]
	return int(data.get("terrain", Terrain.PLAIN)) == Terrain.HILL and float(data.get("elevation", 0.0)) > 1.0

func _has_tunnel_road_bank(cell: Vector2i, direction: Vector2i, road_mode: int) -> bool:
	var cursor := cell + direction
	while contains(cursor):
		if _is_tunnel_hill(cursor):
			cursor += direction
			continue
		return int(cells[_index(cursor)].get("zone", -1)) == road_mode
	return false

## Returns every water cell in the continuous span between two road banks.
## The selected cell must belong to a valid crossing; otherwise the result is empty.
func bridge_span(cell: Vector2i, road_mode: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var axis := bridge_axis(cell, road_mode)
	if axis == "none":
		return result
	var direction := Vector2i(0, 1) if axis == "north_south" else Vector2i(1, 0)
	var first := cell
	while contains(first - direction) and int(cells[_index(first - direction)].get("terrain", Terrain.PLAIN)) == Terrain.WATER:
		first -= direction
	var last := cell
	while contains(last + direction) and int(cells[_index(last + direction)].get("terrain", Terrain.PLAIN)) == Terrain.WATER:
		last += direction
	if not _has_road_bank(first, -direction, road_mode) or not _has_road_bank(last, direction, road_mode):
		return result
	var cursor := first
	while true:
		result.append(cursor)
		if cursor == last:
			break
		cursor += direction
	return result

## World-space center height for the bridge deck, interpolated between both road banks.
## The deck top is aligned with the road surface on flat or sloped approaches.
func bridge_deck_center_height(cell: Vector2i, road_mode: int) -> float:
	var span := bridge_span(cell, road_mode)
	if span.is_empty():
		return INF
	var axis := bridge_axis(cell, road_mode)
	var direction := Vector2i(0, 1) if axis == "north_south" else Vector2i(1, 0)
	var start_bank := span[0] - direction
	var end_bank := span[span.size() - 1] + direction
	var start_height := float(cells[_index(start_bank)].get("elevation", 0.0))
	var end_height := float(cells[_index(end_bank)].get("elevation", 0.0))
	var selected_index := span.find(cell)
	var fraction := float(selected_index + 1) / float(span.size() + 1)
	return lerpf(start_height, end_height, fraction) + 0.0125

func _has_road_bank(cell: Vector2i, direction: Vector2i, road_mode: int) -> bool:
	var cursor := cell + direction
	while contains(cursor):
		var data: Dictionary = cells[_index(cursor)]
		if int(data.get("terrain", Terrain.PLAIN)) == Terrain.WATER:
			cursor += direction
			continue
		return int(data.get("zone", -1)) == road_mode
	return false

func _connection_shape(mask: int) -> String:
	var degree := _bit_count(mask)
	if degree == 0:
		return "isolated"
	if degree == 1:
		return "end"
	if degree == 2:
		if mask == 5 or mask == 10:
			return "straight"
		return "corner"
	if degree == 3:
		return "t_junction"
	return "cross"

func _bit_count(value: int) -> int:
	var remaining := value
	var count := 0
	while remaining != 0:
		count += remaining & 1
		remaining = remaining >> 1
	return count

func set_zone(cell: Vector2i, zone: int) -> bool:
	if not contains(cell):
		return false
	cells[_index(cell)]["zone"] = zone
	return true

func to_dictionary() -> Dictionary:
	return {
		"width": width,
		"height": height,
		"tile_size": tile_size,
		"cells": cells.duplicate(true)
	}

func load_dictionary(data: Dictionary) -> bool:
	var incoming: Variant = data.get("cells", null)
	var incoming_width := int(data.get("width", 0))
	var incoming_height := int(data.get("height", 0))
	if not incoming is Array or incoming_width != width or incoming_height != height:
		return false
	if incoming.size() != width * height:
		return false
	for item in incoming:
		if not item is Dictionary:
			return false
		var terrain: Variant = item.get("terrain", Terrain.PLAIN)
		var elevation: Variant = item.get("elevation", 0.0)
		if typeof(terrain) != TYPE_INT or int(terrain) < Terrain.PLAIN or int(terrain) > Terrain.COAST:
			return false
		if typeof(elevation) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(elevation)):
			return false
		if float(elevation) < -20.0 or float(elevation) > 40.0:
			return false
		if item.has("zone") and typeof(item["zone"]) != TYPE_INT:
			return false
		if item.has("road_mask") and typeof(item["road_mask"]) != TYPE_INT:
			return false
	cells = incoming.duplicate(true)
	return true
