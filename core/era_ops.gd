class_name EraOps
extends EraOpsAncient
## Operators from the medieval commune to the contemporary city.

var _last_walls := -100000


func free_of_landmarks(g: CityGenerator, poly: PackedVector2Array) -> bool:
	for b in g.buildings_in(poly):
		if b.landmark and b.current(g.year).type != "ruin":
			return false
	return true


## Replaces houses along a street with a large building (palazzo, church...).
func merge_lots(g: CityGenerator, type: String, note: String, name: String) -> CityModel.Building:
	for attempt in 10:
		var s := g.random_street(["lane", "road", "street", "rettifilo", "cardo", "decumanus"])
		if s == null:
			continue
		var mid := s.a.lerp(s.b, g.rng.randf_range(0.3, 0.7))
		if not g.inside_walls(mid):
			continue
		var t := Typologies.get_type(type)
		var size := Vector2(g.rng.randf_range(t.w[0], t.w[1]), g.rng.randf_range(t.d[0], t.d[1]))
		var dir := (s.b - s.a).normalized()
		var side := -1.0 if g.rng.randf() < 0.5 else 1.0
		var c := mid + dir.orthogonal() * side * (s.width * 0.5 + 0.5 + size.y * 0.5)
		var poly := g.rect_poly(c, size, dir.angle())
		if not free_of_landmarks(g, poly):
			continue
		var victims := g.buildings_in(poly).size()
		var b := g.force_place(type, c, dir.angle(), note % victims if note.contains("%d") else note, size, -1, true, name)
		if b != null:
			return b
	return null


## Landmark on a block of merged cadastre cells along a street inside the walls (organic
## eras only). Sizes in metres. `edge`: only in the outer part of the walled town.
## Returns [building, forecourt square or null], or [] when no clean block was found.
func merge_cells(g: CityGenerator, type: String, note: String, name: String, width: float, depth: float,
		courtyard: bool, forecourt := 0.0, forecourt_note := "", edge := false) -> Array:
	if g.era.get("lots", "rect") != "relaxed" or g.walls.size() < 3:
		return []
	var wall_r := 0.0
	for w in g.walls:
		wall_r += w.distance_to(g.center) / g.walls.size()
	for attempt in 24:
		var s := g.random_street(["lane", "road", "street", "rettifilo", "cardo", "decumanus"])
		if s == null:
			continue
		var mid := (s.a + s.b) * 0.5
		var length := s.a.distance_to(s.b)
		if length < width * 0.9 or not g.inside_walls(mid) or not g.cadastre.covers(mid):
			continue
		if edge and mid.distance_to(g.center) < wall_r * 0.6:
			continue
		var side := -1.0 if g.rng.randf() < 0.5 else 1.0
		var start := g.rng.randf_range(0.0, maxf(0.0, length - width))
		var res := g.cadastre.patch(start, s.a, s.b, s.width * 0.5, side, width, depth + forecourt,
			courtyard, forecourt)
		if res.is_empty():
			continue
		var angle := (s.b - s.a).angle()
		var b := g.place_parts(type, res.parts, angle, note, name)
		if b == null:
			continue
		var court: CityModel.Building = null
		if not res.forecourt.is_empty():
			court = g.place_parts("plaza", res.forecourt, angle, forecourt_note, "Piazza " + name)
		return [b, court]
	return []


## Palazzo with a cortile on merged cells; rectangular merge where there is no cadastre.
func build_palazzo(g: CityGenerator, note: String, name: String) -> CityModel.Building:
	var made := merge_cells(g, "palazzo", note + " (cortile, built over %d houses)", name,
		g.rng.randf_range(20.0, 28.0), g.rng.randf_range(20.0, 26.0), true)
	if not made.is_empty():
		return made[0]
	return merge_lots(g, "palazzo", note + " (%d medieval houses merged)", name)



func _bridge(g: CityGenerator, name: String) -> void:
	if not g.site.has_river:
		return
	for i in 10:
		var x := g.center.x + g.rng.randf_range(-150.0, 150.0)
		var ry := g.site.river_y_at(x)
		var a := Vector2(x, ry - 45.0)
		var b := Vector2(x, ry + 45.0)
		if g.add_street(a, b, "road", name, true, true) != null:
			g.roles["p_bridge_area"] = Vector2(x, ry)
			g.add_street(b, b + Vector2(0, 80), "road", "", false)
			g.model.log_event(g.year, false, "%s spans the river" % name)
			return


# --- medieval commune -----------------------------------------------------------------------

func enter_communal(g: CityGenerator) -> void:
	var mc := role_b(g, "main_church")
	var p := mc.center if mc != null else g.center + g.grid_dir(1) * 140.0
	if mc != null:
		g.demolish(mc, "Early church pulled down: the cathedral rises on its site")
	var n := saint(g)
	var cat := force_near(g, "cathedral", p, "Romanesque cathedral on the site of the early episcopal church", "Duomo di " + n, 70.0)
	set_role(g, "cathedral", cat)
	if cat != null:
		var fwd := Vector2(-sin(cat.angle), cos(cat.angle))
		g.force_place("plaza", cat.center + fwd * (cat.size.y * 0.5 + 24.0), cat.angle, "Piazza del Duomo before the facade",
			Vector2(cat.size.x + 12.0, 42.0), 0, true, "Piazza del Duomo")
		g.place("tower", cat.center + Vector2(cos(cat.angle), sin(cat.angle)) * (cat.size.x * 0.5 + 8.0), cat.angle,
			"Bell tower of the cathedral", Vector2(9, 9), 12, true, "Campanile")
	var hall_p: Vector2 = g.roles.get("p_forum", g.center)
	var hall := force_near(g, "town_hall", hall_p + g.grid_dir(0) * 50.0, "Palazzo del Comune: seat of the free commune", "Palazzo del Popolo", 90.0)
	set_role(g, "town_hall", hall)
	if hall != null:
		g.force_place("plaza", hall.center + Vector2(-sin(hall.angle), cos(hall.angle)) * (hall.size.y * 0.5 + 26.0), hall.angle,
			"Piazza della Signoria: civic square of the commune", Vector2(56, 46), 0, true, "Piazza della Signoria")
	_bridge(g, "Ponte Vecchio")
	g.roles["poly_core"] = hull_walls(g, 40.0)
	g.build_walls(hull_walls(g, 90.0), "wall", "Communal walls")
	_last_walls = g.year
	g.model.log_event(g.year, true, "The free commune: cathedral, Palazzo del Popolo and a new circuit of walls")


func tick_communal(g: CityGenerator) -> void:
	var f := g.forces
	if g.rng.randf() < 0.05 * f.z:
		var n := saint(g)
		var b := place_near(g, "church", g.center, "Parish church of %s" % n, true, n, Eras.city_radius(g))
		if b != null:
			g.model.log_event(g.year, false, "Church of %s consecrated" % n, PackedInt32Array([b.id]))
	if g.rng.randf() < 0.08 * f.z and g.walls.size() > 2:
		var order: String = ["Franciscan", "Dominican", "Augustinian", "Servite"][g.rng.randi() % 4]
		var n := saint(g)
		var made := merge_cells(g, "convent", "%s convent around a cloister, at the edge of town (%%d houses cleared)" % order,
			n, g.rng.randf_range(28.0, 34.0), 28.0, true, 14.0, "Preaching square in front of the %s convent" % order, true)
		if not made.is_empty():
			g.model.log_event(g.year, false, "The %s friars found the convent of %s, with its cloister and preaching square" % [order, n],
				PackedInt32Array([made[0].id]))
		else:
			var w := g.walls[g.rng.randi() % g.walls.size()]
			var b := place_near(g, "convent", w.lerp(g.center, 0.15), "%s convent at the edge of town, preaching to the poor" % order, true, n, 80.0)
			if b != null:
				g.place("plaza", b.center + (g.center - b.center).normalized() * (b.size.y * 0.5 + 25.0), b.angle,
					"Preaching square in front of the %s convent" % order, Vector2(40, 40), 0, true, "Piazza " + n)
				g.model.log_event(g.year, false, "The %s friars found the convent of %s" % [order, n], PackedInt32Array([b.id]))
	if g.rng.randf() < 0.06 * f.x:
		var guild: String = GUILDS[g.rng.randi() % GUILDS.size()]
		var b := place_near(g, "guild_hall", g.center, "Hall of the %s guild" % guild, true, "Arte: " + guild, 220.0)
		if b != null:
			g.model.log_event(g.year, false, "The %s guild builds its hall" % guild, PackedInt32Array([b.id]))
	if g.rng.randf() < 0.025 * f.x:
		place_near(g, "loggia", g.center, "Merchants' loggia for open-air trading", true, "Loggia dei Mercanti", 160.0)
	if g.rng.randf() < 0.12 * f.y:
		var s := g.random_street(["lane", "road", "cardo", "decumanus"])
		if s != null and g.inside_walls((s.a + s.b) * 0.5):
			var b := g.lot_on(s, "tower_house", "Tower house of the %s, a feuding magnate family" % family(g))
			if b != null:
				b.landmark = true
	# New circuit when the borghi outside the gates have grown too much.
	if g.year - _last_walls > 120 and g.rng.randf() < 0.08:
		g.build_walls(hull_walls(g, 70.0), "wall", "Communal walls")
		_last_walls = g.year
		g.model.log_event(g.year, true, "A new, larger circuit of walls encloses the borghi")


# --- renaissance --------------------------------------------------------------------------------

func enter_renaissance(g: CityGenerator) -> void:
	var d0 := g.demolitions
	var from: Vector2 = g.center
	var cat := role_b(g, "cathedral")
	if cat != null:
		from = cat.center + Vector2(-sin(cat.angle), cos(cat.angle)) * (cat.size.y * 0.5 + 45.0)
	var opened: CityModel.Street = null
	var order: Array = range(g.walls.size())
	g.shuffle(order)
	for i in order:
		opened = g.add_street(from, g.walls[i].lerp(from, 0.05), "rettifilo", "Via Nuova", true)
		if opened != null:
			break
	if opened != null:
		var regular := 0
		for b in g.buildings_in(g._segment_poly(opened.a, opened.b, opened.width * 0.5 + 14.0)):
			if not b.landmark and Typologies.is_housing(b.current(g.year).type):
				g.alter(b, b.current(g.year).type, "Facade regularised: equal cornice height along Via Nuova", 3)
				regular += 1
		g.model.log_event(g.year, true, "Via Nuova is cut straight through the medieval fabric: %d buildings demolished, %d facades regularised" % [g.demolitions - d0, regular])
	var sq := force_near(g, "plaza", g.center + g.grid_dir(1) * 200.0, "Regular Renaissance square with loggias", "Piazza Santissima Annunziata", 120.0)
	if sq != null:
		g.place("loggia", sq.center + Vector2(-sin(sq.angle), cos(sq.angle)) * (sq.size.y * 0.5 + 7.0), sq.angle,
			"Arcaded loggia (spedale) framing the square", Vector2(sq.size.x, 11), 2, true, "Loggia degli Innocenti")
	if g.forces.y > 0.55 and g.walls.size() > 2:
		var star := PackedVector2Array()
		for i in g.walls.size():
			var a := g.walls[i]
			var b := g.walls[(i + 1) % g.walls.size()]
			star.append(a)
			var mid := (a + b) * 0.5
			star.append(mid + (mid - g.center).normalized() * 35.0)
		g.build_walls(star, "bastion", "Bastioned walls")
		g.model.log_event(g.year, true, "Modern bastions (trace italienne) replace the medieval walls against artillery")


func tick_renaissance(g: CityGenerator) -> void:
	if g.rng.randf() < 0.3 * (g.forces.x + g.forces.y) * 0.5:
		var fam := family(g)
		var b := build_palazzo(g, "Palazzo %s" % fam, "Palazzo " + fam)
		if b != null:
			g.model.log_event(g.year, false, "The %s build their palazzo" % fam, PackedInt32Array([b.id]))


# --- baroque ---------------------------------------------------------------------------------------

func enter_baroque(g: CityGenerator) -> void:
	var d0 := g.demolitions
	if g.walls.size() > 2:
		var gate := g.walls[g.rng.randi() % g.walls.size()]
		var inward := (g.center - gate).normalized()
		var sq_p := gate + inward * 45.0
		var sq := g.force_place("plaza", sq_p, inward.angle(), "Piazza at the main gate, entrance to the trident", Vector2(70, 60), 0, true, "Piazza del Popolo")
		if sq != null:
			var made := 0
			for a in [-0.38, 0.0, 0.38]:
				var dir := inward.rotated(a)
				var length := gate.distance_to(g.center) * 0.75
				var n: String = ["Via di Ripetta", "Via del Corso", "Via del Babuino"][made]
				if g.add_street(sq_p + dir * 35.0, sq_p + dir * length, "rettifilo", n, true) != null:
					made += 1
			g.model.log_event(g.year, true, "A trident of %d straight streets radiates from the main gate (%d buildings demolished)" % [made, g.demolitions - d0])
	var r := Eras.city_radius(g)
	var pal := place_near(g, "grand_palace", g.center + g.grid_dir(2) * r * 0.8, "Princely palace with formal garden at the edge of town", true, "Reggia", 250.0)
	if pal != null:
		var back := Vector2(-sin(pal.angle), cos(pal.angle))
		g.place("garden", pal.center - back * (pal.size.y * 0.5 + 45.0), pal.angle, "Formal parterre garden of the palace", Vector2(pal.size.x, 80), 0, true, "Giardino della Reggia")
		g.model.log_event(g.year, true, "The prince builds a grand palace and garden", PackedInt32Array([pal.id]))
	var street := g.random_street(["rettifilo", "decumanus", "cardo"])
	if street != null:
		var shops := 0
		for b in g.buildings_in(g._segment_poly(street.a, street.b, street.width * 0.5 + 14.0)):
			if not b.landmark and Typologies.is_housing(b.current(g.year).type):
				g.alter(b, "shop_row", "Ground floor turned into shops along the high street")
				shops += 1
		g.model.log_event(g.year, false, "%s becomes the shopping street (%d shopfronts)" % [street.name if street.name != "" else "The main street", shops])


func tick_baroque(g: CityGenerator) -> void:
	if g.rng.randf() < 0.08 * g.forces.z:
		var n := saint(g)
		var b := merge_lots(g, "baroque_church", "Domed Baroque church of %s (%%d houses cleared)" % n, n)
		if b != null:
			g.model.log_event(g.year, false, "The domed church of %s is built" % n, PackedInt32Array([b.id]))
	if g.rng.randf() < 0.15 * g.forces.y:
		var fam := family(g)
		build_palazzo(g, "Baroque Palazzo %s" % fam, "Palazzo " + fam)


# --- commercial expansion ----------------------------------------------------------------------------

func enter_enlightenment(g: CityGenerator) -> void:
	g.grid_spacing = 90.0
	var quays := 0
	if g.site.has_river:
		for side in [-1.0, 1.0]:
			var x := g.center.x - 450.0
			while x < g.center.x + 450.0:
				var off: float = side * (Site.RIVER_WIDTH * 0.5 + 6.0)
				var a := Vector2(x, g.site.river_y_at(x) + off)
				var b := Vector2(x + 50.0, g.site.river_y_at(x + 50.0) + off)
				var s := g.add_street(a, b, "quay", "Lungarno", true, true)
				if s != null:
					quays += 1
					g.lot_on(s, "warehouse", "Warehouse on the new quay", 2.0)
				x += 50.0
	if g.site.has_coast:
		var x := g.center.x - 300.0
		while x < g.center.x + 300.0:
			var a := Vector2(x, g.site.coast_line(x) - 10.0)
			var b := Vector2(x + 50.0, g.site.coast_line(x + 50.0) - 10.0)
			var s := g.add_street(a, b, "quay", "Molo", true, true)
			if s != null:
				quays += 1
				g.lot_on(s, "warehouse", "Harbour warehouse", 2.0)
			x += 50.0
	if quays > 0:
		g.model.log_event(g.year, true, "Stone quays and warehouses line the waterfront (%d segments)" % quays)
	var h := place_near(g, "hospital", g.center, "Ospedale Maggiore: the enlightened hospital", true, "Ospedale Maggiore", Eras.city_radius(g))
	if h != null:
		g.model.log_event(g.year, false, "The great hospital is built", PackedInt32Array([h.id]))
	var park := place_near(g, "park", g.center + g.grid_dir(3) * Eras.city_radius(g), "Public promenade garden outside the walls", true, "Passeggio pubblico", 200.0)
	if park != null:
		g.model.log_event(g.year, false, "A public promenade garden opens outside the walls")
	g.model.log_event(g.year, false, "Speculative grid quarters are laid out beyond the gates")


func tick_enlightenment(g: CityGenerator) -> void:
	if g.rng.randf() < 0.06 * g.forces.x:
		var s := g.random_street(["quay", "road", "street"])
		if s != null:
			g.lot_on(s, "warehouse", "Merchant warehouse", 2.0)


# --- industrial (Coketown) ------------------------------------------------------------------------------

func enter_industrial(g: CityGenerator) -> void:
	if not g.walls.is_empty():
		var old := g.remove_walls("The walls are demolished; a ring of boulevards takes their place")
		var core: PackedVector2Array = g.roles.get("poly_core", PackedVector2Array())
		for s in old:
			g.add_street(s.a, s.b, "boulevard", "Viali di circonvallazione", true, true)
		g.roles["poly_core"] = core
	# Railway on the side away from the river, bridging it if needed.
	var u := g.grid_dir(0).rotated(0.15)
	var nrm := u.orthogonal()
	if nrm.y > 0:
		nrm = -nrm
	var origin := g.center + nrm * (Eras.city_radius(g) * 0.85 + 120.0)
	var segs := 0
	for i in range(-17, 17):
		var a := origin + u * i * 100.0
		if g.add_street(a, a + u * 100.0, "rail", "Railway", true, true) != null:
			segs += 1
	g.roles["p_station"] = origin
	var st := force_near(g, "station", origin + (g.center - origin).normalized() * 30.0, "Railway station", "Stazione Centrale", 40.0, u.angle())
	set_role(g, "station", st)
	if st != null:
		var to := (g.center - st.center)
		var a := st.center + to.normalized() * (st.size.y * 0.5 + 8.0)
		for f in [0.75, 0.55, 0.4]:
			if g.add_street(a, st.center + to * f, "avenue", "Viale della Stazione", true) != null:
				break
	g.roles["p_factory_district"] = origin + u * 400.0
	g.model.log_event(g.year, true, "The railway arrives (%d segments) with a station at the edge of town" % segs)
	# Risanamento of the old market quarter.
	if g.roles.has("p_forum") and (g.forces.y > 0.4 or g.forces.x > 0.5):
		var p: Vector2 = g.roles["p_forum"]
		var victims := housing_in_radius(g, p, 60.0)
		for b in g.buildings_near(p, 60.0):
			if not b.landmark and b.center.distance_to(p) < 60.0:
				g.demolish(b, "Razed in the risanamento of the old market quarter")
		var sq := g.place("plaza", p, g.grid_angle, "Piazza della Repubblica, on the site of the forum and the old market", Vector2(80, 70), 0, true, "Piazza della Repubblica")
		if sq != null:
			g.place_like_ring(sq, "department_store", "Arcaded block of the risanamento")
		g.model.log_event(g.year, true, "Risanamento: the old market over the Roman forum is razed (%d houses) for a modern square" % victims.size(), ids_of(victims))


func tick_industrial(g: CityGenerator) -> void:
	if g.rng.randf() < 0.5 * g.forces.x:
		var near: Vector2 = g.roles.get("p_factory_district", g.center)
		if g.site.has_river and g.rng.randf() < 0.4:
			var x := g.center.x + g.rng.randf_range(-900.0, 900.0)
			near = Vector2(x, g.site.river_y_at(x) + (60.0 if g.rng.randf() < 0.5 else -60.0))
		var b := place_near(g, "factory", near, "Factory: %s" % ["textile mill", "foundry", "brickworks", "tannery", "engineering works"][g.rng.randi() % 5], true, "", 260.0)
		if b != null and g.rng.randf() < 0.2:
			g.model.log_event(g.year, false, "A new factory opens", PackedInt32Array([b.id]))


# --- interwar ---------------------------------------------------------------------------------------------

func enter_interwar(g: CityGenerator) -> void:
	var d0 := g.demolitions
	var paved := 0
	for id in g.active_streets.duplicate():
		var s := g.model.streets[id]
		if s.kind in ["road", "street"] and not _in_core(g, (s.a + s.b) * 0.5):
			g.repave(s, "local")
			paved += 1
	g.model.log_event(g.year, false, "%d streets outside the old core are asphalted for motor traffic" % paved)
	if g.forces.y > 0.5:
		var target: Vector2 = g.roles.get("p_station", g.center + g.grid_dir(0) * 600.0)
		var from: Vector2 = g.roles.get("p_forum", g.center)
		var s := g.add_street(from + (target - from).normalized() * 60.0, from.lerp(target, 0.6), "avenue", "Via dell'Impero", true)
		if s != null:
			g.model.log_event(g.year, true, "Sventramento: Via dell'Impero is bulldozed through the old quarters (%d buildings demolished)" % (g.demolitions - d0))


func tick_interwar(g: CityGenerator) -> void:
	if g.rng.randf() < 0.05 * g.forces.y:
		var b := place_near(g, "ministry", g.center, "Rationalist public building (post office, ministry, Casa del Fascio)", true, "Palazzo delle Poste", Eras.city_radius(g))
		if b != null:
			g.model.log_event(g.year, false, "A monumental rationalist public building is completed", PackedInt32Array([b.id]))


# --- postwar -----------------------------------------------------------------------------------------------

func enter_postwar(g: CityGenerator) -> void:
	var rebuilt := 0
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var v := b.current(g.year)
		if v.type == "ruin" and v.note.contains("bombing"):
			if b.landmark:
				g.alter(b, b.versions[b.versions.size() - 2].type, "Restored after war damage")
			else:
				g.alter(b, "apartment", "Rebuilt as a modern apartment block after the bombing")
			rebuilt += 1
	g.model.log_event(g.year, true, "Reconstruction: %d bombed buildings rebuilt" % rebuilt)
	var rr := minf(Site.HALF - 150.0, Eras.city_radius(g) * 1.05 + 300.0)
	g.roles["ring_r"] = rr
	var ring := circle_poly(g, g.center, rr, 28, 0.03)
	var made := 0
	for i in ring.size():
		if g.add_street(ring[i], ring[(i + 1) % ring.size()], "highway", "Tangenziale", true, true) != null:
			made += 1
	g.model.log_event(g.year, true, "A ring road (tangenziale) circles the city (%d segments)" % made)


func tick_postwar(g: CityGenerator) -> void:
	if g.rng.randf() < 0.3:
		var rr: float = g.roles.get("ring_r", 1000.0)
		var p := g.center + Vector2.from_angle(g.rng.randf() * TAU) * rr * g.rng.randf_range(0.55, 0.95)
		var built := PackedInt32Array()
		var spine := g.add_street(p - Vector2(0, 110), p + Vector2(0, 110), "local", "Quartiere INA-Casa")
		if spine == null:
			return
		for row in range(-3, 4):
			for side in [-1.0, 1.0]:
				var b := g.place("slab_block", p + Vector2(side * 42.0, row * 32.0), 0.0,
					"Social housing slab, oriented for sunlight", Vector2(56, 13), -1, false)
				if b != null:
					built.append(b.id)
		if built.size() > 2:
			g.model.log_event(g.year, false, "Social housing estate: %d slab blocks in open green space" % built.size(), built)


# --- postindustrial ---------------------------------------------------------------------------------------------

func enter_postindustrial(g: CityGenerator) -> void:
	var closed := PackedInt32Array()
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		if b.current(g.year).type == "factory" and g.rng.randf() < 0.8:
			g.ruin(b, "Factory closed: brownfield site")
			closed.append(b.id)
	g.model.log_event(g.year, true, "Deindustrialisation: %d factories close" % closed.size(), closed)
	var ped := 0
	for id in g.active_streets.duplicate():
		var s := g.model.streets[id]
		if s.kind in ["lane", "road", "street", "cardo", "decumanus", "rettifilo"] and _in_core(g, (s.a + s.b) * 0.5):
			g.repave(s, "pedestrian")
			ped += 1
	if ped > 0:
		g.model.log_event(g.year, true, "The historic centre becomes a limited traffic zone: %d streets pedestrianised" % ped)
	var rr: float = g.roles.get("ring_r", 1000.0)
	var m := place_near(g, "mall", g.center + Vector2.from_angle(g.rng.randf() * TAU) * (rr + 80.0), "Shopping mall by the ring road", true, "Centro Commerciale", 200.0, 0.0)
	if m != null:
		g.model.log_event(g.year, false, "A shopping mall opens by the ring road", PackedInt32Array([m.id]))


func tick_postindustrial(g: CityGenerator) -> void:
	if g.rng.randf() < 0.06:
		var rr: float = g.roles.get("ring_r", 1000.0)
		place_near(g, "logistics_shed", g.center + Vector2.from_angle(g.rng.randf() * TAU) * (rr + 120.0), "Logistics warehouse by the motorway", true, "", 150.0, 0.0)


# --- contemporary ---------------------------------------------------------------------------------------------------

func enter_contemporary(g: CityGenerator) -> void:
	var regen := 0
	var brown: Array[CityModel.Building] = []
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var v := b.current(g.year)
		if v.type == "ruin" and v.note.begins_with("Factory closed"):
			brown.append(b)
	for b in brown:
		match g.rng.randi() % 3:
			0: g.alter(b, "museum", "Former factory converted into a museum / cultural centre")
			1: g.alter(b, "loft", "Former factory converted into lofts")
			2: g.alter(b, "park", "Brownfield cleared and turned into a park", 0)
		regen += 1
	g.model.log_event(g.year, true, "Urban regeneration: %d brownfields become museums, lofts and parks" % regen)
	var hub: Vector2 = g.roles.get("p_station", g.center + Vector2(600, 0))
	var towers := PackedInt32Array()
	for i in int(3 + 6 * g.forces.x):
		var t := "office_tower" if g.rng.randf() < 0.6 else "residential_tower"
		var b := place_near(g, t, hub, "Tower of the new business district", true, "", 260.0, g.grid_angle)
		if b != null:
			towers.append(b.id)
	if towers.size() > 0:
		g.model.log_event(g.year, true, "A business district of %d towers rises near the station" % towers.size(), towers)
	var st := role_b(g, "station")
	if st != null:
		var to: Vector2 = g.roles.get("p_forum", g.center)
		if g.add_street(st.center.lerp(to, 0.08), st.center.lerp(to, 0.85), "tram", "Tramvia", false, true) != null:
			g.model.log_event(g.year, false, "A tram line links the station to the centre")


func tick_contemporary(g: CityGenerator) -> void:
	var lets := PackedInt32Array()
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var v := b.current(g.year)
		if not b.landmark and Typologies.is_housing(v.type) and _in_core(g, b.center) and g.rng.randf() < 0.03:
			g.alter(b, "holiday_let", "Converted into short-term tourist rentals", v.floors)
			lets.append(b.id)
	if lets.size() > 10:
		g.model.log_event(g.year, false, "Tourism: %d homes in the historic centre become short-term rentals" % lets.size(), lets)


func _in_core(g: CityGenerator, p: Vector2) -> bool:
	var core: PackedVector2Array = g.roles.get("poly_core", PackedVector2Array())
	return core.size() >= 3 and Geometry2D.is_point_in_polygon(p, core)
