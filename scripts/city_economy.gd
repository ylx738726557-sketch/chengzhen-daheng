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
const SCHOOL := 13
const HOSPITAL := 14
const FIRE_STATION := 15
const POLICE_STATION := 16

static func calculate(built_tiles: Dictionary, building_levels: Dictionary = {}) -> Dictionary:
	var counts := {
		"residential": 0,
		"commercial": 0,
		"industrial": 0,
		"parks": 0,
		"roads": 0,
		"bridges": 0,
		"tunnels": 0,
		"schools": 0,
		"hospitals": 0,
		"fire_stations": 0,
		"police_stations": 0
	}
	var residential_capacity := 0
	var commercial_jobs := 0
	var industrial_jobs := 0
	var residential_income := 0
	var commercial_income := 0
	var industrial_income := 0
	var upgraded_zone_maintenance := 0
	for key in built_tiles.keys():
		var level := clampi(int(building_levels.get(key, 1)), 1, 3)
		match int(built_tiles[key]):
			RESIDENTIAL:
				counts["residential"] += 1
				residential_capacity += 20 * level
				residential_income += 35 * level
				upgraded_zone_maintenance += 12 * level
			COMMERCIAL:
				counts["commercial"] += 1
				commercial_jobs += 20 * level
				commercial_income += 110 * level
				upgraded_zone_maintenance += 12 * level
			INDUSTRIAL:
				counts["industrial"] += 1
				industrial_jobs += 30 * level
				industrial_income += 90 * level
				upgraded_zone_maintenance += 12 * level
			PARK:
				counts["parks"] += 1
				upgraded_zone_maintenance += 12
			ROAD:
				counts["roads"] += 1
			BRIDGE:
				counts["bridges"] += 1
			TUNNEL:
				counts["tunnels"] += 1
			SCHOOL:
				counts["schools"] += 1
				upgraded_zone_maintenance += 40
			HOSPITAL:
				counts["hospitals"] += 1
				upgraded_zone_maintenance += 60
			FIRE_STATION:
				counts["fire_stations"] += 1
				upgraded_zone_maintenance += 45
			POLICE_STATION:
				counts["police_stations"] += 1
				upgraded_zone_maintenance += 45

	var population: int = residential_capacity
	var jobs: int = commercial_jobs + industrial_jobs
	var employed: int = mini(population, jobs)
	var unemployment_rate := 0.0
	if population > 0:
		unemployment_rate = float(population - employed) / float(population)
	var income: int = residential_income + commercial_income + industrial_income
	var zone_maintenance: int = upgraded_zone_maintenance
	var road_maintenance: int = counts["roads"] * 3
	var bridge_maintenance: int = counts["bridges"] * 8
	var tunnel_maintenance: int = counts["tunnels"] * 10
	var expenses := zone_maintenance + road_maintenance + bridge_maintenance + tunnel_maintenance
	var education_coverage := 0.0
	var health_coverage := 0.0
	var fire_coverage := 0.0
	var police_coverage := 0.0
	if population > 0:
		education_coverage = minf(100.0, float(counts["schools"] * 10000) / float(population))
		health_coverage = minf(100.0, float(counts["hospitals"] * 15000) / float(population))
		fire_coverage = minf(100.0, float(counts["fire_stations"] * 20000) / float(population))
		police_coverage = minf(100.0, float(counts["police_stations"] * 20000) / float(population))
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
		"education_coverage": education_coverage,
		"health_coverage": health_coverage,
		"fire_coverage": fire_coverage,
		"police_coverage": police_coverage,
		"expenses": expenses,
		"net": income - expenses
	}
