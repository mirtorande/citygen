class_name EraOpsBase
extends RefCounted
## Shared helpers for era operators + random/scheduled historical events.

const SAINTS := ["San Pietro", "San Paolo", "Santa Maria", "San Giovanni", "San Lorenzo", "Sant'Andrea",
	"San Michele", "Santo Stefano", "San Martino", "Santa Croce", "San Marco", "Santa Lucia", "San Francesco",
	"San Domenico", "Sant'Agostino", "San Frediano", "Santa Chiara", "San Salvatore", "San Zeno", "Santa Reparata"]
const FAMILIES := ["Medici", "Strozzi", "Pitti", "Rucellai", "Guinigi", "Bardi", "Peruzzi", "Pazzi", "Spinola",
	"Doria", "Visconti", "Gonzaga", "Este", "Farnese", "Orsini", "Colonna", "Barberini", "Chigi", "Borghese", "Sforza"]
const GUILDS := ["Wool", "Silk", "Bankers", "Judges and notaries", "Physicians and apothecaries", "Furriers",
	"Butchers", "Smiths", "Shoemakers", "Masons", "Bakers", "Innkeepers"]

var _used_saints := {}
var _bombed := false
var _plague_1348 := false
var _plague_1630 := false


func saint(g: CityGenerator) -> String:
	for i in 30:
		var s: String = SAINTS[g.rng.randi() % SAINTS.size()]
		if not _used_saints.has(s):
			_used_saints[s] = true
			return s
	return SAINTS[g.rng.randi() % SAINTS.size()]


func family(g: CityGenerator) -> String:
	return FAMILIES[g.rng.randi() % FAMILIES.size()]


func role_b(g: CityGenerator, role: String) -> CityModel.Building:
	if not g.roles.has("b_" + role):
		return null
	var b := g.model.buildings[g.roles["b_" + role]]
	return b if g.active(b) else null


func set_role(g: CityGenerator, role: String, b: CityModel.Building) -> void:
	if b != null:
		g.roles["b_" + role] = b.id


func block_center(g: CityGenerator, i: int, j: int) -> Vector2:
	return g.center + g.grid_dir(0) * g.grid_spacing * (i + 0.5) + g.grid_dir(1) * g.grid_spacing * (j + 0.5)


func circle_poly(g: CityGenerator, c: Vector2, r: float, n: int, jitter := 0.1) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2.from_angle(a) * r * (1.0 + g.rng.randf_range(-jitter, jitter)))
	return out


## Wall circuit hugging the built-up area: for each angular sector around the centre,
## the farthest building (within the city radius) plus a margin, then smoothed.
func hull_walls(g: CityGenerator, margin: float, sectors := 20) -> PackedVector2Array:
	var reach := PackedFloat32Array()
	reach.resize(sectors)
	reach.fill(120.0)
	var limit := Eras.city_radius(g) * 1.1
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var d := b.center - g.center
		var dist := d.length()
		if dist > limit:
			continue
		var k := int(fposmod(d.angle(), TAU) / TAU * sectors) % sectors
		reach[k] = maxf(reach[k], dist)
	var out := PackedVector2Array()
	for k in sectors:
		var r := (reach[(k + sectors - 1) % sectors] + 2.0 * reach[k] + reach[(k + 1) % sectors]) * 0.25
		r = maxf(r, reach[k]) + margin
		out.append(g.center + Vector2.from_angle((k + 0.5) * TAU / sectors) * r)
	return out


## Tries `place` around p within radius; aligned to the grid unless angle given.
func place_near(g: CityGenerator, type: String, p: Vector2, note: String, landmark := true, name := "",
		radius := 120.0, angle := INF) -> CityModel.Building:
	for i in 60:
		var q := p + Vector2.from_angle(g.rng.randf() * TAU) * radius * sqrt(float(i) / 60.0)
		var a := angle if angle != INF else g.grid_angle + (PI * 0.5 if g.rng.randf() < 0.5 else 0.0)
		var b := g.place(type, q, a, note, Vector2.ZERO, -1, landmark, name)
		if b != null:
			return b
	return null


func force_near(g: CityGenerator, type: String, p: Vector2, note: String, name := "", radius := 60.0,
		angle := INF) -> CityModel.Building:
	for i in 30:
		var q := p + Vector2.from_angle(g.rng.randf() * TAU) * radius * sqrt(float(i) / 30.0)
		var a := angle if angle != INF else g.grid_angle
		var b := g.force_place(type, q, a, note, Vector2.ZERO, -1, true, name)
		if b != null:
			return b
	return null


func housing_in_radius(g: CityGenerator, p: Vector2, r: float) -> Array[CityModel.Building]:
	var out: Array[CityModel.Building] = []
	for b in g.buildings_near(p, r):
		if not b.landmark and b.center.distance_to(p) <= r and Typologies.is_housing(b.current(g.year).type):
			out.append(b)
	return out


func ids_of(list: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for b in list:
		out.append(b.id)
	return out


# --- events --------------------------------------------------------------------------

func events(g: CityGenerator, id: String) -> void:
	var y := g.year
	if not _plague_1348 and y >= 1348 and y < 1400:
		_plague_1348 = true
		g.population *= 0.6
		g.model.log_event(y, true, "Black Death: the city loses about 40% of its people")
	if not _plague_1630 and y >= 1630 and y < 1660:
		_plague_1630 = true
		g.population *= 0.75
		g.model.log_event(y, true, "Plague of 1630: a quarter of the population dies")
	if not _bombed and y >= 1940 and y < 1950:
		_bombed = true
		_bombing(g)
	var preindustrial := ["communal", "renaissance", "baroque", "enlightenment", "early_medieval", "late_antique"]
	if id in preindustrial and g.rng.randf() < 0.04:
		_fire(g)
	if g.site.has_river and y < 1950 and g.rng.randf() < 0.025:
		_flood(g)
	if g.rng.randf() < 0.005:
		_earthquake(g)
	if id in ["late_antique", "early_medieval"] and g.rng.randf() < 0.05:
		_sack(g)


func _fire(g: CityGenerator) -> void:
	var ids := g.active_buildings()
	if ids.is_empty():
		return
	var origin := g.model.buildings[ids[g.rng.randi() % ids.size()]]
	var hit := housing_in_radius(g, origin.center, g.rng.randf_range(20.0, 60.0))
	if hit.size() < 3:
		return
	for b in hit:
		g.ruin(b, "Burnt in a fire")
	g.model.log_event(g.year, hit.size() > 25, "%s fire destroys %d houses" % [
		"Great" if hit.size() > 25 else "A", hit.size()], ids_of(hit))


func _flood(g: CityGenerator) -> void:
	var hit: Array[CityModel.Building] = []
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		if b.landmark or not Typologies.is_housing(b.current(g.year).type):
			continue
		if absf(b.center.y - g.site.river_y_at(b.center.x)) < 60.0 and g.site.height(b.center) < 4.0 and g.rng.randf() < 0.5:
			hit.append(b)
	if hit.size() < 2:
		return
	for b in hit:
		g.ruin(b, "Ruined by a river flood")
	g.model.log_event(g.year, hit.size() > 30, "River flood ruins %d houses near the banks" % hit.size(), ids_of(hit))


func _earthquake(g: CityGenerator) -> void:
	var hit: Array[CityModel.Building] = []
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var v := b.current(g.year)
		if v.type in ["ruin", "plaza", "garden", "park"]:
			continue
		var p := 0.25 if v.floors >= 5 and g.year < 1950 else 0.06
		if g.rng.randf() < p:
			hit.append(b)
	for b in hit:
		g.ruin(b, "Collapsed in an earthquake")
	g.model.log_event(g.year, true, "Earthquake: %d buildings collapse" % hit.size(), ids_of(hit))


func _sack(g: CityGenerator) -> void:
	var hit: Array[CityModel.Building] = []
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		if b.landmark or not Typologies.is_housing(b.current(g.year).type):
			continue
		if (not g.inside_walls(b.center) and g.rng.randf() < 0.7) or g.rng.randf() < 0.08:
			hit.append(b)
	if hit.is_empty():
		return
	for b in hit:
		g.ruin(b, "Burnt during a sack")
	g.population *= 0.8
	var who: String = ["Goths", "Vandals", "Lombards", "Byzantines", "Saracens", "Magyars"][g.rng.randi() % 6]
	g.model.log_event(g.year, true, "The city is sacked by the %s: %d houses burnt" % [who, hit.size()], ids_of(hit))


func _bombing(g: CityGenerator) -> void:
	var targets: Array[Vector2] = []
	for role in ["station", "bridge_area", "factory_district"]:
		if g.roles.has("p_" + role):
			targets.append(g.roles["p_" + role])
	for i in 3:
		var ids := g.active_buildings()
		if not ids.is_empty():
			targets.append(g.model.buildings[ids[g.rng.randi() % ids.size()]].center)
	var hit: Array[CityModel.Building] = []
	for t in targets:
		for b in g.buildings_near(t, 70.0):
			if b.center.distance_to(t) < 70.0 and g.rng.randf() < 0.6 and not hit.has(b) and b.current(g.year).type != "ruin":
				hit.append(b)
	for b in hit:
		g.ruin(b, "Destroyed by aerial bombing")
	g.population *= 0.92
	g.model.log_event(g.year, true, "Aerial bombing hits the station, bridges and factories: %d buildings destroyed" % hit.size(), ids_of(hit))
