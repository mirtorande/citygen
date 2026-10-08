class_name CityGenerator
extends RefCounted
## Runs the city forward in fixed time steps from founding to the present.
## Each era (see Eras) contributes an on_enter operator (structural rewrite of the
## inherited city) and a per-step tick (landmarks, growth style). Everything is
## appended to CityModel with lifespans, so the viewer can scrub any year.

const STEP := 10
const BCELL := 24.0
const SCELL := 60.0
const CADASTRE_RADIUS := 700.0

var model: CityModel
var site: Site
var rng := RandomNumberGenerator.new()
var year: int
var era: Dictionary = {}
var era_id := ""
var base_forces := Vector3(0.5, 0.5, 0.5)   # mercantile, political, religious (user params)
var forces := Vector3(0.5, 0.5, 0.5)
var population := 60.0
var capacity := 0.0                            # residents housed by active buildings
var center := Vector2.ZERO                     # forum / main square
var walls: PackedVector2Array = PackedVector2Array()
var wall_ids: Array[int] = []                  # street ids of the current wall circuit
var roles := {}                                # role -> building id or street id (forum, cathedral...)
var grid_angle := 0.0
var grid_spacing := 70.0
var active_streets: Array[int] = []

var _bhash := {}
var ops := EraOps.new()
var _shash := {}
var _active := {}                              # building id -> index in _active_list while standing
var _active_list := PackedInt32Array()         # standing building ids (swap-remove)
var demolitions := 0                           # running count, ops diff it to report totals
var open_streets: Array[int] = []             # streets that still have room for new lots
var street_fails := {}                         # street id -> failed lot attempts this era
var _cursor := {}                              # street side -> next free frontage offset
var cadastre: Cadastre                         # relaxed quad grid for organic-era lots
var _frontage := {}                            # street side -> front-row cadastre quads


func generate(params: Dictionary) -> CityModel:
	model = CityModel.new()
	model.seed = params.seed
	model.params = params
	model.start_year = params.start_year
	model.end_year = params.end_year
	rng.seed = params.seed
	site = Site.new(params.seed, params.river, params.hill, params.coast)
	base_forces = Vector3(params.mercantile, params.political, params.religious)
	forces = base_forces
	center = _find_center()
	cadastre = Cadastre.new(params.seed, center, CADASTRE_RADIUS)
	grid_angle = rng.randf_range(-0.25, 0.25)
	year = params.start_year
	while year <= params.end_year:
		var e := Eras.at(year)
		if e.id != era_id:
			_enter_era(e)
		_step()
		year += STEP
	return model


# --- main loop ---------------------------------------------------------------

func _enter_era(e: Dictionary) -> void:
	era = e
	era_id = e.id
	model.log_event(year, true, "Era begins: %s" % e.name)
	Eras.enter(self, e.id)
	# New era, new typologies: every street may accept lots again.
	street_fails.clear()
	_cursor.clear()
	open_streets.clear()
	for id in active_streets:
		if not Eras.NO_FRONTAGE.has(model.streets[id].kind):
			open_streets.append(id)


func _step() -> void:
	var target: Vector3 = base_forces + Vector3(era.forces[0], era.forces[1], era.forces[2])
	forces = forces.lerp(target, 0.25) + Vector3(rng.randfn(0, 0.03), rng.randfn(0, 0.03), rng.randfn(0, 0.03))
	forces = forces.clamp(Vector3.ZERO, Vector3.ONE * 1.5)
	var cap: float = era.capacity * (0.6 + 0.6 * forces.x + 0.2 * forces.y)
	var growth: float = era.growth / 100.0 * STEP / 100.0   # era.growth = % per century
	population += growth * population * (1.0 - population / cap)
	population = maxf(population, 30.0)
	Eras.events(self, era_id)
	Eras.tick(self, era_id)
	_balance_housing()
	model.timeline.append({year = year, population = population, m = forces.x, p = forces.y, r = forces.z,
		era = era.name, era_id = era_id, capacity = capacity})


func _balance_housing() -> void:
	if capacity < population:
		var attempts := 0
		var failures := 0
		var budget := 800 + int((population - capacity) / 4.0)
		while capacity < population and attempts < budget:
			attempts += 1
			if not Eras.build_home(self, era_id):
				failures += 1
				if failures % 40 == 0:
					Eras.grow_streets(self, era_id)
		# Still short: open new streets proportional to the remaining deficit.
		var missing := population - capacity
		if missing > 0:
			for i in clampi(int(missing / 100.0), 2, 120):
				Eras.grow_streets(self, era_id)
	elif capacity > population * 1.5 and population > 0:
		var surplus := capacity - population * 1.3
		var housing := _active_housing()
		shuffle(housing)
		var abandoned := 0
		for id in housing:
			if surplus <= 0:
				break
			var b := model.buildings[id]
			surplus -= b.current(year).residents
			ruin(b, "Abandoned: population decline")
			abandoned += 1
		if abandoned >= 30:
			model.log_event(year, false, "%d dwellings abandoned as population falls" % abandoned)
	# ruins slowly disappear (quarried for spolia) or get rebuilt
	if rng.randf() < 0.5:
		for id in _active.keys():
			var b := model.buildings[id]
			var v := b.current(year)
			if v.type == "ruin" and not b.landmark and year - v.year > 60 and rng.randf() < 0.15:
				demolish(b, "Ruin quarried for spolia")


## Seeded Fisher-Yates: Array.shuffle() uses the global RNG and breaks determinism.
func shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _active_housing() -> Array:
	var out := []
	for id in _active.keys():
		var b := model.buildings[id]
		if not b.landmark and Typologies.is_housing(b.current(year).type):
			out.append(id)
	return out


func _find_center() -> Vector2:
	var best := Vector2.ZERO
	var best_score := INF
	for i in 80:
		var p := Vector2(rng.randf_range(-300, 300), rng.randf_range(-200, 250))
		if site.is_water(p):
			continue
		var score := site.slope(p) * 400.0 + p.length() * 0.05
		if site.has_river:
			score += absf(site.river_distance(p) - 130.0) * 0.1
		if score < best_score:
			best_score = score
			best = p
	return best


# --- queries -------------------------------------------------------------------

func active(b: CityModel.Building) -> bool:
	return _active.has(b.id)


func active_buildings() -> Array:
	return Array(_active_list)


func random_active() -> CityModel.Building:
	if _active_list.is_empty():
		return null
	return model.buildings[_active_list[rng.randi() % _active_list.size()]]


func buildings_in(rect_poly: PackedVector2Array) -> Array[CityModel.Building]:
	var out: Array[CityModel.Building] = []
	var aabb := _poly_aabb(rect_poly)
	var seen := {}
	for c in _cells(aabb, BCELL):
		if not _bhash.has(c):
			continue
		for id in _bhash[c]:
			if seen.has(id) or not _active.has(id):
				continue
			seen[id] = true
			var b := model.buildings[id]
			for f in b.footprints():
				if not Geometry2D.intersect_polygons(rect_poly, f).is_empty():
					out.append(b)
					break
	return out


func buildings_near(p: Vector2, r: float) -> Array[CityModel.Building]:
	return buildings_in(_rect_poly(p, Vector2(r * 2, r * 2), 0.0))


func streets_hit(poly: PackedVector2Array, margin := 0.0) -> bool:
	var aabb := _poly_aabb(poly).grow(margin + 20.0)
	var seen := {}
	for c in _cells(aabb, SCELL):
		if not _shash.has(c):
			continue
		for id in _shash[c]:
			if seen.has(id):
				continue
			seen[id] = true
			var s := model.streets[id]
			if s.removed <= year:
				continue
			if not Geometry2D.intersect_polygons(poly, _segment_poly(s.a, s.b, s.width * 0.5 + margin)).is_empty():
				return true
	return false


func near_street(p: Vector2, dist: float) -> bool:
	return streets_hit(_rect_poly(p, Vector2(1, 1), 0.0), dist)


func land_ok(poly: PackedVector2Array, max_slope := 0.25) -> bool:
	for p in poly:
		if not site.in_bounds(p) or site.is_water(p):
			return false
	var c := _poly_center(poly)
	return not site.is_water(c) and site.slope(c) <= max_slope


func inside_walls(p: Vector2) -> bool:
	return walls.size() >= 3 and Geometry2D.is_point_in_polygon(p, walls)


# --- building operations ---------------------------------------------------------

## Tries to place a building; returns null if the lot is not free.
func place(type: String, c: Vector2, angle: float, note: String, size := Vector2.ZERO,
		floors := -1, landmark := false, name := "") -> CityModel.Building:
	var t := Typologies.get_type(type)
	if size == Vector2.ZERO:
		size = Vector2(rng.randf_range(t.w[0], t.w[1]), rng.randf_range(t.d[0], t.d[1]))
	var poly := _rect_poly(c, size, angle)
	var inner := _rect_poly(c, size - Vector2(0.6, 0.6), angle)
	if not land_ok(poly, 0.35 if landmark else 0.25):
		return null
	if not buildings_in(inner).is_empty() or streets_hit(inner):
		return null
	return _create(type, c, size, angle, note, floors, landmark, name)

## Places a building on an explicit quad footprint (a cadastre lot, [0]->[1] = front).
func place_poly(type: String, poly: PackedVector2Array, note: String, floors := -1) -> CityModel.Building:
	var shrunk := Geometry2D.offset_polygon(poly, -0.3)
	if shrunk.is_empty():
		return null
	var inner: PackedVector2Array = shrunk[0]
	if not land_ok(poly) or not buildings_in(inner).is_empty() or streets_hit(inner):
		return null
	var angle := (poly[1] - poly[0]).angle()
	var frame := _local_frame(poly, angle)
	return _create(type, frame[0], frame[1], angle, note, floors, false, "", poly)


## Landmark made of merged cadastre cells (palazzo with cortile, convent with cloister).
## Clears ordinary buildings on the cells; fails on streets, water or other landmarks.
func place_parts(type: String, parts: Array[PackedVector2Array], angle: float, note: String,
		name: String) -> CityModel.Building:
	var victims := {}
	var all := PackedVector2Array()
	for part in parts:
		var shrunk := Geometry2D.offset_polygon(part, -0.3)
		if shrunk.is_empty() or not land_ok(part, 0.35) or streets_hit(shrunk[0]):
			return null
		for v in buildings_in(shrunk[0]):
			if v.landmark and v.current(year).type != "ruin":
				return null
			victims[v.id] = v
		all.append_array(part)
	var label := name if name != "" else type.replace("_", " ")
	for v in victims.values():
		demolish(v, "Demolished to make room for %s" % label)
	var frame := _local_frame(all, angle)
	var b := _create(type, frame[0], frame[1], angle, note % victims.size() if note.contains("%d") else note,
		-1, true, name, PackedVector2Array(), parts)
	return b


## [centre, size] of the points' bounding box in the frame rotated by `angle`.
func _local_frame(pts: PackedVector2Array, angle: float) -> Array:
	var c := _poly_center(pts)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in pts:
		var l := (p - c).rotated(-angle)
		lo = lo.min(l)
		hi = hi.max(l)
	return [c + ((lo + hi) * 0.5).rotated(angle), hi - lo]


## Places a building, demolishing whatever stands in the way (but never streets).
func force_place(type: String, c: Vector2, angle: float, note: String, size := Vector2.ZERO,
		floors := -1, landmark := true, name := "") -> CityModel.Building:
	var t := Typologies.get_type(type)
	if size == Vector2.ZERO:
		size = Vector2(rng.randf_range(t.w[0], t.w[1]), rng.randf_range(t.d[0], t.d[1]))
	var poly := _rect_poly(c, size, angle)
	if not land_ok(poly, 0.45):
		return null
	if streets_hit(_rect_poly(c, size - Vector2(0.6, 0.6), angle)):
		return null
	var victims := buildings_in(_rect_poly(c, size - Vector2(0.6, 0.6), angle))
	for v in victims:
		if v.landmark and roles.values().has(v.id):
			return null
	var label := name if name != "" else type.replace("_", " ")
	for v in victims:
		demolish(v, "Demolished to make room for %s" % label)
	var b := _create(type, c, size, angle, note, floors, landmark, name)
	if victims.size() > 0:
		model.log_event(year, false, "%d buildings demolished for %s" % [victims.size(), label], PackedInt32Array([b.id]))
	return b


func _create(type: String, c: Vector2, size: Vector2, angle: float, note: String, floors: int,
		landmark: bool, name: String, poly := PackedVector2Array(),
		parts: Array[PackedVector2Array] = []) -> CityModel.Building:
	var b := model.add_building(c, size, angle, year)
	b.poly = poly
	b.parts = parts
	b.landmark = landmark
	b.name = name
	_set_version(b, type, note, floors)
	_active[b.id] = _active_list.size()
	_active_list.append(b.id)
	for cell in _cells(_poly_aabb(b.corners()), BCELL):
		if not _bhash.has(cell):
			_bhash[cell] = []
		_bhash[cell].append(b.id)
	return b


## New version of an existing building: change of use, height or materials.
func alter(b: CityModel.Building, type: String, note: String, floors := -1, wall := -1, roof_color := -1) -> void:
	var old := b.current(year)
	if old != null:
		capacity -= old.residents
		if old.year == year:
			b.versions.erase(old)
	_set_version(b, type, note, floors, wall, roof_color)


func ruin(b: CityModel.Building, note: String) -> void:
	var v := b.current(year)
	var floors := maxi(1, v.floors / 2) if v.floors > 0 else 0
	# weathered: the same material at its darkest shade, overgrown top
	alter(b, "ruin", note, floors, Palette.index(Palette.family_of(v.wall), 0), Palette.index(Palette.EARTH, 1))


func demolish(b: CityModel.Building, note: String) -> void:
	if not _active.has(b.id):
		return
	demolitions += 1
	var v := b.current(year)
	if v != null:
		capacity -= v.residents
	b.removed = year
	model.add_version(b, year, era_id, "demolished", 0, Palette.index(Palette.EARTH, 2), Palette.index(Palette.EARTH, 2), CityModel.Roof.FLAT, note)
	var pos: int = _active[b.id]
	var last := _active_list[_active_list.size() - 1]
	_active_list[pos] = last
	_active[last] = pos
	_active_list.remove_at(_active_list.size() - 1)
	_active.erase(b.id)
	for k in roles.keys():
		if roles[k] is int and roles[k] == b.id and k.begins_with("b_"):
			roles.erase(k)


func _set_version(b: CityModel.Building, type: String, note: String, floors := -1, wall := -1, roof_color := -1) -> void:
	var t := Typologies.get_type(type)
	if floors < 0:
		floors = rng.randi_range(t.f[0], t.f[1])
	if wall < 0:
		wall = _vary_wall(b, t)
	if roof_color < 0:
		roof_color = _vary_roof(b, t)
	var v := model.add_version(b, year, era_id, type, floors, wall, roof_color, t.shape, note)
	if t.m2 > 0.0:
		v.residents = b.area() * maxi(floors, 1) / t.m2
		capacity += v.residents


## Varying typologies shift the typology shade by ±1 (plaster houses sometimes turn
## ochre): rows of different facades that keep the material's character. A building
## keeps its colours across versions of the same material family (a converted temple
## stays marble).
func _vary_wall(b: CityModel.Building, t: Dictionary) -> int:
	var fam := Palette.family_of(t.wall)
	var prev := _last_version(b)
	if prev != null and (Palette.family_of(prev.wall) == fam or
			(fam == Palette.PLASTER and Palette.family_of(prev.wall) == Palette.OCHRE)):
		return prev.wall
	if not Typologies.varies(t):
		return t.wall
	if fam == Palette.PLASTER and rng.randf() < 0.3:
		return Palette.index(Palette.OCHRE, rng.randi() % Palette.SHADES)
	return Palette.index(fam, t.wall % Palette.SHADES + rng.randi_range(-1, 1))


func _vary_roof(b: CityModel.Building, t: Dictionary) -> int:
	var prev := _last_version(b)
	if prev != null and Palette.family_of(prev.roof_color) == Palette.family_of(t.roof):
		return prev.roof_color
	if not Typologies.varies(t):
		return t.roof
	return Palette.index(Palette.family_of(t.roof), t.roof % Palette.SHADES + rng.randi_range(-1, 1))


## Previous version (the new one is appended after this is called; alter() has already
## dropped a same-year version).
func _last_version(b: CityModel.Building) -> CityModel.Version:
	return null if b.versions.is_empty() else b.versions[-1]


## Fills both sides of a street with lots of the given typology.
func frontage(s: CityModel.Street, type: String, note: String, spacing_jitter := 1.0, setback := 0.5) -> int:
	var t := Typologies.get_type(type)
	var dir := (s.b - s.a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var length := s.a.distance_to(s.b)
	var count := 0
	for side in [-1.0, 1.0]:
		var x := 4.0
		while x < length - 4.0:
			var w := rng.randf_range(t.w[0], t.w[1])
			var d := rng.randf_range(t.d[0], t.d[1])
			var c: Vector2 = s.a + dir * (x + w * 0.5) + nrm * side * (s.width * 0.5 + setback + d * 0.5)
			if place(type, c, dir.angle(), note, Vector2(w, d)) != null:
				count += 1
			x += w + rng.randf_range(0.0, 2.0) * spacing_jitter
	return count


## One lot along a street. Urban types (small setback) fill each side contiguously from a
## per-side cursor, producing continuous rows with gardens behind; suburban types land at
## a random point. Returns the building or null.
func lot_on(s: CityModel.Street, type: String, note: String, setback := 0.5) -> CityModel.Building:
	var t := Typologies.get_type(type)
	if setback < 2.0 and t.w[1] <= 10 and era.get("lots", "rect") == "relaxed" and cadastre.covers((s.a + s.b) * 0.5):
		return _relaxed_lot(s, type, note)
	var dir := (s.b - s.a).normalized()
	var nrm := Vector2(-dir.y, dir.x)
	var w := rng.randf_range(t.w[0], t.w[1])
	var d := rng.randf_range(t.d[0], t.d[1])
	var length := s.a.distance_to(s.b)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var along := rng.randf_range(w * 0.5, maxf(w * 0.5, length - w * 0.5))
	var key := s.id * 2 + (1 if side > 0 else 0)
	if setback < 2.0:
		var cur: float = _cursor.get(key, rng.randf_range(0.0, 5.0))
		if cur + w > length:
			key ^= 1
			side = -side
			cur = _cursor.get(key, rng.randf_range(0.0, 5.0))
			if cur + w > length:
				return null
		along = cur + w * 0.5
		_cursor[key] = cur + 3.0          # on failure, skip past the obstacle
	var c := s.a + dir * along + nrm * side * (s.width * 0.5 + setback + d * 0.5)
	var b := place(type, c, dir.angle(), note, Vector2(w, d))
	if b != null and setback < 2.0:
		_cursor[key] = along + w * 0.5 + 0.1
	return b


## Lot made of relaxed-grid cells in the first row along one side of the street.
## Tries a few front cells; cells that can never form a lot here are pruned, so a
## street saturates only when its whole frontage is built or unusable.
func _relaxed_lot(s: CityModel.Street, type: String, note: String) -> CityModel.Building:
	var t := Typologies.get_type(type)
	var depth := clampi(roundi((t.d[0] + t.d[1]) * 0.5 / (Cadastre.TRI * 0.5)), 1, 3)
	for attempt in 6:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var key := s.id * 2 + (1 if side > 0 else 0)
		if not _frontage.has(key):
			_frontage[key] = cadastre.frontage_quads(s.a, s.b, s.width * 0.5, side)
		var cands: PackedInt32Array = _frontage[key]
		if cands.is_empty():
			continue
		var i := rng.randi() % cands.size()
		var poly := cadastre.lot(cands[i], s.a, s.b, s.width * 0.5, side, depth)
		if poly.is_empty():
			cands.remove_at(i)
			_frontage[key] = cands
			continue
		var b := place_poly(type, poly, note)
		if b != null:
			return b
	return null


# --- streets --------------------------------------------------------------------

## demolish_blocking: clear buildings in the way (fails if a role landmark blocks).
## allow_water: may cross the river (bridges, quays); never the sea.
## spare_landmarks: walls run past landmarks instead of failing (churches built into walls).
func add_street(a: Vector2, b: Vector2, kind: String, name := "", demolish_blocking := false,
		allow_water := false, spare_landmarks := false) -> CityModel.Street:
	var info: Dictionary = Eras.STREET_KINDS[kind]
	var poly := _segment_poly(a, b, info.width * 0.5)
	var n := int(a.distance_to(b) / 10.0) + 1
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if not site.in_bounds(p, 5.0) or site.is_sea(p, info.width * 0.5):
			return null
		if not allow_water and site.is_water(p):
			return null
	var blockers := buildings_in(poly)
	if not blockers.is_empty():
		if not demolish_blocking:
			return null
		for v in blockers:
			if roles.values().has(v.id) and not spare_landmarks:
				return null
		for v in blockers:
			if not (spare_landmarks and v.landmark):
				demolish(v, "Demolished to open %s" % (name if name != "" else kind))
	var s := model.add_street(a, b, info.width, kind, info.color, year, name)
	active_streets.append(s.id)
	if not Eras.NO_FRONTAGE.has(kind):
		open_streets.append(s.id)
	for cell in _cells(_poly_aabb(poly).grow(4.0), SCELL):
		if not _shash.has(cell):
			_shash[cell] = []
		_shash[cell].append(s.id)
	return s


func remove_street(s: CityModel.Street) -> void:
	if s.removed <= year:
		return
	s.removed = year
	active_streets.erase(s.id)


## Replaces a street with an identical one of a different kind (e.g. repaving).
func repave(s: CityModel.Street, kind: String) -> CityModel.Street:
	remove_street(s)
	var info: Dictionary = Eras.STREET_KINDS[kind]
	var n := model.add_street(s.a, s.b, s.width, kind, info.color, year, s.name)
	active_streets.append(n.id)
	if not Eras.NO_FRONTAGE.has(kind):
		open_streets.append(n.id)
	for cell in _cells(_poly_aabb(_segment_poly(n.a, n.b, n.width * 0.5)).grow(4.0), SCELL):
		if not _shash.has(cell):
			_shash[cell] = []
		_shash[cell].append(n.id)
	return n


## Lines the four sides of a square with buildings of one typology, facing inward.
func place_like_ring(sq: CityModel.Building, type: String, note: String) -> int:
	var t := Typologies.get_type(type)
	var count := 0
	for k in 4:
		var dir := Vector2.from_angle(sq.angle + k * PI * 0.5)
		var half := sq.size.x * 0.5 if k % 2 == 0 else sq.size.y * 0.5
		var span := sq.size.y if k % 2 == 0 else sq.size.x
		var d := rng.randf_range(t.d[0], t.d[1])
		var c := sq.center + dir * (half + 9.0 + d * 0.5)
		if place(type, c, dir.angle() + PI * 0.5, note, Vector2(span, d), -1, false) != null:
			count += 1
	return count


func random_street(kinds := []) -> CityModel.Street:
	if active_streets.is_empty():
		return null
	for i in 12:
		var s := model.streets[active_streets[rng.randi() % active_streets.size()]]
		if kinds.is_empty() or kinds.has(s.kind):
			return s
	return null


## Builds a wall circuit (polygon) with gates where streets cross; replaces the old one.
func build_walls(poly: PackedVector2Array, kind: String, name: String) -> void:
	for id in wall_ids:
		remove_street(model.streets[id])
	wall_ids.clear()
	walls = poly
	for i in poly.size():
		var a := poly[i]
		var b := poly[(i + 1) % poly.size()]
		var s := add_street(a, b, kind, name, true, true, true)
		if s != null:
			wall_ids.append(s.id)


func remove_walls(note: String) -> Array[CityModel.Street]:
	var removed: Array[CityModel.Street] = []
	for id in wall_ids:
		var s := model.streets[id]
		remove_street(s)
		removed.append(s)
	wall_ids.clear()
	walls = PackedVector2Array()
	model.log_event(year, true, note)
	return removed


# --- geometry helpers --------------------------------------------------------------

func _rect_poly(c: Vector2, size: Vector2, angle: float) -> PackedVector2Array:
	var ax := Vector2(cos(angle), sin(angle)) * size.x * 0.5
	var ay := Vector2(-sin(angle), cos(angle)) * size.y * 0.5
	return PackedVector2Array([c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay])


func rect_poly(c: Vector2, size: Vector2, angle: float) -> PackedVector2Array:
	return _rect_poly(c, size, angle)


func _segment_poly(a: Vector2, b: Vector2, half: float) -> PackedVector2Array:
	var d := (b - a).normalized()
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	var n := Vector2(-d.y, d.x) * half
	return PackedVector2Array([a - n, b - n, b + n, a + n])


func _poly_aabb(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


func _poly_center(poly: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in poly:
		c += p
	return c / poly.size()


func _cells(r: Rect2, cell: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in range(floori(r.position.x / cell), floori(r.end.x / cell) + 1):
		for y in range(floori(r.position.y / cell), floori(r.end.y / cell) + 1):
			out.append(Vector2i(x, y))
	return out


## Unit vector of the planned grid, rotated by k * 90°.
func grid_dir(k := 0) -> Vector2:
	return Vector2.from_angle(grid_angle + k * PI * 0.5)
