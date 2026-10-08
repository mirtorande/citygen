class_name EraOpsAncient
extends EraOpsBase
## Operators from the first village to the early middle ages.


# --- village -------------------------------------------------------------------------

func enter_village(g: CityGenerator) -> void:
	var paths := g.rng.randi_range(4, 6)
	for i in paths:
		var dir := Vector2.from_angle(TAU * i / paths + g.rng.randf_range(-0.4, 0.4))
		var p := g.center
		for k in 3:
			var q := p + dir.rotated(g.rng.randf_range(-0.3, 0.3)) * g.rng.randf_range(50.0, 80.0)
			if g.add_street(p, q, "path") == null:
				break
			p = q
	var hall := place_near(g, "chief_hall", g.center, "Hall of the chief, by the meeting ground", true, "Chief's hall", 40.0)
	set_role(g, "hall", hall)
	var sacred := g.site.hill_pos if g.site.has_hill else g.center + Vector2(80, -60)
	var s := place_near(g, "sanctuary", sacred, "Open-air sanctuary on the high ground", true, "Sanctuary", 50.0)
	set_role(g, "sanctuary", s)
	g.model.log_event(g.year, true, "A village of huts is founded on the site")


func tick_village(g: CityGenerator) -> void:
	pass


# --- stronghold --------------------------------------------------------------------------

func enter_stronghold(g: CityGenerator) -> void:
	var c := g.site.hill_pos if g.site.has_hill else g.center
	var ring := circle_poly(g, c, 110.0 if g.site.has_hill else 170.0, 12, 0.12)
	g.build_walls(ring, "palisade", "Palisade")
	var keep := place_near(g, "chief_hall", c, "Hall of the lord inside the stronghold", true, "Lord's hall", 50.0)
	set_role(g, "keep", keep)
	if g.site.has_hill:
		g.add_street(g.center, g.site.hill_pos, "path", "Way to the stronghold")
	g.model.log_event(g.year, true, "A palisaded stronghold is raised%s" % (" on the hill" if g.site.has_hill else ""))


func tick_stronghold(g: CityGenerator) -> void:
	pass


# --- polis -----------------------------------------------------------------------------------

func enter_polis(g: CityGenerator) -> void:
	var acro := g.site.hill_pos if g.site.has_hill else g.center + Vector2(120, -120)
	var old := role_b(g, "sanctuary")
	if old != null and old.center.distance_to(acro) < 120.0:
		g.demolish(old, "Wooden sanctuary replaced by a stone temple")
	var temple := force_near(g, "temple", acro, "Temple on the acropolis, on the site of the old sanctuary", "Temple of Athena", 60.0)
	set_role(g, "acropolis", temple)
	var agora := force_near(g, "plaza", g.center, "Agora: the open civic square of the polis", "Agora", 40.0)
	set_role(g, "agora", agora)
	if agora != null:
		var off := Vector2(-sin(agora.angle), cos(agora.angle)) * (agora.size.y * 0.5 + 8.0)
		var stoa := force_near(g, "stoa", agora.center - off, "Stoa: colonnade framing the agora", "Stoa", 10.0, agora.angle)
		set_role(g, "stoa", stoa)
	if temple != null:
		g.add_street(g.center, temple.center + (g.center - temple.center).normalized() * 30.0, "road", "Sacred way")
	var walled := g.site.hill_pos.lerp(g.center, 0.5) if g.site.has_hill else g.center
	g.build_walls(circle_poly(g, walled, 360.0, 16, 0.08), "wall", "City walls")
	if g.forces.y > 0.6:
		g.era = g.era.duplicate()
		g.era.style = "grid"
		g.era.lots = "rect"
		g.model.log_event(g.year, false, "A Hippodamian grid is laid out for the new quarters")
	g.model.log_event(g.year, true, "The settlement becomes a polis: acropolis, agora and stone walls")


func tick_polis(g: CityGenerator) -> void:
	if g.rng.randf() < 0.04 * g.forces.z:
		var t := place_near(g, "temple", g.center, "Temple to a civic deity", true, "Temple", Eras.city_radius(g))
		if t != null:
			g.model.log_event(g.year, false, "A new temple is dedicated", PackedInt32Array([t.id]))


# --- roman ---------------------------------------------------------------------------------------
const ROMAN_HALF := Vector2(4, 3)   # grid blocks each side of the forum (x along decumanus)


func enter_roman(g: CityGenerator) -> void:
	var d0 := g.demolitions
	for role in ["agora", "stoa"]:
		var old := role_b(g, role)
		if old != null:
			g.demolish(old, "Greek %s cleared for the Roman forum and grid" % role)

	g.grid_spacing = 72.0
	var u := g.grid_dir(0)
	var v := g.grid_dir(1)
	var sp := g.grid_spacing
	var nx := int(ROMAN_HALF.x)
	var ny := int(ROMAN_HALF.y)
	# Grid streets, segment by segment, so later eras can erase single blocks.
	for j in range(-ny, ny + 1):
		for i in range(-nx, nx):
			var a := g.center + u * sp * i + v * sp * j
			var kind := "decumanus" if j == 0 else "road"
			g.add_street(a, a + u * sp, kind, "Decumanus maximus" if j == 0 else "", true)
	for i in range(-nx, nx + 1):
		for j in range(-ny, ny):
			var a := g.center + u * sp * i + v * sp * j
			var kind := "cardo" if i == 0 else "road"
			g.add_street(a, a + v * sp, kind, "Cardo maximus" if i == 0 else "", true)
	var corner := u * sp * (nx + 0.15) + v * sp * (ny + 0.15)
	var corner2 := u * sp * (nx + 0.15) - v * sp * (ny + 0.15)
	g.build_walls(PackedVector2Array([g.center - corner, g.center + corner2, g.center + corner, g.center - corner2]),
		"wall", "Roman walls")
	# Consular roads from the four gates.
	for k in 4:
		var d := g.grid_dir(k)
		var half := sp * (nx if k % 2 == 0 else ny)
		var p := g.center + d * half
		for n in 12:
			var q := p + d.rotated(g.rng.randf_range(-0.08, 0.08)) * 110.0
			if g.add_street(p, q, "road", ["Via Aurelia", "Via Flaminia", "Via Cassia", "Via Aemilia"][k]) == null:
				break
			p = q
	var fsize := Vector2(sp - 12.0, sp - 12.0)
	var forum := g.force_place("plaza", block_center(g, 0, 0), g.grid_angle, "Forum at the crossing of cardo and decumanus", fsize, 0, true, "Forum")
	set_role(g, "forum", forum)
	var cap := g.force_place("temple", block_center(g, 0, -1), g.grid_angle + PI * 0.5, "Capitolium dominating the forum", Vector2.ZERO, -1, true, "Capitolium")
	set_role(g, "capitolium", cap)
	set_role(g, "basilica_civil", g.force_place("basilica_civil", block_center(g, -1, 0), g.grid_angle + PI * 0.5,
		"Basilica: law courts and business beside the forum", Vector2(sp - 14, sp - 14), -1, true, "Basilica"))
	if g.forces.x > 0.35:
		set_role(g, "macellum", g.force_place("macellum", block_center(g, 0, 1), g.grid_angle,
			"Macellum: the closed, regulated food market", Vector2.ZERO, -1, true, "Macellum"))
	set_role(g, "thermae", g.force_place("thermae", block_center(g, -2, 1), g.grid_angle,
		"Public baths", Vector2(sp - 12, sp - 14), -1, true, "Thermae"))
	set_role(g, "theater", g.force_place("theater", block_center(g, 2, -2), g.grid_angle,
		"Theater", Vector2(sp - 12, sp - 20), -1, true, "Theater"))
	var amph_pos := g.center + u * sp * (nx + 1.4) + v * sp * (ny - 1)
	var amph := force_near(g, "amphitheater", amph_pos, "Amphitheater just outside the walls", "Amphitheater", 80.0)
	set_role(g, "amphitheater", amph)
	g.model.log_event(g.year, true, "Rome founds a colonia: cardo, decumanus, forum and a grid of insulae (%d older buildings cleared)" % (g.demolitions - d0))


func tick_roman(g: CityGenerator) -> void:
	if g.forces.x > 0.5 and g.rng.randf() < 0.2:
		for id in g.active_buildings():
			var b := g.model.buildings[id]
			if b.current(g.year).type == "domus" and g.inside_walls(b.center) and g.rng.randf() < 0.05:
				g.alter(b, "insula", "Domus rebuilt as a rented insula (land values rise)", g.rng.randi_range(3, 5))
	if g.rng.randf() < 0.03 * g.forces.z:
		place_near(g, "temple", g.center, "Temple dedicated to an imperial cult", true, "Temple", 250.0, g.grid_angle)


# --- late antique ------------------------------------------------------------------------------------

func enter_late_antique(g: CityGenerator) -> void:
	var converted := 0
	for id in g.active_buildings():
		var b := g.model.buildings[id]
		var v := b.current(g.year)
		match v.type:
			"temple":
				if g.rng.randf() < 0.4 + 0.4 * g.forces.z:
					var n := saint(g)
					g.alter(b, "church", "Pagan temple consecrated as the church of %s" % n)
					b.name = n
					converted += 1
					if not g.roles.has("b_main_church"):
						set_role(g, "main_church", b)
				else:
					g.ruin(b, "Temple closed by imperial edict, left to decay")
			"amphitheater", "theater":
				g.ruin(b, "Games and shows abandoned: %s left to decay" % v.type)
			"thermae":
				g.ruin(b, "Aqueduct no longer maintained: baths abandoned")
	# Funerary basilicas on martyrs' tombs outside the walls, along the roads.
	var count := 1 + int(g.forces.z * 2.0)
	for i in count:
		var s := g.random_street(["road"])
		if s == null:
			continue
		var p := (s.a + s.b) * 0.5
		if g.inside_walls(p):
			continue
		var n := saint(g)
		var b := place_near(g, "basilica", p, "Funerary basilica over the tomb of %s, outside the walls" % n, true, n, 60.0, (s.b - s.a).angle())
		if b != null:
			g.model.log_event(g.year, false, "Basilica of %s built over a martyr's tomb" % n, PackedInt32Array([b.id]))
	if not g.roles.has("b_main_church"):
		var n := saint(g)
		var c := place_near(g, "church", g.center, "Episcopal church near the forum", true, n, 160.0)
		set_role(g, "main_church", c)
	g.model.log_event(g.year, true, "Christianity: %d temples become churches; arenas, theaters and baths fall silent" % converted)


func tick_late_antique(g: CityGenerator) -> void:
	if g.rng.randf() < 0.05 * g.forces.z:
		var n := saint(g)
		var b := place_near(g, "church", g.center, "Church of %s" % n, true, n, Eras.city_radius(g))
		if b != null:
			g.model.log_event(g.year, false, "Church of %s built" % n, PackedInt32Array([b.id]))


# --- early middle ages ------------------------------------------------------------------------------------

func enter_early_medieval(g: CityGenerator) -> void:
	# The forum is built over: the square shrinks to a market by the church.
	var forum := role_b(g, "forum")
	if forum != null:
		g.demolish(forum, "Forum built over with houses; only a small market square survives")
		g.roles["p_forum"] = forum.center
		g.place("plaza", forum.center, forum.angle, "Market square, remnant of the forum", forum.size * 0.5, 0, true, "Piazza del Mercato")
	# Minor Roman streets fade where nobody lives along them.
	var faded := 0
	for id in g.active_streets.duplicate():
		var s := g.model.streets[id]
		if s.kind == "road" and g.inside_walls((s.a + s.b) * 0.5) and g.rng.randf() < 0.25:
			if g.buildings_near((s.a + s.b) * 0.5, 30.0).is_empty():
				g.remove_street(s)
				faded += 1
	# The amphitheater ring is occupied by houses (Lucca, Arles).
	var amph := role_b(g, "amphitheater")
	if amph != null:
		_reoccupy_amphitheater(g, amph)
	# Incastellamento: a castle on the hill, or a fortified tower in town.
	if g.site.has_hill:
		var c := force_near(g, "castle", g.site.hill_pos, "Castle raised on the ruins of the acropolis", "Castle", 60.0)
		set_role(g, "castle", c)
	else:
		set_role(g, "castle", place_near(g, "tower", g.center, "Fortified tower of the count", true, "Count's tower", 120.0))
	if g.forces.z > 0.3:
		var m := place_near(g, "monastery", g.center + Vector2(0, -1).rotated(g.rng.randf() * TAU) * 450.0,
			"Benedictine monastery in the countryside", true, "Abbey of " + saint(g), 150.0)
		if m != null:
			g.model.log_event(g.year, false, "A Benedictine abbey is founded outside the city", PackedInt32Array([m.id]))
	g.model.log_event(g.year, true, "Decline: %d Roman streets vanish under gardens and ruins; a castle rises" % faded)


func _reoccupy_amphitheater(g: CityGenerator, amph: CityModel.Building) -> void:
	var c := amph.center
	var ax := amph.size * 0.5
	var ang := amph.angle
	g.demolish(amph, "Amphitheater dismantled; houses built into its ring")
	var built := PackedInt32Array()
	var n := 34
	for i in n:
		var t := TAU * i / n
		var local := Vector2(cos(t) * (ax.x - 7.0), sin(t) * (ax.y - 7.0))
		var p := c + local.rotated(ang)
		var tangent := Vector2(-sin(t) * ax.x, cos(t) * ax.y).rotated(ang).angle()
		var b := g.place("row_house", p, tangent, "House built on the ring of the Roman amphitheater", Vector2(7, 12), 3)
		if b != null:
			built.append(b.id)
	var piazza := g.place("plaza", c, ang, "Oval piazza inside the former arena", ax * 1.1, 0, true, "Piazza dell'Anfiteatro")
	set_role(g, "arena_piazza", piazza)
	g.model.log_event(g.year, false, "Houses colonise the ring of the amphitheater", built)


func tick_early_medieval(g: CityGenerator) -> void:
	if g.rng.randf() < 0.03 * g.forces.z:
		var n := saint(g)
		place_near(g, "church", g.center, "Small parish church of %s" % n, true, n, Eras.city_radius(g))
