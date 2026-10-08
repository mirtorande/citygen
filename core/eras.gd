class_name Eras
## Era table (data) + generic growth rules. Era-specific structural operators live
## in EraOps. Years are generic for a Mediterranean/European city and can be tuned.
## forces = additive bias on (mercantile, political, religious).
## capacity = target population scale, growth = logistic rate per century.

const P := preload("res://core/palette.gd")

## Street colours: dirt → paving (darker for lanes, light for main axes and pedestrian
## zones) → asphalt (dark for motorways, light for local roads).
const STREET_KINDS := {
	"path":       {width = 3.0,  color = P.EARTH * 4 + 3},
	"lane":       {width = 4.0,  color = P.ROAD * 4 + 1},
	"road":       {width = 6.0,  color = P.ROAD * 4 + 2},
	"cardo":      {width = 9.0,  color = P.ROAD * 4 + 3},
	"decumanus":  {width = 9.0,  color = P.ROAD * 4 + 3},
	"street":     {width = 8.0,  color = P.ROAD * 4 + 2},
	"rettifilo":  {width = 10.0, color = P.ROAD * 4 + 3},
	"quay":       {width = 8.0,  color = P.STONE * 4 + 2},
	"boulevard":  {width = 22.0, color = P.ASPHALT * 4 + 2},
	"avenue":     {width = 14.0, color = P.ASPHALT * 4 + 2},
	"local":      {width = 7.0,  color = P.ASPHALT * 4 + 3},
	"highway":    {width = 26.0, color = P.ASPHALT * 4 + 1},
	"pedestrian": {width = 6.0,  color = P.ROAD * 4 + 3},
	"rail":       {width = 8.0,  color = P.SLATE * 4 + 0},
	"tram":       {width = 3.0,  color = P.BRONZE},
	"palisade":   {width = 2.0,  color = P.TIMBER * 4 + 1},
	"wall":       {width = 4.0,  color = P.STONE * 4 + 1},
	"bastion":    {width = 12.0, color = P.BRICK * 4 + 1},
}

## Kinds that are barriers or infrastructure, never used as house frontage.
const NO_FRONTAGE := ["palisade", "wall", "bastion", "rail", "highway", "tram", "quay"]

const LIST := [
	{id = "village", name = "Ancient village", start = -1000, forces = [-0.2, -0.3, 0.1],
		capacity = 300.0, growth = 60.0, homes = {hut = 1.0}, style = "organic", lane = "path", max_floors = 1, lots = "relaxed",
		wiki = "eras/village.md"},
	{id = "stronghold", name = "Stronghold and sanctuary", start = -750, forces = [-0.1, 0.1, 0.2],
		capacity = 900.0, growth = 60.0, homes = {hut = 0.5, house = 0.5}, style = "organic", lane = "path", max_floors = 1, lots = "relaxed",
		wiki = "eras/stronghold.md"},
	{id = "polis", name = "Polis", start = -550, forces = [0.1, 0.1, 0.1],
		capacity = 4000.0, growth = 80.0, homes = {house = 1.0}, style = "organic", lane = "lane", max_floors = 2, lots = "relaxed",
		wiki = "eras/polis.md"},
	{id = "roman", name = "Roman colonia", start = -200, forces = [0.2, 0.3, 0.0],
		capacity = 20000.0, growth = 90.0, homes = {domus = 0.3, insula = 0.4, house = 0.3}, style = "grid", lane = "road", max_floors = 5, lots = "rect",
		wiki = "eras/roman.md"},
	{id = "late_antique", name = "Christian late antiquity", start = 300, forces = [-0.2, -0.1, 0.4],
		capacity = 5000.0, growth = 80.0, homes = {house = 1.0}, style = "organic", lane = "lane", max_floors = 3, lots = "relaxed",
		wiki = "eras/late_antique.md"},
	{id = "early_medieval", name = "Early middle ages", start = 550, forces = [-0.3, 0.1, 0.3],
		capacity = 2200.0, growth = 80.0, homes = {house = 0.7, hut = 0.3}, style = "organic", lane = "lane", max_floors = 2, lots = "relaxed",
		wiki = "eras/early_medieval.md"},
	{id = "communal", name = "Medieval commune", start = 1000, forces = [0.3, 0.2, 0.2],
		capacity = 30000.0, growth = 70.0, homes = {row_house = 0.85, house = 0.15}, style = "organic", lane = "lane", max_floors = 4, lots = "relaxed",
		wiki = "eras/communal.md"},
	{id = "renaissance", name = "Renaissance", start = 1420, forces = [0.2, 0.3, 0.0],
		capacity = 36000.0, growth = 50.0, homes = {row_house = 1.0}, style = "organic", lane = "lane", max_floors = 4, lots = "relaxed",
		wiki = "eras/renaissance.md"},
	{id = "baroque", name = "Baroque", start = 1600, forces = [0.1, 0.4, 0.3],
		capacity = 42000.0, growth = 40.0, homes = {row_house = 0.6, apartment = 0.4}, style = "organic", lane = "street", max_floors = 5, lots = "relaxed",
		wiki = "eras/baroque.md"},
	{id = "enlightenment", name = "Commercial expansion", start = 1720, forces = [0.4, 0.1, -0.1],
		capacity = 55000.0, growth = 60.0, homes = {apartment = 0.7, row_house = 0.3}, style = "grid", lane = "street", max_floors = 5, lots = "rect",
		wiki = "eras/enlightenment.md"},
	{id = "industrial", name = "Coketown (industrial city)", start = 1840, forces = [0.6, 0.0, -0.2],
		capacity = 110000.0, growth = 140.0, homes = {worker_row = 0.6, apartment = 0.4}, style = "grid", lane = "street", max_floors = 6, lots = "rect",
		wiki = "eras/industrial.md"},
	{id = "interwar", name = "Interwar: suburbia and sventramenti", start = 1915, forces = [0.2, 0.5, -0.2],
		capacity = 150000.0, growth = 90.0, homes = {apartment = 0.6, villino = 0.4}, style = "grid", lane = "street", max_floors = 6, lots = "rect",
		wiki = "eras/interwar.md"},
	{id = "postwar", name = "Postwar reconstruction and modernism", start = 1945, forces = [0.4, 0.3, -0.3],
		capacity = 220000.0, growth = 160.0, homes = {apartment = 0.5, slab_block = 0.2, detached = 0.3}, style = "suburban", lane = "local", max_floors = 11, lots = "rect",
		wiki = "eras/postwar.md"},
	{id = "postindustrial", name = "Deindustrialisation and sprawl", start = 1975, forces = [0.3, 0.0, -0.4],
		capacity = 225000.0, growth = 40.0, homes = {detached = 0.7, apartment = 0.3}, style = "suburban", lane = "local", max_floors = 8, lots = "rect",
		wiki = "eras/postindustrial.md"},
	{id = "contemporary", name = "Contemporary city", start = 2000, forces = [0.5, 0.1, -0.4],
		capacity = 230000.0, growth = 30.0, homes = {apartment = 0.5, detached = 0.4, residential_tower = 0.1}, style = "suburban", lane = "local", max_floors = 8, lots = "rect",
		wiki = "eras/contemporary.md"},
]


static func at(year: int) -> Dictionary:
	var found: Dictionary = LIST[0]
	for e in LIST:
		if e.start <= year:
			found = e
	return found


static func by_id(id: String) -> Dictionary:
	for e in LIST:
		if e.id == id:
			return e
	return {}


# --- dispatch to era-specific operators ------------------------------------------

static func enter(g: CityGenerator, id: String) -> void:
	g.ops.call("enter_" + id, g)


static func tick(g: CityGenerator, id: String) -> void:
	g.ops.call("tick_" + id, g)


static func events(g: CityGenerator, id: String) -> void:
	g.ops.events(g, id)


# --- generic housing growth ----------------------------------------------------------

static func pick_home_type(g: CityGenerator) -> String:
	var homes: Dictionary = g.era.homes
	var total := 0.0
	for k in homes:
		total += homes[k] * _home_bias(g, k)
	var r := g.rng.randf() * total
	for k in homes:
		r -= homes[k] * _home_bias(g, k)
		if r <= 0.0:
			return k
	return homes.keys()[0]


static func _home_bias(g: CityGenerator, type: String) -> float:
	match type:
		"insula", "apartment", "residential_tower":
			return 0.5 + g.forces.x
		"domus", "villino":
			return 0.5 + g.forces.y
	return 1.0


## City radius used to keep growth compact: grows with sqrt(population).
static func city_radius(g: CityGenerator) -> float:
	return 40.0 + 4.0 * sqrt(g.population)


static func build_home(g: CityGenerator, _id: String) -> bool:
	var walled := not g.walls.is_empty()
	# Reuse before expanding: rebuild on ruins anywhere, add floors inside the walls.
	if g.rng.randf() < 0.3:
		var b := g.random_active()
		if b != null and not b.landmark:
			var v := b.current(g.year)
			if v.type == "ruin" and b.size.x * b.size.y < 900.0:
				var t := pick_home_type(g)
				g.alter(b, t, "Rebuilt as %s on the ruins of an older building" % t.replace("_", " "))
				return true
			if walled and Typologies.is_housing(v.type) and v.floors < g.era.max_floors and g.inside_walls(b.center):
				var homes: Dictionary = g.era.homes
				if homes.has(v.type):
					g.alter(b, v.type, "Raised by one floor (densification inside the walls)", v.floors + 1)
				else:
					var t := pick_home_type(g)
					var tt := Typologies.get_type(t)
					if b.size.x >= tt.w[0] * 0.7 and b.size.x <= tt.w[1] * 1.5:
						g.alter(b, t, "Rebuilt as %s" % t.replace("_", " "), mini(v.floors + 1, g.era.max_floors))
					else:
						g.alter(b, v.type, "Raised by one floor (densification inside the walls)", v.floors + 1)
				return true
	if g.open_streets.is_empty():
		return false
	var sid: int = g.open_streets[g.rng.randi() % g.open_streets.size()]
	var s := g.model.streets[sid]
	if s.removed <= g.year:
		g.open_streets.erase(sid)
		return false
	var mid := (s.a + s.b) * 0.5
	var r := city_radius(g)
	var d := mid.distance_to(g.center)
	if g.rng.randf() > exp(-pow(d / r, 2.0)):
		return false
	if walled and not g.inside_walls(mid) and g.rng.randf() < 0.75:
		return false
	var type := pick_home_type(g)
	var setback := 0.5
	if type in ["detached", "villino"]:
		setback = 6.0
	elif type == "slab_block":
		setback = 15.0
	if g.lot_on(s, type, "Built for a growing population (%s)" % g.era.name, setback) != null:
		return true
	var fails: int = g.street_fails.get(sid, 0) + 1
	g.street_fails[sid] = fails
	if fails >= 20:
		g.open_streets.erase(sid)
	return false


# --- generic street growth -------------------------------------------------------------

static func grow_streets(g: CityGenerator, _id: String) -> void:
	match g.era.style:
		"grid":
			for i in 6:
				if _grow_grid(g):
					return
			_grow_organic(g)
		"suburban":
			if g.rng.randf() < 0.5:
				_grow_suburban(g)
			else:
				_grow_grid(g)
		_:
			for i in 6:
				if _grow_organic(g):
					return


static func _grow_organic(g: CityGenerator) -> bool:
	var s := g.random_street()
	if s == null or NO_FRONTAGE.has(s.kind):
		return false
	var dir := (s.b - s.a).normalized()
	var start := s.a.lerp(s.b, g.rng.randf_range(0.2, 0.8))
	if g.rng.randf() < 0.35:
		start = s.b
	else:
		dir = dir.orthogonal() * (-1.0 if g.rng.randf() < 0.5 else 1.0)
	dir = dir.rotated(g.rng.randf_range(-0.35, 0.35))
	var length := g.rng.randf_range(35.0, 80.0)
	var end := start + dir * length
	if end.distance_to(g.center) > city_radius(g) * 1.6:
		return false
	if g.near_street(end, 10.0) and g.rng.randf() < 0.7:
		return false
	return g.add_street(start, end, g.era.lane) != null


static func _grow_grid(g: CityGenerator) -> bool:
	var s := g.random_street()
	if s == null or NO_FRONTAGE.has(s.kind):
		return false
	var k := g.rng.randi() % 4
	var dir := g.grid_dir(k)
	var start := s.b if g.rng.randf() < 0.5 else s.a
	# snap to the planned grid lattice
	var rel := start - g.center
	var u := g.grid_dir(0)
	var v := g.grid_dir(1)
	var sp := g.grid_spacing
	var snapped := g.center + u * roundf(rel.dot(u) / sp) * sp + v * roundf(rel.dot(v) / sp) * sp
	if snapped.distance_to(start) > sp * 0.6:
		return false
	var end := snapped + dir * sp
	if end.distance_to(g.center) > city_radius(g) * 1.5:
		return false
	if g.near_street((snapped + end) * 0.5, 3.0):
		return false
	return g.add_street(snapped, end, g.era.lane) != null


static func _grow_suburban(g: CityGenerator) -> bool:
	var s := g.random_street(["avenue", "boulevard", "road", "street", "local"])
	if s == null:
		return false
	var start := s.a.lerp(s.b, g.rng.randf())
	var r := city_radius(g)
	if start.distance_to(g.center) < r * 0.45:
		return false
	var dir := (s.b - s.a).normalized().orthogonal() * (-1.0 if g.rng.randf() < 0.5 else 1.0)
	var bend := g.rng.randf_range(-0.5, 0.5)
	var p := start
	var built := 0
	for i in 4:
		var q := p + dir * g.rng.randf_range(50.0, 80.0)
		if g.add_street(p, q, g.era.lane) == null:
			break
		built += 1
		p = q
		dir = dir.rotated(bend)
	return built > 0
