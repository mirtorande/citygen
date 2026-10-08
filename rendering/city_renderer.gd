class_name CityRenderer
extends Node3D
## Builds the whole history as three meshes (terrain, streets, buildings). Every
## vertex carries its lifespan in CUSTOM0; the shader hides what is not standing in
## the selected year, so scrubbing the timeline only changes one uniform.
## Vertices also carry a palette index and a 16×16 pattern layer (UV2) with pattern
## coordinates (UV): see Patterns and city.gdshader.

const FLOOR_H := 3.2
const CELL := 20.0
const WALL_HEIGHT := {"palisade": 3.0, "wall": 9.0, "bastion": 7.0}
## Metres covered by one 16×16 pattern tile.
const TILE := {Patterns.Surf.WALL: FLOOR_H, Patterns.Surf.PLAIN: FLOOR_H, Patterns.Surf.ROOF: 2.4,
	Patterns.Surf.GROUND: 4.0}
const TERRAIN_TILE := 10.0
## Era colours for the "construction era" views: 15 eras, distinct families.
const ERA_PALETTE := [
	Palette.TIMBER * 4 + 3, Palette.EARTH * 4 + 1, Palette.MARBLE, Palette.BRICK * 4 + 2,
	Palette.GOLD, Palette.SLATE * 4 + 3, Palette.TERRACOTTA * 4 + 2, Palette.PLASTER * 4 + 3,
	Palette.OCHRE * 4 + 2, Palette.WATER * 4 + 3, Palette.BRICK * 4 + 0, Palette.COPPER,
	Palette.ASPHALT * 4 + 3, Palette.FIELD * 4 + 2, Palette.GLASS * 4 + 2, Palette.FOREST * 4 + 3,
]

var material := ShaderMaterial.new()
var site: Site
var model: CityModel

var _heights := PackedFloat32Array()
var _n := 0
var _era_index := {}
var _cadastre_node: MeshInstance3D
var _cadastre_visible := false

# vertex streams for the current mesh being built
var _v := PackedVector3Array()
var _nrm := PackedVector3Array()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _cus := PackedFloat32Array()
var _idx := PackedInt32Array()
var _custom := Color()


func _init() -> void:
	material.shader = preload("res://rendering/city.gdshader")
	var eras: Array[Color] = []
	for i in 16:
		eras.append(Palette.color(ERA_PALETTE[i]).srgb_to_linear())
	material.set_shader_parameter("era_colors", eras)
	var pal: Array[Color] = []
	for c in Palette.COLORS:
		pal.append(c.srgb_to_linear())
	material.set_shader_parameter("palette", pal)
	material.set_shader_parameter("patterns", Patterns.build())
	for i in Eras.LIST.size():
		_era_index[Eras.LIST[i].id] = i


func build(m: CityModel, s: Site, cadastre: Cadastre) -> void:
	model = m
	site = s
	for c in get_children():
		c.queue_free()
	_bake_heights()
	_begin()
	_terrain()
	_add_mesh("Terrain", _commit())
	_begin()
	for st in model.streets:
		_street(st)
	_add_mesh("Streets", _commit())
	_begin()
	for b in model.buildings:
		_building(b)
	_add_mesh("Buildings", _commit())
	_cadastre_node = _cadastre_mesh(cadastre)
	_cadastre_node.visible = _cadastre_visible
	add_child(_cadastre_node)


func set_cadastre_visible(on: bool) -> void:
	_cadastre_visible = on
	if _cadastre_node != null:
		_cadastre_node.visible = on


## Relaxed-grid edges draped on the terrain (design overlay).
func _cadastre_mesh(cadastre: Cadastre) -> MeshInstance3D:
	var segs := cadastre.edge_segments()
	var v := PackedVector3Array()
	v.resize(segs.size())
	for i in segs.size():
		v[i] = Vector3(segs[i].x, height(segs[i]) + 0.35, segs[i].y)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Palette.color(Palette.GOLD)
	var mi := MeshInstance3D.new()
	mi.name = "Cadastre"
	mi.mesh = mesh
	mi.material_override = mat
	return mi


func set_year(y: float) -> void:
	material.set_shader_parameter("year", y)


func set_selected(id: int) -> void:
	material.set_shader_parameter("selected_id", float(id))


func set_mode(mode: int) -> void:
	material.set_shader_parameter("mode", mode)


static func era_color(index: int) -> Color:
	return Palette.color(ERA_PALETTE[index])


## Nearest building standing in `year` hit by the ray, or -1.
func pick(origin: Vector3, dir: Vector3, year: int) -> int:
	var best := -1
	var best_t := INF
	for b in model.buildings:
		var v := b.current(year)
		if v == null:
			continue
		var lo := INF
		var hi := -INF
		for p in b.corners():
			lo = minf(lo, height(p))
			hi = maxf(hi, height(p))
		var top := hi + maxf(v.floors, 0.1) * FLOOR_H
		# ray in the building's local frame (x = frontage, z = depth)
		var o := Vector2(origin.x, origin.z) - b.center
		var o2 := o.rotated(-b.angle)
		var d2 := Vector2(dir.x, dir.z).rotated(-b.angle)
		var t0 := 0.0
		var t1 := INF
		var ok := true
		for axis in 3:
			var oo: float = [o2.x, origin.y, o2.y][axis]
			var dd: float = [d2.x, dir.y, d2.y][axis]
			var mn: float = [-b.size.x * 0.5, lo - 0.5, -b.size.y * 0.5][axis]
			var mx: float = [b.size.x * 0.5, top, b.size.y * 0.5][axis]
			if absf(dd) < 1e-6:
				if oo < mn or oo > mx:
					ok = false
					break
				continue
			var ta := (mn - oo) / dd
			var tb := (mx - oo) / dd
			t0 = maxf(t0, minf(ta, tb))
			t1 = minf(t1, maxf(ta, tb))
			if t0 > t1:
				ok = false
				break
		if ok and t0 < best_t:
			best_t = t0
			best = b.id
	return best


# --- terrain -----------------------------------------------------------------------

func _bake_heights() -> void:
	_n = int(Site.HALF * 2.0 / CELL) + 1
	_heights.resize(_n * _n)
	for j in _n:
		for i in _n:
			var p := Vector2(-Site.HALF + i * CELL, -Site.HALF + j * CELL)
			_heights[j * _n + i] = 0.0 if site.is_water(p) else maxf(site.height(p), 0.6)


func height(p: Vector2) -> float:
	var fx := clampf((p.x + Site.HALF) / CELL, 0.0, _n - 1.001)
	var fy := clampf((p.y + Site.HALF) / CELL, 0.0, _n - 1.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - i
	var ty := fy - j
	var h0 := lerpf(_heights[j * _n + i], _heights[j * _n + i + 1], tx)
	var h1 := lerpf(_heights[(j + 1) * _n + i], _heights[(j + 1) * _n + i + 1], tx)
	return lerpf(h0, h1, ty)


func _terrain() -> void:
	_custom = Color(-1e6, 1e7, -10.0, -1.0)      # always standing, never era-coloured
	var noise := FastNoiseLite.new()
	noise.seed = model.seed
	noise.frequency = 0.004
	for j in _n - 1:
		for i in _n - 1:
			var q: Array[Vector3] = []
			var water := 0
			for k in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
				var h := _heights[k.y * _n + k.x]
				if h == 0.0:
					water += 1
				q.append(Vector3(-Site.HALF + k.x * CELL, h, -Site.HALF + k.y * CELL))
			var center := Vector2(q[0].x + CELL * 0.5, q[0].z + CELL * 0.5)
			var n := noise.get_noise_2dv(center)
			var fine := noise.get_noise_2dv(center * 7.0)        # per-field shade jitter
			var shade := clampi(int((fine + 1.0) * 2.0), 0, 3)
			var lo := minf(minf(q[0].y, q[1].y), minf(q[2].y, q[3].y))
			var hi := maxf(maxf(q[0].y, q[1].y), maxf(q[2].y, q[3].y))
			var steep := (hi - lo) / CELL
			var col := Palette.index(Palette.GRASS, shade)
			if water >= 3:
				# deep sea, river, shallows
				var deep := site.has_coast and center.y > site.coast_line(center.x) + 120.0
				col = Palette.index(Palette.WATER, 0 if deep else (1 if water == 4 else 2))
			elif site.has_coast and center.y > site.coast_line(center.x) - 35.0:
				col = Palette.index(Palette.FIELD, 3)                  # beach
			elif steep > 0.22:
				col = Palette.index(Palette.EARTH, 2 + (shade & 1))    # bare slopes
			elif n > 0.35:
				col = Palette.index(Palette.FOREST, shade)
			elif n < -0.25:
				col = Palette.index(Palette.FIELD, shade)
			elif lo > 30.0:
				col = Palette.index(Palette.GRASS, 3)                  # dry hilltop grass
			var below := Vector3(center.x, -1000.0, center.y)
			_face([q[0], q[2], q[1]], col, below, Patterns.Surf.GROUND, 0.0, Vector3.RIGHT, TERRAIN_TILE)
			_face([q[0], q[3], q[2]], col, below, Patterns.Surf.GROUND, 0.0, Vector3.RIGHT, TERRAIN_TILE)


# --- mesh stream helpers ---------------------------------------------------------------

func _begin() -> void:
	_v = PackedVector3Array()
	_nrm = PackedVector3Array()
	_uv = PackedVector2Array()
	_uv2 = PackedVector2Array()
	_cus = PackedFloat32Array()
	_idx = PackedInt32Array()


func _commit() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _uv2
	arrays[Mesh.ARRAY_CUSTOM0] = _cus
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	if _v.is_empty():
		return mesh
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


func _add_mesh(name: String, mesh: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material
	add_child(mi)


## Planar polygon (3 or 4 vertices, any winding) with one flat normal oriented away from
## `inside`. Pattern coordinates: u runs horizontally along the face (or along `tangent`),
## v up walls (from `base_y`, so storeys line up with the windows) or down roof slopes.
func _face(pts: Array, color: int, inside: Vector3, surf: int, base_y := 0.0,
		tangent := Vector3.ZERO, tile := 0.0) -> void:
	var n: Vector3 = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
	var centroid := Vector3.ZERO
	for p in pts:
		centroid += p
	centroid /= pts.size()
	if n.dot(centroid - inside) < 0.0:
		n = -n
	var t := tangent
	if t == Vector3.ZERO:
		t = Vector3.RIGHT if absf(n.y) > 0.9 else Vector3.UP.cross(n).normalized()
	var bt := n.cross(t).normalized()
	if (absf(n.y) <= 0.9 and bt.y < 0.0) or (absf(n.y) > 0.9 and bt.z < 0.0):
		bt = -bt
	var scale: float = tile if tile > 0.0 else TILE[surf]
	var wall := surf == Patterns.Surf.WALL or surf == Patterns.Surf.PLAIN
	var info := Vector2(color, Patterns.layer_for(color, surf))
	var base := _v.size()
	for p in pts:
		_v.append(p)
		_nrm.append(n)
		var pv: Vector3 = p
		var v := -(pv.dot(bt) - base_y) / scale if wall else pv.dot(bt) / scale
		_uv.append(Vector2(pv.dot(t) / scale, v))
		_uv2.append(info)
		_cus.append_array([_custom.r, _custom.g, _custom.b, _custom.a])
	_idx.append_array([base, base + 1, base + 2])
	if pts.size() == 4:
		_idx.append_array([base, base + 2, base + 3])


## Prism on a quad footprint: 4 sides + top. Walls pattern from `base_y` (ground level).
func _box(corners: PackedVector2Array, y0: float, y1: float, wall: int, top: int,
		wall_surf := Patterns.Surf.WALL, top_surf := Patterns.Surf.ROOF, base_y := NAN) -> void:
	var cx := Vector2.ZERO
	for p in corners:
		cx += p
	cx /= corners.size()
	var inside := Vector3(cx.x, (y0 + y1) * 0.5, cx.y)
	var floor_y := y0 if is_nan(base_y) else base_y
	for i in corners.size():
		var a := corners[i]
		var b := corners[(i + 1) % corners.size()]
		_face([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)],
			wall, inside, wall_surf, floor_y)
	_face([Vector3(corners[0].x, y1, corners[0].y), Vector3(corners[1].x, y1, corners[1].y),
		Vector3(corners[2].x, y1, corners[2].y), Vector3(corners[3].x, y1, corners[3].y)], top,
		inside - Vector3(0, 1000, 0), top_surf)


# --- streets -------------------------------------------------------------------------------

func _street(s: CityModel.Street) -> void:
	_custom = Color(s.built, s.removed, -10.0, _era_code(_era_of_year(s.built), _era_of_year(s.built)))
	var dir := (s.b - s.a).normalized()
	if dir == Vector2.ZERO:
		return
	var nrm := dir.orthogonal() * s.width * 0.5
	if WALL_HEIGHT.has(s.kind):
		var h: float = WALL_HEIGHT[s.kind]
		var y0 := minf(height(s.a), height(s.b)) - 1.0
		var y1 := maxf(height(s.a), height(s.b)) + h
		_box(PackedVector2Array([s.a - nrm, s.b - nrm, s.b + nrm, s.a + nrm]), y0, y1, s.color, s.color,
			Patterns.Surf.PLAIN, Patterns.Surf.GROUND)
		return
	var lift := 0.12 + s.width * 0.004
	if s.kind == "tram":
		lift += 0.1
	var along := Vector3(dir.x, 0.0, dir.y)
	var length := s.a.distance_to(s.b)
	var steps := maxi(1, int(length / 20.0))
	for k in steps:
		var p0 := s.a.lerp(s.b, float(k) / steps)
		var p1 := s.a.lerp(s.b, float(k + 1) / steps)
		var h0 := _road_height(p0) + lift
		var h1 := _road_height(p1) + lift
		_face([Vector3(p0.x - nrm.x, h0, p0.y - nrm.y), Vector3(p1.x - nrm.x, h1, p1.y - nrm.y),
			Vector3(p1.x + nrm.x, h1, p1.y + nrm.y), Vector3(p0.x + nrm.x, h0, p0.y + nrm.y)], s.color,
			Vector3((p0.x + p1.x) * 0.5, -1000.0, (p0.y + p1.y) * 0.5), Patterns.Surf.GROUND, 0.0, along)


## Roads over water become bridges at deck height.
func _road_height(p: Vector2) -> float:
	var h := height(p)
	return 3.0 if h < 0.5 else h


# --- buildings ---------------------------------------------------------------------------------

func _building(b: CityModel.Building) -> void:
	var feet := b.footprints()
	var lo := INF
	var hi := -INF
	for f in feet:
		for p in f:
			var h := height(p)
			lo = minf(lo, h)
			hi = maxf(hi, h)
	var built_era: int = _era_index.get(b.versions[0].era, 0)
	for i in b.versions.size():
		var v := b.versions[i]
		if v.type == "demolished":
			continue
		var until := b.removed
		if i + 1 < b.versions.size():
			until = b.versions[i + 1].year
		if until <= v.year:
			continue
		_custom = Color(v.year, until, b.id, _era_code(built_era, _era_index.get(v.era, 0)))
		_version_geometry(b, v, feet, lo, hi)


func _version_geometry(b: CityModel.Building, v: CityModel.Version, feet: Array[PackedVector2Array],
		lo: float, hi: float) -> void:
	if v.floors == 0:
		for f in feet:
			_box(f, lo - 0.5, hi + 0.18, v.wall, v.roof_color, Patterns.Surf.PLAIN, Patterns.Surf.GROUND)
		return
	var ruin := v.type == "ruin"
	var top := hi + v.floors * FLOOR_H * (0.6 if ruin else 1.0)
	var wall_surf := Patterns.Surf.PLAIN if ruin else Patterns.Surf.WALL
	var multi := not b.parts.is_empty()
	for f in feet:
		var flat := v.roof == CityModel.Roof.FLAT or v.roof == CityModel.Roof.DOME
		_box(f, lo - 0.5, top, v.wall, v.roof_color if flat else v.wall, wall_surf, Patterns.Surf.ROOF, hi)
		if not flat:
			# merged cells: ridge parallel to each part's first edge; single lots: along the longer side
			_gable(f, multi or b.size.x >= b.size.y, top, v.roof_color, v.wall)
	match v.roof:
		CityModel.Roof.DOME:
			_pyramid(b.center, minf(b.size.x, b.size.y) * 0.6, b.angle, top, v.roof_color)
		CityModel.Roof.SPIRE:
			# bell tower at the back corner of the first part (or of the single footprint)
			var f: PackedVector2Array = feet[0]
			var ax := (f[1] - f[0]).normalized()
			var ay := ax.orthogonal()
			var t := minf(f[0].distance_to(f[1]), f[1].distance_to(f[2])) * (0.6 if multi else 0.3)
			var tc := (f[2] + f[3]) * 0.5 if multi else b.center + Vector2(-sin(b.angle), cos(b.angle)) * (b.size.y * 0.5 - t * 0.5)
			if not multi:
				ax = Vector2(cos(b.angle), sin(b.angle))
				ay = Vector2(-sin(b.angle), cos(b.angle))
			var tower := PackedVector2Array([tc - ax * t * 0.5 - ay * t * 0.5, tc + ax * t * 0.5 - ay * t * 0.5,
				tc + ax * t * 0.5 + ay * t * 0.5, tc - ax * t * 0.5 + ay * t * 0.5])
			var tower_top := top + t * 2.0
			_box(tower, top - 1.0, tower_top, v.wall, v.wall, wall_surf, Patterns.Surf.ROOF, hi)
			_pyramid(tc, t, ax.angle(), tower_top, v.roof_color, 1.6)


## Gable roof on a quad: 2 slopes + 2 gable triangles. `along01`: ridge parallel to the
## edge c0->c1 (else parallel to c1->c2). Ridge height = 30 % of the roof span.
func _gable(c: PackedVector2Array, along01: bool, top: float, roof: int, wall: int) -> void:
	var m01 := (c[0] + c[1]) * 0.5
	var m23 := (c[2] + c[3]) * 0.5
	var m12 := (c[1] + c[2]) * 0.5
	var m30 := (c[3] + c[0]) * 0.5
	var span := m01.distance_to(m23) if along01 else m12.distance_to(m30)
	var y1 := top + span * 0.3
	var mid := (m01 + m23) * 0.5
	var inside := Vector3(mid.x, top, mid.y)
	var P := func(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)
	var R := Patterns.Surf.ROOF
	var W := Patterns.Surf.PLAIN
	if along01:
		# ridge from m30 to m12
		var ridge := Vector3(m12.x - m30.x, 0.0, m12.y - m30.y).normalized()
		_face([P.call(c[0], top), P.call(c[1], top), P.call(m12, y1), P.call(m30, y1)], roof, inside, R, 0.0, ridge)
		_face([P.call(c[3], top), P.call(c[2], top), P.call(m12, y1), P.call(m30, y1)], roof, inside, R, 0.0, ridge)
		_face([P.call(c[1], top), P.call(c[2], top), P.call(m12, y1)], wall, inside, W, top)
		_face([P.call(c[3], top), P.call(c[0], top), P.call(m30, y1)], wall, inside, W, top)
	else:
		var ridge := Vector3(m23.x - m01.x, 0.0, m23.y - m01.y).normalized()
		_face([P.call(c[1], top), P.call(c[2], top), P.call(m23, y1), P.call(m01, y1)], roof, inside, R, 0.0, ridge)
		_face([P.call(c[0], top), P.call(c[3], top), P.call(m23, y1), P.call(m01, y1)], roof, inside, R, 0.0, ridge)
		_face([P.call(c[0], top), P.call(c[1], top), P.call(m01, y1)], wall, inside, W, top)
		_face([P.call(c[2], top), P.call(c[3], top), P.call(m23, y1)], wall, inside, W, top)


func _pyramid(c: Vector2, size: float, angle: float, base_y: float, color: int, height_ratio := 0.7) -> void:
	var ax := Vector2(cos(angle), sin(angle)) * size * 0.5
	var ay := Vector2(-sin(angle), cos(angle)) * size * 0.5
	var pts := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
	var apex := Vector3(c.x, base_y + size * height_ratio, c.y)
	var inside := Vector3(c.x, base_y, c.y)
	for i in 4:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % 4]
		var edge := Vector3(b.x - a.x, 0.0, b.y - a.y).normalized()
		_face([Vector3(a.x, base_y, a.y), Vector3(b.x, base_y, b.y), apex], color, inside, Patterns.Surf.ROOF, 0.0, edge)


func _era_of_year(y: int) -> int:
	return _era_index.get(Eras.at(y).id, 0)


func _era_code(built: int, version: int) -> float:
	return float(built * 16 + version)
