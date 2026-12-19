extends Node3D

const MAP_SIZE := 20
const TILE_SIZE := 2.0
const STARTING_MONEY := 50000

enum BuildMode { SELECT, ROAD, RESIDENTIAL, COMMERCIAL, INDUSTRIAL, PARK }

var build_mode: BuildMode = BuildMode.ROAD
var money := STARTING_MONEY
var population := 0
var happiness := 70
var built_tiles: Dictionary = {}
var tile_materials: Dictionary = {}
var camera_pivot: Node3D
var camera: Camera3D
var status_label: Label
var mode_label: Label
var map_root: Node3D
var drag_origin := Vector2.ZERO
var dragging := false

const MODE_NAMES := {
	BuildMode.SELECT: "查看",
	BuildMode.ROAD: "道路",
	BuildMode.RESIDENTIAL: "住宅区",
	BuildMode.COMMERCIAL: "商业区",
	BuildMode.INDUSTRIAL: "工业区",
	BuildMode.PARK: "公园"
}
const MODE_COSTS := {
	BuildMode.ROAD: 100,
	BuildMode.RESIDENTIAL: 500,
	BuildMode.COMMERCIAL: 700,
	BuildMode.INDUSTRIAL: 600,
	BuildMode.PARK: 300
}
const MODE_COLORS := {
	BuildMode.ROAD: Color(0.22, 0.24, 0.27),
	BuildMode.RESIDENTIAL: Color(0.25, 0.68, 0.38),
	BuildMode.COMMERCIAL: Color(0.25, 0.52, 0.88),
	BuildMode.INDUSTRIAL: Color(0.85, 0.62, 0.22),
	BuildMode.PARK: Color(0.12, 0.55, 0.30)
}

func _ready() -> void:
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
			tile.position = Vector3((x - MAP_SIZE / 2.0 + 0.5) * TILE_SIZE, 0, (z - MAP_SIZE / 2.0 + 0.5) * TILE_SIZE)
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
	status_label.add_theme_font_size_override("font_size", 18)
	top.add_child(status_label)

	var tools_panel := PanelContainer.new()
	tools_panel.anchor_left = 0.02
	tools_panel.anchor_top = 0.84
	tools_panel.anchor_right = 0.98
	tools_panel.anchor_bottom = 0.98
	layer.add_child(tools_panel)
	var tools := VBoxContainer.new()
	tools_panel.add_child(tools)
	mode_label = Label.new()
	mode_label.text = "选择建设工具"
	mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tools.add_child(mode_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_child(row)
	_add_tool_button(row, "查看", BuildMode.SELECT)
	_add_tool_button(row, "道路 $100", BuildMode.ROAD)
	_add_tool_button(row, "住宅 $500", BuildMode.RESIDENTIAL)
	_add_tool_button(row, "商业 $700", BuildMode.COMMERCIAL)
	_add_tool_button(row, "工业 $600", BuildMode.INDUSTRIAL)
	_add_tool_button(row, "公园 $300", BuildMode.PARK)

func _add_tool_button(parent: HBoxContainer, caption: String, mode: BuildMode) -> void:
	var button := Button.new()
	button.text = caption
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, 48)
	button.pressed.connect(func(): _set_mode(mode))
	parent.add_child(button)

func _set_mode(mode: BuildMode) -> void:
	build_mode = mode
	mode_label.text = "当前工具：" + MODE_NAMES[mode] + ("（点击地图建设）" if mode != BuildMode.SELECT else "（点击查看地块）")
	_update_ui()

func _update_ui() -> void:
	if is_instance_valid(status_label):
		status_label.text = "资金：$%s   人口：%s   幸福度：%s%%   " % [str(money), str(population), str(happiness)]

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		_place_from_screen(event.position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_place_from_screen(event.position)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.size = max(20.0, camera.size - 2.5)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.size = min(65.0, camera.size + 2.5)

func _place_from_screen(screen_pos: Vector2) -> void:
	var origin := camera.project_ray_origin(screen_pos)
	var direction := camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 300.0)
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var area := hit.collider
	if not area is Area3D or not area.has_meta("grid"):
		return
	var grid: Vector2i = area.get_meta("grid")
	var key := "%d,%d" % [grid.x, grid.y]
	if build_mode == BuildMode.SELECT:
		mode_label.text = "地块 %d,%d：%s" % [grid.x + 1, grid.y + 1, str(built_tiles.get(key, "空地"))]
		return
	if built_tiles.has(key):
		mode_label.text = "该地块已经建设，请选择空地。"
		return
	var cost: int = MODE_COSTS[build_mode]
	if money < cost:
		mode_label.text = "资金不足！需要 $%d。" % cost
		return
	money -= cost
	built_tiles[key] = MODE_NAMES[build_mode]
	_apply_building(area, build_mode)
	if build_mode == BuildMode.RESIDENTIAL:
		population += 20
	elif build_mode == BuildMode.COMMERCIAL:
		happiness = min(100, happiness + 1)
	elif build_mode == BuildMode.PARK:
		happiness = min(100, happiness + 3)
	_update_ui()
	mode_label.text = "%s建设完成！支出 $%d。" % [MODE_NAMES[build_mode], cost]

func _apply_building(tile: Area3D, mode: BuildMode) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = MODE_COLORS[mode]
	mat.roughness = 0.92
	var mesh_instance := tile.get_child(0) as MeshInstance3D
	mesh_instance.material_override = mat
	if mode == BuildMode.ROAD:
		return
	var building := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.95, 0.65, 0.95)
	building.mesh = box
	var building_mat := StandardMaterial3D.new()
	building_mat.albedo_color = MODE_COLORS[mode].lightened(0.2)
	building_mat.roughness = 0.8
	building.material_override = building_mat
	building.position = Vector3(0, 0.4, 0)
	tile.add_child(building)

func _process(_delta: float) -> void:
	pass
