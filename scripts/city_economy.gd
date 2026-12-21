class_name CityEconomy
extends RefCounted

# Keep these values aligned with BuildMode in main.gd.
const ROAD := 1
const RESIDENTIAL := 2
const COMMERCIAL := 3
const INDUSTRIAL := 4
const PARK := 5
const BRIDGE := 6
const TUNNEL := 12

static func calculate(built_tiles: Dictionary) -> Dictionary:
	var counts := {
		"residential": 0,
		"commercial": 0,
			"industrial": 0,
		"parks": 0,
		"roads": 0,
		"bridges": 0,
		"tunnels": 0
	}
	for value in built_tiles.values():
		match int(value):
			RESIDENTIAL:
				counts["residential"] += 1
			COMMERCIAL:
				counts["commercial"] += 1
			INDUSTRIAL:
				counts["industrial"] += 1
			PARK:
				counts["parks"] += 1
			ROAD:
				counts["roads"] += 1
			BRIDGE:
				counts["bridges"] += 1
			TUNNEL:
				counts["tunnels"] += 1

	var population: int = counts["residential"] * 20
	var jobs: int = counts["commercial"] * 20 + counts["industrial"] * 30
	var employed: int = mini(population, jobs)
	var unemployment_rate := 0.0
	if population > 0:
		unemployment_rate = float(population - employed) / float(population)
	var income: int = counts["residential"] * 35 + counts["commercial"] * 110 + counts["industrial"] * 90
	var zone_maintenance: int = (counts["residential"] + counts["commercial"] + counts["industrial"] + counts["parks"]) * 12
	var road_maintenance: int = counts["roads"] * 3
	var bridge_maintenance: int = counts["bridges"] * 8
	var tunnel_maintenance: int = counts["tunnels"] * 10
	var expenses := zone_maintenance + road_maintenance + bridge_maintenance + tunnel_maintenance
	return {
		"counts": counts,
		"population": population,
		"jobs": jobs,
		"employed": employed,
		"unemployment_rate": unemployment_rate,
		"residential_demand": clampi(50 + (jobs - population) * 2, 0, 100),
		"commercial_demand": clampi(50 + (population - jobs) * 2, 0, 100),
		"income": income,
		"zone_maintenance": zone_maintenance,
		"road_maintenance": road_maintenance,
		"bridge_maintenance": bridge_maintenance,
		"tunnel_maintenance": tunnel_maintenance,
		"expenses": expenses,
		"net": income - expenses
	}
