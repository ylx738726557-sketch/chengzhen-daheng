extends Node3D

const MAP_SIZE := 20
const TILE_SIZE := 2.0
const STARTING_MONEY := 50000

enum BuildMode { SELECT, ROAD, RESIDENTIAL, COMMERCIAL, INDUSTRIAL, PARK, BRIDGE, DEMOLISH, RAISE_TERRAIN, LOWER_TERRAIN, WATER, LAND, TUNNEL, SCHOOL, HOSPITAL, FIRE_STATION, POLICE_STATION }

var build_mode: BuildMode = BuildMode.ROAD
var money := STARTING_MONEY
var population := 0
var jobs := 0
var employed := 0
var unemployment_rate := 0.0
var residential_demand := 50
var commercial_demand := 50
var happiness := 70
var built_tiles: Dictionary = {}
var building_levels: Dictionary = {}
var selected_tile_key := ""
var tile_materials: Dictionary = {}
var tile_nodes: Dictionary = {}
var economy_clock := 0.0
var economy_period := 30.0
var last_income := 0
var last_expenses := 0
var camera_pivot: Node3D
var camera: Camera3D
var status_label: Label
var mode_label: Label
var map_root: Node3D
var city_grid: CityGrid
var drag_origin := Vector2.ZERO
var dragging := false
var road_drag_active := false
var last_road_drag_cell := Vector2i(-999, -999)

const MODE_NAMES := {
	BuildMode.SELECT: "查看",
	BuildMode.ROAD: "道路",
	BuildMode.RESIDENTIAL: "住宅区",
	BuildMode.COMMERCIAL: "商业区",
	BuildMode.INDUSTRIAL: "工业区",
	BuildMode.PARK: "公园",
	BuildMode.BRIDGE: "桥梁",
	BuildMode.TUNNEL: "隧道",
	BuildMode.SCHOOL: "学校",
	BuildMode.HOSPITAL: "医院",
	BuildMode.FIRE_STATION: "消防站",
	BuildMode.POLICE_STATION: "警察局",
	BuildMode.DEMOLISH: "拆除",
	BuildMode.RAISE_TERRAIN: "抬高地形",
	BuildMode.LOWER_TERRAIN: "降低地形",
	BuildMode.WATER: "水域",
	BuildMode.LAND: "陆地"
}
const MODE_COSTS := {
	BuildMode.ROAD: 100,
	BuildMode.RESIDENTIAL: 500,
	BuildMode.COMMERCIAL: 700,
	BuildMode.INDUSTRIAL: 600,
	BuildMode.PARK: 300,
	BuildMode.BRIDGE: 1500,
	BuildMode.TUNNEL: 2500,
	BuildMode.SCHOOL: 2500,
	BuildMode.HOSPITAL: 5000,
	BuildMode.FIRE_STATION: 3500,
	BuildMode.POLICE_STATION: 3500,
	BuildMode.DEMOLISH: 0
}
const MODE_COLORS := {
	BuildMode.ROAD: Color(0.22, 0.24, 0.27),
	BuildMode.RESIDENTIAL: Color(0.25, 0.68, 0.38),
	BuildMode.COMMERCIAL: Color(0.25, 0.52, 0.88),
	BuildMode.INDUSTRIAL: Color(0.85, 0.62, 0.22),
	BuildMode.PARK: Color(0.12, 0.55, 0.30),
	BuildMode.BRIDGE: Color(0.48, 0.49, 0.52),
	BuildMode.SCHOOL: Color(0.92, 0.78, 0.30),
	BuildMode.HOSPITAL: Color(0.88, 0.36, 0.40),
	BuildMode.FIRE_STATION: Color(0.86, 0.30, 0.18),
	BuildMode.POLICE_STATION: Color(0.22, 0.38, 0.72)
}

func _ready() -> void:
	city_grid = CityGrid.new(MAP_SIZE, MAP_SIZE, TILE_SIZE)
	_create_world()
	_create_map()
	_create_camera()
	_create_ui()
	_update_ui()

func _create_world() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.15
	add_child(sun)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.72, 0.78, 0.84)
	environment.ambient_light_energy = 0.65
	env.environment = environment
	add_child(env)

func _create_map() -> void:
	map_root = Node3D.new()
	map_root.name = "CityMap"
	add_child(map_root)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(MAP_SIZE * TILE_SIZE, MAP_SIZE * TILE_SIZE)
	ground.mesh = plane
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.34, 0.48, 0.31)
	ground_mat.roughness = 1.0
	ground.material_override = ground_mat
	ground.position.y = -0.08
	map_root.add_child(ground)

	for x in range(MAP_SIZE):
		for z in range(MAP_SIZE):
			var tile := Area3D.new()
			tile.name = "Tile_%d_%d" % [x, z]
			tile.position = city_grid.world_position(Vector2i(x, z))
			tile.set_meta("grid", Vector2i(x, z))
			var mesh_instance := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(TILE_SIZE - 0.06, 0.08, TILE_SIZE - 0.06)
			mesh_instance.mesh = mesh
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.40, 0.55, 0.34) if (x + z) % 2 == 0 else Color(0.37, 0.51, 0.32)
			mat.roughness = 1.0
			mesh_instance.material_override = mat
			tile.add_child(mesh_instance)
			var collision := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(TILE_SIZE, 0.15, TILE_SIZE)
			collision.shape = shape
			collision.position.y = 0
			tile.add_child(collision)
			map_root.add_child(tile)
			tile_nodes["%d,%d" % [x, z]] = tile

func _create_camera() -> void:
	camera_pivot = Node3D.new()
	camera_pivot.position = Vector3(0, 0, 0)
	add_child(camera_pivot)
	camera = Camera3D.new()
	camera.position = Vector3(22, 25, 22)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 43
	camera_pivot.add_child(camera)
	camera.look_at(Vector3.ZERO, Vector3.UP)
	camera.current = true

func _create_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.02
	panel.anchor_top = 0.025
	panel.anchor_right = 0.98
	panel.offset_bottom = 64
	layer.add_child(panel)
	var top := HBoxContainer.new()
	panel.add_child(top)
	var title := Label.new()
	title.text = "  城镇大亨  0.1"
	title.add_theme_font_size_override("font_size", 24)
	top.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	status_label = Label.new()
	status_label.add_theme_font_size_override("font_size", 14)
	top.add_child(status_label)

	var tools_panel := PanelContainer.new()
	tools_panel.anchor_left = 0.02
	tools_panel.anchor_top = 0.52
	tools_panel.anchor_right = 0.98
	tools_panel.anchor_bottom = 0.98
	layer.add_child(tools_panel)
	var tools_scroll := ScrollContainer.new()
	tools_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tools_panel.add_child(tools_scroll)
	var tools := VBoxContainer.new()
	tools.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools_scroll.add_child(tools)
	mode_label = Label.new()
	mode_label.text = "选择建设工具"
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tools.add_child(mode_label)
	var row := GridContainer.new()
	row.columns = 4
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(row)
	_add_tool_button(row, "查看", BuildMode.SELECT)
	_add_tool_button(row, "道路 $100", BuildMode.ROAD)
	_add_tool_button(row, "住宅 $500", BuildMode.RESIDENTIAL)
	_add_tool_button(row, "商业 $700", BuildMode.COMMERCIAL)
	_add_tool_button(row, "工业 $600", BuildMode.INDUSTRIAL)
	_add_tool_button(row, "公园 $300", BuildMode.PARK)
	_add_tool_button(row, "学校 $2500", BuildMode.SCHOOL)
	_add_tool_button(row, "医院 $5000", BuildMode.HOSPITAL)
	_add_tool_button(row, "消防站 $3500", BuildMode.FIRE_STATION)
	_add_tool_button(row, "警察局 $3500", BuildMode.POLICE_STATION)
	_add_tool_button(row, "拆除", BuildMode.DEMOLISH)
	var terrain_row := GridContainer.new()
	terrain_row.columns = 4
	terrain_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(terrain_row)
	_add_tool_button(terrain_row, "抬高", BuildMode.RAISE_TERRAIN)
	_add_tool_button(terrain_row, "降低", BuildMode.LOWER_TERRAIN)
	_add_tool_button(terrain_row, "水域", BuildMode.WATER)
	_add_tool_button(terrain_row, "陆地", BuildMode.LAND)
	_add_tool_button(terrain_row, "桥梁 $1500", BuildMode.BRIDGE)
	_add_tool_button(terrain_row, "隧道 $2500", BuildMode.TUNNEL)
	var management_row := HBoxContainer.new()
	management_row.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_child(management_row)
	var save_button := Button.new()
	save_button.text = "保存城市"
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_save_city)
	management_row.add_child(save_button)
	var load_button := Button.new()
	load_button.text = "读取存档"
	load_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	load_button.pressed.connect(_load_city)
	management_row.add_child(load_button)
	var upgrade_button := Button.new()
	upgrade_button.text = "升级选中建筑"
	upgrade_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_button.pressed.connect(_upgrade_selected_building)
	management_row.add_child(upgrade_button)

func _add_tool_button(parent: Control, caption: String, mode: BuildMode) -> void:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 42)
	button.pressed.connect(func(): _set_mode(mode))
	parent.add_child(button)

func _set_mode(mode: BuildMode) -> void:
	build_mode = mode
	mode_label.text = "当前工具：" + MODE_NAMES[mode] + ("（点击地图建设）" if mode != BuildMode.SELECT else "（点击查看地块）")
	_update_ui()

func _update_ui() -> void:
	if is_instance_valid(status_label):
		status_label.text = "资金：$%s   人口：%s   就业：%s/%s   幸福：%s%%" % [str(money), str(population), str(employed), str(jobs), str(happiness)]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			road_drag_active = build_mode == BuildMode.ROAD
			last_road_drag_cell = Vector2i(-999, -999)
			_place_from_screen(event.position)
			if road_drag_active:
				last_road_drag_cell = _grid_from_screen(event.position)
		else:
			road_drag_active = false
			last_road_drag_cell = Vector2i(-999, -999)
	elif event is InputEventScreenDrag:
		if road_drag_active and build_mode == BuildMode.ROAD:
			_extend_road_drag(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				road_drag_active = build_mode == BuildMode.ROAD
				last_road_drag_cell = Vector2i(-999, -999)
				_place_from_screen(event.position)
				if road_drag_active:
					last_road_drag_cell = _grid_from_screen(event.position)
			else:
				road_drag_active = false
				last_road_drag_cell = Vector2i(-999, -999)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = max(20.0, camera.size - 2.5)
		elif event.pressed and event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = min(65.0, camera.size + 2.5)
	elif event is InputEventMouseMotion:
		if road_drag_active and build_mode == BuildMode.ROAD and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_extend_road_drag(event.position)

func _grid_from_screen(screen_pos: Vector2) -> Vector2i:
	if camera == null:
		return Vector2i(-999, -999)
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 300.0)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector2i(-999, -999)
	var area := hit.collider as Area3D
	if area == null or not area.has_meta("grid"):
		return Vector2i(-999, -999)
	return area.get_meta("grid") as Vector2i

func _extend_road_drag(screen_pos: Vector2) -> void:
	var target := _grid_from_screen(screen_pos)
	if not city_grid.contains(target):
		return
	if not city_grid.contains(last_road_drag_cell):
		_place_road_cell(target)
		last_road_drag_cell = target
		return
	if target == last_road_drag_cell:
		return
	var path := _grid_line(last_road_drag_cell, target)
	for i in range(1, path.size()):
		_place_road_cell(path[i])
	last_road_drag_cell = target

## Integer Bresenham line: every crossed grid cell is visited without gaps.
func _grid_line(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var x := from_cell.x
	var y := from_cell.y
	var dx := absi(to_cell.x - from_cell.x)
	var sx := 1 if from_cell.x < to_cell.x else -1
	var dy := -absi(to_cell.y - from_cell.y)
	var sy := 1 if from_cell.y < to_cell.y else -1
	var error := dx + dy
	while true:
		result.append(Vector2i(x, y))
		if x == to_cell.x and y == to_cell.y:
			break
		var twice_error := 2 * error
		if twice_error >= dy:
			error += dy
			x += sx
		if twice_error <= dx:
			error += dx
			y += sy
	return result

func _place_road_cell(grid: Vector2i) -> void:
	if not city_grid.contains(grid):
		return
	var key := "%d,%d" % [grid.x, grid.y]
	if int(city_grid.get_cell(grid).get("terrain", CityGrid.Terrain.PLAIN)) == CityGrid.Terrain.WATER:
		mode_label.text = "水域不能直接铺设道路，请使用桥梁工具。"
		return
	if built_tiles.has(key):
		return
	var cost := int(MODE_COSTS[BuildMode.ROAD])
	if money < cost:
		mode_label.text = "资金不足，无法继续铺路。"
		road_drag_active = false
		return
	money -= cost
	built_tiles[key] = BuildMode.ROAD
	city_grid.set_zone(grid, BuildMode.ROAD)
	_apply_building(tile_nodes[key], BuildMode.ROAD)
	_refresh_road_visuals_around(grid)
	_update_ui()


func _place_from_screen(screen_pos: Vector2) -> void:
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 300.0)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var area: Area3D = hit.collider as Area3D
	if area == null or not area.has_meta("grid"): 
		return
	var grid: Vector2i = area.get_meta("grid")
	var key := "%d,%d" % [grid.x, grid.y]
	if build_mode == BuildMode.ROAD:
		_place_road_cell(grid)
		return
	if build_mode in [BuildMode.RAISE_TERRAIN, BuildMode.LOWER_TERRAIN, BuildMode.WATER, BuildMode.LAND]:
		if built_tiles.has(key):
			mode_label.text = "请先拆除该地块上的建筑或道路，再编辑地形。"
			return
		var cell_data := city_grid.get_cell(grid)
		var elevation := float(cell_data.get("elevation", 0.0))
		match build_mode:
			BuildMode.RAISE_TERRAIN:
				elevation = minf(12.0, elevation + 0.5)
				city_grid.set_terrain(grid, CityGrid.Terrain.HILL, elevation)
			BuildMode.LOWER_TERRAIN:
				elevation = maxf(-2.0, elevation - 0.5)
				city_grid.set_terrain(grid, CityGrid.Terrain.PLAIN if elevation <= 0.0 else CityGrid.Terrain.HILL, elevation)
			BuildMode.WATER:
				city_grid.set_terrain(grid, CityGrid.Terrain.WATER, -0.15)
			BuildMode.LAND:
				city_grid.set_terrain(grid, CityGrid.Terrain.PLAIN, maxf(0.0, elevation))
		area.position = city_grid.world_position(grid)
		_refresh_terrain_visuals_around(grid)
		mode_label.text = "%s完成，当前高度 %.1f。" % [MODE_NAMES[build_mode], city_grid.get_cell(grid).get("elevation", 0.0)]
		return
	if build_mode == BuildMode.SELECT:
		selected_tile_key = key if built_tiles.has(key) else ""
		var selected_mode := int(built_tiles.get(key, -1))
		if selected_tile_key.is_empty():
			mode_label.text = "地块 %d,%d：空地" % [grid.x + 1, grid.y + 1]
		else:
			var level := int(building_levels.get(key, 1))
			mode_label.text = "地块 %d,%d：%s，等级 %d" % [grid.x + 1, grid.y + 1, MODE_NAMES.get(selected_mode, "设施"), level]
		return
	if build_mode == BuildMode.DEMOLISH:
		if not built_tiles.has(key):
			mode_label.text = "这里没有可拆除的设施。"
			return
		var old_mode := int(built_tiles[key])
		var removal_cells: Array[Vector2i] = [grid]
		# Resolve the full structure before clearing its road-zone data.
		if old_mode in [BuildMode.BRIDGE, BuildMode.TUNNEL]:
			removal_cells = _built_structure_span(grid, old_mode)
		var refund := 0
		for removal_cell in removal_cells:
			var removal_key := "%d,%d" % [removal_cell.x, removal_cell.y]
			var removed_mode := int(built_tiles.get(removal_key, -1))
			if removed_mode < 0:
				continue
			refund += int(MODE_COSTS.get(removed_mode, 0) * 0.35)
			built_tiles.erase(removal_key)
			building_levels.erase(removal_key)
			if selected_tile_key == removal_key:
				selected_tile_key = ""
			city_grid.set_zone(removal_cell, -1)
			_reset_tile_visual(tile_nodes[removal_key], removal_cell)
			_refresh_terrain_visuals_around(removal_cell)
			_refresh_water_visual(removal_cell)
			_refresh_road_visuals_around(removal_cell)
		money += refund
		_update_population()
		_update_ui()
		mode_label.text = "拆除完成，共拆除 %d 格，返还 $%d。" % [removal_cells.size(), refund]
		return
	if build_mode == BuildMode.BRIDGE:
		_place_bridge(area, grid, key)
		return
	if build_mode == BuildMode.TUNNEL:
		_place_tunnel(area, grid)
		return
	if int(city_grid.get_cell(grid).get("terrain", CityGrid.Terrain.PLAIN)) == CityGrid.Terrain.WATER:
		mode_label.text = "该地块是水域，当前版本暂不支持在水上建设。"
		return
	if built_tiles.has(key):
		mode_label.text = "该地块已经建设，请选择空地。"
		return
	var cost: int = MODE_COSTS[build_mode]
	if money < cost:
		mode_label.text = "资金不足！需要 $%d。" % cost
		return
	money -= cost
	built_tiles[key] = int(build_mode)
	city_grid.set_zone(grid, int(build_mode))
	_apply_building(area, build_mode)
	_refresh_road_visuals_around(grid)
	if build_mode == BuildMode.COMMERCIAL:
		happiness = min(100, happiness + 1)
	elif build_mode == BuildMode.PARK:
		happiness = min(100, happiness + 3)
	_update_population()
	_update_ui()
	mode_label.text = "%s建设完成！支出 $%d。" % [MODE_NAMES[build_mode], cost]

func _apply_building(tile: Area3D, mode: BuildMode) -> void:
	var mesh_instance: MeshInstance3D = null
	for child in tile.get_children():
		if child is MeshInstance3D:
			if mesh_instance == null:
				mesh_instance = child
			else:
				child.queue_free()
	if mesh_instance == null:
		mesh_instance = MeshInstance3D.new()
		var base_box := BoxMesh.new()
		base_box.size = Vector3(TILE_SIZE - 0.06, 0.08, TILE_SIZE - 0.06)
		mesh_instance.mesh = base_box
		tile.add_child(mesh_instance)
	var base_mat := StandardMaterial3D.new()
	var grid: Vector2i = tile.get_meta("grid")
	base_mat.albedo_color = Color(0.40, 0.55, 0.34) if (grid.x + grid.y) % 2 == 0 else Color(0.37, 0.51, 0.32)
	base_mat.roughness = 1.0
	mesh_instance.material_override = base_mat
	if mode == BuildMode.ROAD:
		return
	if mode == BuildMode.BRIDGE:
		base_mat.albedo_color = _terrain_color(grid)
		mesh_instance.material_override = base_mat
		_create_bridge_visual(tile, city_grid.bridge_axis(grid, BuildMode.ROAD), city_grid.bridge_deck_center_height(grid, BuildMode.ROAD) - city_grid.world_position(grid).y)
		return
	if mode == BuildMode.TUNNEL:
		base_mat.albedo_color = _terrain_color(grid)
		mesh_instance.material_override = base_mat
		return
	var zone_mat := StandardMaterial3D.new()
	zone_mat.albedo_color = MODE_COLORS[mode]
	zone_mat.roughness = 0.92
	mesh_instance.material_override = zone_mat
	_create_building_visual(tile, mode)

func _create_building_visual(tile: Area3D, mode: BuildMode) -> void:
	var grid: Vector2i = tile.get_meta("grid")
	var level := clampi(int(building_levels.get("%d,%d" % [grid.x, grid.y], 1)), 1, 3)
	var building := MeshInstance3D.new()
	building.name = "BuildingVisual"
	var box := BoxMesh.new()
	box.size = Vector3(0.95, 0.65 + float(level - 1) * 0.35, 0.95)
	building.mesh = box
	var building_mat := StandardMaterial3D.new()
	building_mat.albedo_color = MODE_COLORS[mode].lightened(0.2)
	building_mat.roughness = 0.8
	building.material_override = building_mat
	building.position = Vector3(0, 0.4 + float(level - 1) * 0.18, 0)
	tile.add_child(building)

## Finds a complete straight structure from built-tile records.
## It still works if an approach road was removed before demolition.
func _built_structure_span(cell: Vector2i, structure_mode: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var vertical := false
	for direction_check in [Vector2i(0, -1), Vector2i(0, 1)]:
		var neighbor_key := "%d,%d" % [cell.x + direction_check.x, cell.y + direction_check.y]
		if int(built_tiles.get(neighbor_key, -1)) == structure_mode:
			vertical = true
			break
	var direction := Vector2i(0, 1) if vertical else Vector2i(1, 0)
	var first := cell
	while city_grid.contains(first - direction):
		var previous_key := "%d,%d" % [first.x - direction.x, first.y - direction.y]
		if int(built_tiles.get(previous_key, -1)) != structure_mode:
			break
		first -= direction
	var last := cell
	while city_grid.contains(last + direction):
		var next_key := "%d,%d" % [last.x + direction.x, last.y + direction.y]
		if int(built_tiles.get(next_key, -1)) != structure_mode:
			break
		last += direction
	var cursor := first
	while true:
		result.append(cursor)
		if cursor == last:
			break
		cursor += direction
	return result

func _place_bridge(tile: Area3D, grid: Vector2i, key: String) -> void:
	if int(city_grid.get_cell(grid).get("terrain", CityGrid.Terrain.PLAIN)) != CityGrid.Terrain.WATER:
		mode_label.text = "桥梁必须建在水域地块上。"
		return
	var span := city_grid.bridge_span(grid, BuildMode.ROAD)
	if span.is_empty():
		mode_label.text = "这里没有两岸道路相连的有效跨水路线，请先修建两岸道路。"
		return
	var total_cost := span.size() * int(MODE_COSTS[BuildMode.BRIDGE])
	for bridge_cell in span:
		var bridge_key := "%d,%d" % [bridge_cell.x, bridge_cell.y]
		if built_tiles.has(bridge_key):
			mode_label.text = "跨水路线中已有设施，无法整段施工。"
			return
	if money < total_cost:
		mode_label.text = "资金不足！整段桥梁需要 $%d，当前资金 $%d；未进行施工。" % [total_cost, money]
		return
	# Validate the complete span and total cost before mutating any cell.
	money -= total_cost
	for bridge_cell in span:
		var bridge_key := "%d,%d" % [bridge_cell.x, bridge_cell.y]
		var bridge_tile: Area3D = tile_nodes[bridge_key]
		built_tiles[bridge_key] = BuildMode.BRIDGE
		city_grid.set_zone(bridge_cell, BuildMode.ROAD)
		_apply_building(bridge_tile, BuildMode.BRIDGE)
	for bridge_cell in span:
		_refresh_road_visuals_around(bridge_cell)
	_update_ui()
	mode_label.text = "整段桥梁建成！共 %d 格，方向：%s，总支出 $%d。" % [span.size(), city_grid.bridge_axis(grid, BuildMode.ROAD), total_cost]

func _place_tunnel(tile: Area3D, grid: Vector2i) -> void:
	if int(city_grid.get_cell(grid).get("terrain", CityGrid.Terrain.PLAIN)) != CityGrid.Terrain.HILL:
		mode_label.text = "隧道必须穿过山地地块。"
		return
	var span := city_grid.tunnel_span(grid, BuildMode.ROAD)
	if span.is_empty():
		mode_label.text = "未找到两端接入道路的连续山体路线，请先修建山体两侧道路。"
		return
	var total_cost := span.size() * int(MODE_COSTS[BuildMode.TUNNEL])
	for tunnel_cell in span:
		var tunnel_key := "%d,%d" % [tunnel_cell.x, tunnel_cell.y]
		if built_tiles.has(tunnel_key):
			mode_label.text = "隧道路线上已有设施，无法施工。"
			return
	if money < total_cost:
		mode_label.text = "资金不足！整段隧道需要 $%d，当前资金 $%d；未进行施工。" % [total_cost, money]
		return
	money -= total_cost
	var axis := city_grid.tunnel_axis(grid, BuildMode.ROAD)
	for i in range(span.size()):
		var tunnel_cell: Vector2i = span[i]
		var tunnel_key := "%d,%d" % [tunnel_cell.x, tunnel_cell.y]
		var tunnel_tile: Area3D = tile_nodes[tunnel_key]
		built_tiles[tunnel_key] = BuildMode.TUNNEL
		city_grid.set_zone(tunnel_cell, BuildMode.ROAD)
		_apply_building(tunnel_tile, BuildMode.TUNNEL)
		_create_tunnel_visual(tunnel_tile, axis, i == 0, i == span.size() - 1)
	for tunnel_cell in span:
		_refresh_road_visuals_around(tunnel_cell)
	_update_ui()
	mode_label.text = "整段隧道建成！共 %d 格，方向：%s，总支出 $%d。" % [span.size(), axis, total_cost]

func _create_tunnel_visual(tile: Area3D, axis: String, entrance_start: bool, entrance_end: bool) -> void:
	for child in tile.get_children():
		if child is MeshInstance3D and child.name.begins_with("TunnelVisual_"):
			child.queue_free()
	if axis == "none":
		return
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.40, 0.42, 0.44)
	concrete.roughness = 0.95
	var darkness := StandardMaterial3D.new()
	darkness.albedo_color = Color(0.035, 0.04, 0.05)
	darkness.roughness = 1.0
	var road_size := Vector3(0.90, 0.055, TILE_SIZE + 0.04)
	if axis == "east_west":
		road_size = Vector3(TILE_SIZE + 0.04, 0.055, 0.90)
	_add_road_piece(tile, "TunnelVisual_Road", road_size, Vector3(0, 0.075, 0), darkness)
	for end_sign in [-1.0, 1.0]:
		var is_entrance := entrance_start if end_sign < 0.0 else entrance_end
		if not is_entrance:
			continue
		var pillar_size := Vector3(0.16, 0.90, 0.18)
		var lintel_size := Vector3(1.20, 0.18, 0.18)
		var portal_z: float = end_sign * (TILE_SIZE * 0.47)
		var left_position := Vector3(-0.54, 0.43, portal_z)
		var right_position := Vector3(0.54, 0.43, portal_z)
		var lintel_position := Vector3(0, 0.88, portal_z)
		if axis == "east_west":
			pillar_size = Vector3(0.18, 0.90, 0.16)
			lintel_size = Vector3(0.18, 0.18, 1.20)
			var portal_x: float = end_sign * (TILE_SIZE * 0.47)
			left_position = Vector3(portal_x, 0.43, -0.54)
			right_position = Vector3(portal_x, 0.43, 0.54)
			lintel_position = Vector3(portal_x, 0.88, 0)
		_add_road_piece(tile, "TunnelVisual_PortalLeft_%s" % str(end_sign), pillar_size, left_position, concrete)
		_add_road_piece(tile, "TunnelVisual_PortalRight_%s" % str(end_sign), pillar_size, right_position, concrete)
		_add_road_piece(tile, "TunnelVisual_Lintel_%s" % str(end_sign), lintel_size, lintel_position, concrete)

func _create_bridge_visual(tile: Area3D, axis: String, deck_center_y: float) -> void:
	for child in tile.get_children():
		if child is MeshInstance3D and child.name.begins_with("BridgeVisual_"):
			child.queue_free()
	if axis == "none":
		return
	var deck_material := StandardMaterial3D.new()
	deck_material.albedo_color = Color(0.30, 0.32, 0.35)
	deck_material.roughness = 0.82
	var rail_material := StandardMaterial3D.new()
	rail_material.albedo_color = Color(0.72, 0.74, 0.77)
	rail_material.roughness = 0.68
	var pier_material := StandardMaterial3D.new()
	pier_material.albedo_color = Color(0.38, 0.39, 0.40)
	pier_material.roughness = 0.95
	var deck_size := Vector3(0.92, 0.16, TILE_SIZE + 0.04)
	if axis == "east_west":
		deck_size = Vector3(TILE_SIZE + 0.04, 0.16, 0.92)
	_add_road_piece(tile, "BridgeVisual_Deck", deck_size, Vector3(0, deck_center_y, 0), deck_material)
	for side in [-1.0, 1.0]:
		var rail_size := Vector3(0.08, 0.34, TILE_SIZE)
		var rail_position := Vector3(side * 0.48, deck_center_y + 0.25, 0)
		var pier_position := Vector3(side * 0.29, (deck_center_y - 0.08) * 0.5 - 0.15, 0)
		var pier_size := Vector3(0.20, 0.55, 0.22)
		if axis == "east_west":
			rail_size = Vector3(TILE_SIZE, 0.34, 0.08)
			rail_position = Vector3(0, deck_center_y + 0.25, side * 0.48)
			pier_position = Vector3(0, 0, side * 0.29)
			pier_size = Vector3(0.22, 0.55, 0.20)
		var pier_bottom := -0.20
		var pier_top := deck_center_y - 0.08
		pier_size.y = maxf(0.2, pier_top - pier_bottom)
		if axis == "east_west":
			pier_position.y = (pier_top + pier_bottom) * 0.5
		else:
			pier_position.y = (pier_top + pier_bottom) * 0.5
		_add_road_piece(tile, "BridgeVisual_Rail_%s" % str(side), rail_size, rail_position, rail_material)
		_add_road_piece(tile, "BridgeVisual_Pier_%s" % str(side), pier_size, pier_position, pier_material)

func _refresh_road_visuals_around(grid: Vector2i) -> void:
	_refresh_road_visual(grid)
	for offset in CityGrid.CARDINALS:
		_refresh_road_visual(grid + offset)

func _refresh_road_visual(grid: Vector2i) -> void:
	if not city_grid.contains(grid):
		return
	var key := "%d,%d" % [grid.x, grid.y]
	if not tile_nodes.has(key):
		return
	var tile: Area3D = tile_nodes[key]
	for child in tile.get_children():
		if child is MeshInstance3D and child.name.begins_with("RoadVisual"):
			child.queue_free()
	if int(built_tiles.get(key, -1)) != BuildMode.ROAD:
		return
	var asphalt := StandardMaterial3D.new()
	asphalt.albedo_color = Color(0.16, 0.18, 0.20)
	asphalt.roughness = 0.96
	var mask := city_grid.road_connection_mask(grid, BuildMode.ROAD)
	_add_road_piece(tile, "RoadVisual_Center", Vector3(TILE_SIZE * 0.56, 0.055, TILE_SIZE * 0.56), Vector3(0, 0.065, 0), asphalt)
	for i in range(CityGrid.CARDINALS.size()):
		if (mask & (1 << i)) == 0:
			continue
		var direction: Vector2i = CityGrid.CARDINALS[i]
		var piece_size := Vector3(TILE_SIZE * 0.56, 0.055, TILE_SIZE * 0.56)
		var neighbor := grid + direction
		var current_height := float(city_grid.get_cell(grid).get("elevation", 0.0))
		var neighbor_height := float(city_grid.get_cell(neighbor).get("elevation", current_height))
		var rise := neighbor_height - current_height
		var slope_angle := atan(rise / TILE_SIZE)
		var piece_position := Vector3(direction.x * TILE_SIZE * 0.36, 0.065 + rise * 0.18, direction.y * TILE_SIZE * 0.36)
		if direction.x != 0:
			piece_size.x = TILE_SIZE * 0.5
		else:
			piece_size.z = TILE_SIZE * 0.5
		var arm_name := "RoadVisual_Arm_%d" % i
		_add_road_piece(tile, arm_name, piece_size, piece_position, asphalt)
		var arm: MeshInstance3D = tile.get_node(arm_name)
		arm.rotation.z = slope_angle * direction.x
		arm.rotation.x = -slope_angle * direction.y

func _add_road_piece(parent: Area3D, piece_name: String, piece_size: Vector3, piece_position: Vector3, material: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := BoxMesh.new()
	mesh.size = piece_size
	piece.mesh = mesh
	piece.position = piece_position
	piece.material_override = material
	parent.add_child(piece)

func _terrain_color(grid: Vector2i) -> Color:
	var data := city_grid.get_cell(grid)
	match int(data.get("terrain", CityGrid.Terrain.PLAIN)):
		CityGrid.Terrain.WATER:
			return Color(0.12, 0.38, 0.62)
		CityGrid.Terrain.HILL:
			return Color(0.48, 0.43, 0.30)
		CityGrid.Terrain.COAST:
			return Color(0.68, 0.62, 0.43)
	return Color(0.40, 0.55, 0.34) if (grid.x + grid.y) % 2 == 0 else Color(0.37, 0.51, 0.32)

func _refresh_terrain_visuals_around(grid: Vector2i) -> void:
	_refresh_terrain_visual(grid)
	_refresh_water_visual(grid)
	for offset in CityGrid.CARDINALS:
		_refresh_terrain_visual(grid + offset)
		_refresh_water_visual(grid + offset)
	# A changed elevation also changes the ramp geometry of adjacent roads.
	_refresh_road_visuals_around(grid)

func _refresh_terrain_visual(grid: Vector2i) -> void:
	if not city_grid.contains(grid):
		return
	var key := "%d,%d" % [grid.x, grid.y]
	if not tile_nodes.has(key):
		return
	var tile: Area3D = tile_nodes[key]
	tile.position = city_grid.world_position(grid)
	for child in tile.get_children():
		if child is MeshInstance3D and (child.name.begins_with("TerrainSide_") or child.name.begins_with("WaterVisual_")):
			child.queue_free()
		elif child is MeshInstance3D and not child.name.begins_with("RoadVisual"):
			var material := StandardMaterial3D.new()
			material.albedo_color = _terrain_color(grid)
			material.roughness = 1.0
			child.material_override = material
	var current_elevation := float(city_grid.get_cell(grid).get("elevation", 0.0))
	var side_material := StandardMaterial3D.new()
	side_material.albedo_color = _terrain_color(grid).darkened(0.22)
	side_material.roughness = 1.0
	for i in range(CityGrid.CARDINALS.size()):
		var neighbor: Vector2i = grid + CityGrid.CARDINALS[i]
		var neighbor_elevation := 0.0
		if city_grid.contains(neighbor):
			neighbor_elevation = float(city_grid.get_cell(neighbor).get("elevation", 0.0))
		var drop := current_elevation - neighbor_elevation
		if drop <= 0.05:
			continue
		var side := MeshInstance3D.new()
		side.name = "TerrainSide_%d" % i
		var side_mesh := BoxMesh.new()
		if i % 2 == 0:
			side_mesh.size = Vector3(TILE_SIZE - 0.06, drop, 0.08)
		else:
			side_mesh.size = Vector3(0.08, drop, TILE_SIZE - 0.06)
		side.mesh = side_mesh
		var edge := TILE_SIZE * 0.5 - 0.04
		var side_x := 0.0
		var side_z := 0.0
		match i:
			0:
				side_z = -edge
			1:
				side_x = edge
			2:
				side_z = edge
			3:
				side_x = -edge
		side.position = Vector3(side_x, -drop * 0.5, side_z)
		side.material_override = side_material
		tile.add_child(side)

func _refresh_water_visual(grid: Vector2i) -> void:
	if not city_grid.contains(grid):
		return
	var key := "%d,%d" % [grid.x, grid.y]
	if not tile_nodes.has(key):
		return
	var tile: Area3D = tile_nodes[key]
	for child in tile.get_children():
		if child is MeshInstance3D and child.name.begins_with("WaterVisual_"):
			child.queue_free()
	if int(city_grid.get_cell(grid).get("terrain", CityGrid.Terrain.PLAIN)) != CityGrid.Terrain.WATER:
		return
	var mask := city_grid.water_connection_mask(grid)
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color(0.08, 0.42, 0.72)
	water_material.roughness = 0.28
	water_material.metallic = 0.08
	_add_water_piece(tile, "WaterVisual_Center", Vector3(TILE_SIZE * 0.72, 0.035, TILE_SIZE * 0.72), Vector3(0, 0.055, 0), water_material)
	for i in range(CityGrid.CARDINALS.size()):
		if (mask & (1 << i)) == 0:
			continue
		var direction: Vector2i = CityGrid.CARDINALS[i]
		var piece_size := Vector3(TILE_SIZE * 0.72, 0.035, TILE_SIZE * 0.72)
		var piece_position := Vector3(direction.x * TILE_SIZE * 0.34, 0.055, direction.y * TILE_SIZE * 0.34)
		if direction.x != 0:
			piece_size.x = TILE_SIZE * 0.5
		else:
			piece_size.z = TILE_SIZE * 0.5
		_add_water_piece(tile, "WaterVisual_Arm_%d" % i, piece_size, piece_position, water_material)

func _add_water_piece(parent: Area3D, piece_name: String, piece_size: Vector3, piece_position: Vector3, material: Material) -> void:
	var piece := MeshInstance3D.new()
	piece.name = piece_name
	var mesh := BoxMesh.new()
	mesh.size = piece_size
	piece.mesh = mesh
	piece.position = piece_position
	piece.material_override = material
	parent.add_child(piece)

func _upgrade_selected_building() -> void:
	if selected_tile_key.is_empty() or not built_tiles.has(selected_tile_key):
		mode_label.text = "请先使用“查看”工具选择一栋住宅、商业或工业建筑。"
		return
	var mode := int(built_tiles[selected_tile_key])
	if mode not in [BuildMode.RESIDENTIAL, BuildMode.COMMERCIAL, BuildMode.INDUSTRIAL]:
		mode_label.text = "道路、公园、桥梁和隧道暂不支持升级。"
		return
	var current_level := int(building_levels.get(selected_tile_key, 1))
	if current_level >= 3:
		mode_label.text = "该建筑已经达到最高等级 3。"
		return
	var upgrade_cost := current_level * 1000
	if money < upgrade_cost:
		mode_label.text = "升级资金不足，需要 $%d。" % upgrade_cost
		return
	money -= upgrade_cost
	building_levels[selected_tile_key] = current_level + 1
	var tile: Area3D = tile_nodes[selected_tile_key]
	for child in tile.get_children():
		if child.name == "BuildingVisual":
			child.queue_free()
	_create_building_visual(tile, mode)
	_update_population()
	_update_ui()
	mode_label.text = "建筑升级成功：等级 %d → %d，花费 $%d。人口/岗位与收入将同步提升。" % [current_level, current_level + 1, upgrade_cost]

func _update_population() -> void:
	var economy := CityEconomy.calculate(built_tiles, building_levels)
	population = int(economy["population"])
	jobs = int(economy["jobs"])
	employed = int(economy["employed"])
	unemployment_rate = float(economy["unemployment_rate"])
	residential_demand = int(economy["residential_demand"])
	commercial_demand = int(economy["commercial_demand"])

func _save_city() -> void:
	var save_data := {
		"version": 4,
		"money": money,
		"happiness": happiness,
		"built_tiles": built_tiles,
		"building_levels": building_levels,
		"city_grid": city_grid.to_dictionary()
	}
	var file := FileAccess.open("user://city_save.json", FileAccess.WRITE)
	if file == null:
		mode_label.text = "保存失败：无法写入本地存档。"
		return
	file.store_string(JSON.stringify(save_data))
	file.close()
	mode_label.text = "城市已保存到本机。"

func _load_city() -> void:
	if not FileAccess.file_exists("user://city_save.json"):
		mode_label.text = "没有找到本地存档。"
		return
	var file := FileAccess.open("user://city_save.json", FileAccess.READ)
	if file == null:
		mode_label.text = "读取失败：无法打开存档。"
		return
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) not in [1, 2, 3, 4]:
		mode_label.text = "存档格式不正确或版本不兼容。"
		return
	if typeof(parsed.get("built_tiles", {})) != TYPE_DICTIONARY:
		mode_label.text = "存档地块数据损坏，未覆盖当前城市。"
		return

	var loaded_grid := CityGrid.new(MAP_SIZE, MAP_SIZE, TILE_SIZE)
	if int(parsed.get("version", 0)) >= 3:
		if typeof(parsed.get("city_grid", {})) != TYPE_DICTIONARY or not loaded_grid.load_dictionary(parsed.get("city_grid", {})):
			mode_label.text = "存档地形数据损坏，未覆盖当前城市。"
			return
	var saved_tiles: Dictionary = parsed.get("built_tiles", {})
	if not _validate_saved_tiles(saved_tiles, loaded_grid):
		mode_label.text = "存档建筑数据损坏，未覆盖当前城市。"
		return
	var saved_levels: Dictionary = {}
	if int(parsed.get("version", 0)) >= 4:
		if typeof(parsed.get("building_levels", {})) != TYPE_DICTIONARY:
			mode_label.text = "存档建筑等级数据损坏，未覆盖当前城市。"
			return
		saved_levels = parsed.get("building_levels", {})
		if not _validate_building_levels(saved_levels, saved_tiles):
			mode_label.text = "存档建筑等级数据无效，未覆盖当前城市。"
			return

	# 完成数据校验后再清理旧城市，避免损坏存档破坏当前进度。
	for key in tile_nodes.keys():
		var tile: Area3D = tile_nodes[key]
		_reset_tile_visual(tile, Vector2i(int(key.split(",")[0]), int(key.split(",")[1])))
	built_tiles.clear()
	building_levels.clear()
	building_levels = saved_levels.duplicate()
	selected_tile_key = ""
	city_grid = loaded_grid
	for key in tile_nodes.keys():
		var coords: PackedStringArray = key.split(",")
		var cell := Vector2i(int(coords[0]), int(coords[1]))
		var tile: Area3D = tile_nodes[key]
		tile.position = city_grid.world_position(cell)
		_refresh_terrain_visual(cell)
		_refresh_water_visual(cell)
	money = max(0, int(parsed.get("money", STARTING_MONEY)))
	happiness = clampi(int(parsed.get("happiness", 70)), 0, 100)
	for key in saved_tiles.keys():
		if not tile_nodes.has(key):
			continue
		var mode := int(saved_tiles[key])
		if not _is_valid_build_mode(mode):
			continue
		built_tiles[key] = mode
		var coords: PackedStringArray = key.split(",")
		var restored_cell := Vector2i(int(coords[0]), int(coords[1]))
		city_grid.set_zone(restored_cell, BuildMode.ROAD if mode in [BuildMode.BRIDGE, BuildMode.TUNNEL] else mode)
		var tile: Area3D = tile_nodes[key]
		_apply_building(tile, mode)
	for key in built_tiles.keys():
		var restored_mode := int(built_tiles[key])
		var coords: PackedStringArray = key.split(",")
		var restored_cell := Vector2i(int(coords[0]), int(coords[1]))
		if restored_mode == BuildMode.ROAD or restored_mode == BuildMode.TUNNEL or restored_mode == BuildMode.BRIDGE:
			_refresh_road_visuals_around(restored_cell)
		if restored_mode == BuildMode.BRIDGE:
			var bridge_axis := city_grid.bridge_axis(restored_cell, BuildMode.ROAD)
			var bridge_tile: Area3D = tile_nodes[key]
			_create_bridge_visual(bridge_tile, bridge_axis, city_grid.bridge_deck_center_height(restored_cell, BuildMode.ROAD) - city_grid.world_position(restored_cell).y)
		elif restored_mode == BuildMode.TUNNEL:
			var tunnel_span := city_grid.tunnel_span(restored_cell, BuildMode.ROAD)
			if not tunnel_span.is_empty() and restored_cell == tunnel_span[0]:
				var tunnel_axis := city_grid.tunnel_axis(restored_cell, BuildMode.ROAD)
				for i in range(tunnel_span.size()):
					var tunnel_key := "%d,%d" % [tunnel_span[i].x, tunnel_span[i].y]
					_create_tunnel_visual(tile_nodes[tunnel_key], tunnel_axis, i == 0, i == tunnel_span.size() - 1)
	_update_population()
	_update_ui()
	mode_label.text = "城市存档读取完成。"

func _validate_building_levels(saved_levels: Dictionary, saved_tiles: Dictionary) -> bool:
	for key in saved_levels.keys():
		if typeof(key) != TYPE_STRING or not saved_tiles.has(key):
			return false
		if typeof(saved_levels[key]) != TYPE_INT:
			return false
		var mode := int(saved_tiles[key])
		if mode not in [BuildMode.RESIDENTIAL, BuildMode.COMMERCIAL, BuildMode.INDUSTRIAL]:
			return false
		if int(saved_levels[key]) < 2 or int(saved_levels[key]) > 3:
			return false
	return true

func _is_valid_build_mode(mode: int) -> bool:
	return mode in [BuildMode.ROAD, BuildMode.RESIDENTIAL, BuildMode.COMMERCIAL, BuildMode.INDUSTRIAL, BuildMode.PARK, BuildMode.BRIDGE, BuildMode.TUNNEL, BuildMode.SCHOOL, BuildMode.HOSPITAL, BuildMode.FIRE_STATION, BuildMode.POLICE_STATION]

func _validate_saved_tiles(saved_tiles: Dictionary, loaded_grid: CityGrid) -> bool:
	for key in saved_tiles.keys():
		if typeof(key) != TYPE_STRING:
			return false
		var coordinates := String(key).split(",")
		if coordinates.size() != 2 or not coordinates[0].is_valid_int() or not coordinates[1].is_valid_int():
			return false
		if not tile_nodes.has(key):
			return false
		if typeof(saved_tiles[key]) != TYPE_INT:
			return false
		var mode := int(saved_tiles[key])
		if not _is_valid_build_mode(mode):
			return false
		var cell := Vector2i(int(coordinates[0]), int(coordinates[1]))
		var terrain := int(loaded_grid.get_cell(cell).get("terrain", CityGrid.Terrain.PLAIN))
		if mode == BuildMode.BRIDGE and terrain != CityGrid.Terrain.WATER:
			return false
		if mode == BuildMode.TUNNEL:
			var elevation := float(loaded_grid.get_cell(cell).get("elevation", 0.0))
			if terrain != CityGrid.Terrain.HILL or elevation <= 1.0:
				return false
		if mode not in [BuildMode.BRIDGE, BuildMode.TUNNEL] and terrain == CityGrid.Terrain.WATER:
			return false
	return true

func _reset_tile_visual(tile: Area3D, grid: Vector2i) -> void:
	for child in tile.get_children():
		if child is MeshInstance3D:
			child.queue_free()
	var base_mesh := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(TILE_SIZE - 0.06, 0.08, TILE_SIZE - 0.06)
	base_mesh.mesh = base_box
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.40, 0.55, 0.34) if (grid.x + grid.y) % 2 == 0 else Color(0.37, 0.51, 0.32)
	base_mat.roughness = 1.0
	base_mesh.material_override = base_mat
	tile.add_child(base_mesh)

func _process(delta: float) -> void:
	economy_clock += delta
	if economy_clock >= economy_period:
		economy_clock = 0.0
		_run_economy_cycle()

func _run_economy_cycle() -> void:
	var economy := CityEconomy.calculate(built_tiles, building_levels)
	_update_population()
	last_income = int(economy["income"])
	last_expenses = int(economy["expenses"])
	money += int(economy["net"])
	if money < 0 or unemployment_rate > 0.5:
		happiness = max(0, happiness - 2)
	else:
		happiness = min(100, happiness + min(1, int(economy["counts"]["parks"])))
	_update_ui()
	if is_instance_valid(mode_label):
		mode_label.text = "净收支 $%d（收入 $%d / 支出 $%d）；就业 %d/%d（失业率 %.0f%%）；住宅需求 %d%%、商业需求 %d%%。" % [
			int(economy["net"]), last_income, last_expenses, employed, jobs,
			unemployment_rate * 100.0, residential_demand, commercial_demand
		]
