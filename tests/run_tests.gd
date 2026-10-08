extends SceneTree
## Headless checks: godot --headless --path citygen -s res://tests/run_tests.gd

var failures := 0


func _init() -> void:
	var params := CityParams.defaults()
	var t0 := Time.get_ticks_msec()
	var model := CityGenerator.new().generate(params)
	print("generated in %d ms: %d buildings, %d streets, %d events" % [
		Time.get_ticks_msec() - t0, model.buildings.size(), model.streets.size(), model.events.size()])
	_test_determinism(params, model)
	_test_lifespans(model)
	_test_every_era_entered(model)
	_test_palimpsest(model)
	_test_cadastre()
	_test_coastal_city()
	if failures == 0:
		print("PASS: all city generator tests")
		quit(0)
	else:
		push_error("FAIL: %d assertion(s)" % failures)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _test_coastal_city() -> void:
	# No street, wall, railway or ring road may stand in the sea; the river may be bridged.
	var params := CityParams.defaults()
	params.seed = 777
	params.coast = true
	var gen := CityGenerator.new()
	var model := gen.generate(params)
	var wet := 0
	for s in model.streets:
		for i in 11:
			if gen.site.is_sea(s.a.lerp(s.b, i / 10.0), s.width * 0.5 - 0.01):
				wet += 1
				break
	_check(wet == 0, "%d streets stand in the sea" % wet)
	# Palazzi and convents on merged cadastre cells: cells never overlap one another.
	var merged := 0
	for b in model.buildings:
		if b.parts.size() < 2:
			continue
		merged += 1
		for i in b.parts.size():
			for j in range(i + 1, b.parts.size()):
				var overlap := Geometry2D.intersect_polygons(
					Geometry2D.offset_polygon(b.parts[i], -0.2)[0], Geometry2D.offset_polygon(b.parts[j], -0.2)[0])
				_check(overlap.is_empty(), "Building %d: merged cells %d and %d overlap" % [b.id, i, j])
	_check(merged > 0, "Some landmarks are built on merged cadastre cells")


func _test_cadastre() -> void:
	# Relaxation must never fold a cell: every cell stays a convex, counter-clockwise quad
	# of plausible lot size, on several seeds.
	for seed in [1, 1234, 98765]:
		var c := Cadastre.new(seed, Vector2(37, -12), 400.0)
		var folded := 0
		var tiny := 0
		for q in c.quad_count():
			var p := c.quad_points(q)
			var area := 0.0
			for i in 4:
				area += p[i].cross(p[(i + 1) % 4])
			area *= 0.5
			if not Cadastre._convex(p) or area <= 0.0:
				folded += 1
			elif area < 10.0:
				tiny += 1
		_check(c.quad_count() > 1000, "Cadastre (seed %d) has cells" % seed)
		_check(folded == 0, "Cadastre (seed %d): %d folded or clockwise cells" % [seed, folded])
		_check(tiny == 0, "Cadastre (seed %d): %d cells under 10 m2" % [seed, tiny])


func _test_determinism(params: Dictionary, model: CityModel) -> void:
	var again := CityGenerator.new().generate(params)
	_check(again.buildings.size() == model.buildings.size(), "Same seed yields the same number of buildings")
	var same := true
	for i in mini(again.buildings.size(), model.buildings.size()):
		if again.buildings[i].center != model.buildings[i].center or again.buildings[i].removed != model.buildings[i].removed:
			same = false
			break
	_check(same, "Same seed yields identical building positions and lifespans")


func _test_lifespans(model: CityModel) -> void:
	for b in model.buildings:
		_check(b.removed > b.built, "Building %d is removed after it is built" % b.id)
		_check(not b.versions.is_empty() and b.versions[0].year == b.built, "Building %d has a first version at construction" % b.id)
		for i in range(1, b.versions.size()):
			_check(b.versions[i].year >= b.versions[i - 1].year, "Building %d versions are chronological" % b.id)
	for s in model.streets:
		_check(s.removed > s.built, "Street %d is removed after it is built" % s.id)


func _test_every_era_entered(model: CityModel) -> void:
	var seen := {}
	for t in model.timeline:
		seen[t.era_id] = true
	for e in Eras.LIST:
		_check(seen.has(e.id), "Era %s is simulated" % e.id)


func _test_palimpsest(model: CityModel) -> void:
	# Something built in antiquity must still stand (possibly transformed) today.
	var survivors := 0
	var transformed := 0
	for b in model.buildings:
		if b.built < 500 and b.removed == CityModel.FOREVER:
			survivors += 1
		if b.versions.size() >= 3:
			transformed += 1
	print("ancient survivors: %d, buildings with >=3 versions: %d" % [survivors, transformed])
	_check(survivors > 0, "Some ancient buildings survive into the present")
	_check(transformed > 0, "Some buildings carry a multi-layer history")
	var last := model.sample_at(model.end_year)
	print("final population: %d" % int(last.population))
	_check(last.population > 50000, "The contemporary city is a large town")
