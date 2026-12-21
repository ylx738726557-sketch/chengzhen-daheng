extends SceneTree

const Economy = preload("res://scripts/city_economy.gd")

func _initialize() -> void:
	var empty := Economy.calculate({})
	assert(empty["population"] == 0)
	assert(empty["jobs"] == 0)
	assert(empty["employed"] == 0)
	assert(empty["unemployment_rate"] == 0.0)
	assert(empty["residential_demand"] == 50)
	assert(empty["commercial_demand"] == 50)
	assert(empty["net"] == 0)

	var balanced := Economy.calculate({
		"0,0": 2,
		"1,0": 3,
		"2,0": 4,
		"3,0": 5,
		"4,0": 1,
		"5,0": 6,
		"6,0": 12
	})
	assert(balanced["population"] == 20)
	assert(balanced["jobs"] == 50)
	assert(balanced["employed"] == 20)
	assert(is_equal_approx(balanced["unemployment_rate"], 0.0))
	assert(balanced["residential_demand"] == 100)
	assert(balanced["commercial_demand"] == 0)
	assert(balanced["income"] == 235)
	assert(balanced["zone_maintenance"] == 48)
	assert(balanced["road_maintenance"] == 3)
	assert(balanced["bridge_maintenance"] == 8)
	assert(balanced["tunnel_maintenance"] == 10)
	assert(balanced["expenses"] == 69)
	assert(balanced["net"] == 166)

	var homes_only := Economy.calculate({"0,0": 2, "1,0": 2, "2,0": 2})
	assert(homes_only["population"] == 60)
	assert(homes_only["jobs"] == 0)
	assert(homes_only["employed"] == 0)
	assert(is_equal_approx(homes_only["unemployment_rate"], 1.0))
	assert(homes_only["residential_demand"] == 0)
	assert(homes_only["commercial_demand"] == 100)

	var upgraded := Economy.calculate(
		{"0,0": 2, "1,0": 3, "2,0": 4},
		{"0,0": 1, "1,0": 2, "2,0": 3}
	)
	assert(upgraded["population"] == 20)
	assert(upgraded["jobs"] == 130)
	assert(upgraded["employed"] == 20)
	assert(upgraded["income"] == 525)
	assert(upgraded["zone_maintenance"] == 72)
	assert(upgraded["net"] == 453)

	var public_services := Economy.calculate({
		"0,0": 2,
		"1,0": 13,
		"2,0": 14,
		"3,0": 15,
		"4,0": 16
	})
	assert(public_services["counts"]["schools"] == 1)
	assert(public_services["counts"]["hospitals"] == 1)
	assert(public_services["counts"]["fire_stations"] == 1)
	assert(public_services["counts"]["police_stations"] == 1)
	assert(is_equal_approx(public_services["education_coverage"], 100.0))
	assert(is_equal_approx(public_services["health_coverage"], 100.0))
	assert(is_equal_approx(public_services["fire_coverage"], 100.0))
	assert(is_equal_approx(public_services["police_coverage"], 100.0))
	assert(public_services["zone_maintenance"] == 202)
	print("CityEconomy tests passed.")
	quit()
