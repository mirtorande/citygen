class_name Cadastre
extends RefCounted
## Townscaper-style relaxed quad grid (after Oskar Stålberg) used as the land-lot
## fabric of the organic eras:
##   1. hexagonal patch of a triangular lattice,
##   2. random merging of adjacent triangle pairs into quads,
##   3. subdivision (triangle -> 3 quads, quad -> 4 quads): everything is a quad,
##   4. relaxation: every quad is pulled towards a square of its own size and
##      orientation; boundary vertices stay fixed.
## Cells are ~7 m: one cell = one narrow house front, 1–3 cells deep = one lot.

const TRI := 14.0            # lattice triangle side; final cells are about TRI / 2
const RELAX_ITERATIONS := 14
const RELAX_STRENGTH := 0.5
const HCELL := 28.0

var center: Vector2
var radius: float
var points := PackedVector2Array()
var quads := PackedInt32Array()          # 4 vertex ids per quad, counter-clockwise
var centroids := PackedVector2Array()
var fixed := PackedByteArray()           # 1 = boundary vertex
var _edges := {}                         # edge key -> PackedInt32Array [quad, quad?]
var _hash := {}                          # Vector2i -> PackedInt32Array of quad ids


func _init(seed: int, c: Vector2, r: float) -> void:
	center = c
	radius = r
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0xCADA57
	var rot := rng.randf() * TAU
	var e1 := Vector2(TRI, 0.0).rotated(rot)
	var e2 := Vector2(TRI * 0.5, TRI * sqrt(3.0) * 0.5).rotated(rot)
	var n := int(r / TRI)
	# 1. triangular lattice inside a hexagon of n rings
	var ids := {}
	var lattice := PackedVector2Array()
	for q in range(-n, n + 1):
		for s in range(-n, n + 1):
			if (absi(q) + absi(s) + absi(q + s)) / 2 <= n:
				ids[Vector2i(q, s)] = lattice.size()
				lattice.append(c + e1 * q + e2 * s)
	var tris: Array[PackedInt32Array] = []
	for key in ids:
		var q: int = key.x
		var s: int = key.y
		var a = ids.get(Vector2i(q, s))
		var b = ids.get(Vector2i(q + 1, s))
		var d = ids.get(Vector2i(q, s + 1))
		var e = ids.get(Vector2i(q + 1, s + 1))
		if b != null and d != null:
			tris.append(PackedInt32Array([a, b, d]))
		if b != null and d != null and e != null:
			tris.append(PackedInt32Array([b, e, d]))
	# 2. random pairing of triangles into quads
	var faces := _merge(tris, rng)
	# 3. subdivision into quads only
	points = lattice
	_subdivide(faces)
	# 4. relaxation
	_find_boundary()
	for i in RELAX_ITERATIONS:
		_relax()
	_index()


static func _ekey(a: int, b: int) -> int:
	return mini(a, b) * 4_194_304 + maxi(a, b)


func _merge(tris: Array[PackedInt32Array], rng: RandomNumberGenerator) -> Array[PackedInt32Array]:
	var by_edge := {}
	for t in tris.size():
		for k in 3:
			var key := _ekey(tris[t][k], tris[t][(k + 1) % 3])
			if not by_edge.has(key):
				by_edge[key] = []
			by_edge[key].append(t)
	var order := range(tris.size())
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var used := PackedByteArray()
	used.resize(tris.size())
	var faces: Array[PackedInt32Array] = []
	for t in order:
		if used[t]:
			continue
		var options := []
		for k in 3:
			for o in by_edge[_ekey(tris[t][k], tris[t][(k + 1) % 3])]:
				if o != t and not used[o]:
					options.append([o, k])
		used[t] = 1
		if options.is_empty():
			faces.append(tris[t])
			continue
		var pick: Array = options[rng.randi() % options.size()]
		var o: int = pick[0]
		var k: int = pick[1]
		used[o] = 1
		var a := tris[t][k]
		var b := tris[t][(k + 1) % 3]
		var opposite := tris[t][(k + 2) % 3]
		var d := -1
		for v in tris[o]:
			if v != a and v != b:
				d = v
		# shared edge a->b in t; o lies beyond it: CCW quad a, d, b, opposite
		faces.append(PackedInt32Array([a, d, b, opposite]))
	return faces


func _subdivide(faces: Array[PackedInt32Array]) -> void:
	var mids := {}
	quads = PackedInt32Array()
	for f in faces:
		var m := PackedInt32Array()
		var c := Vector2.ZERO
		for k in f.size():
			var a := f[k]
			var b := f[(k + 1) % f.size()]
			var key := _ekey(a, b)
			if not mids.has(key):
				mids[key] = points.size()
				points.append((points[a] + points[b]) * 0.5)
			m.append(mids[key])
			c += points[a]
		var ci := points.size()
		points.append(c / f.size())
		# corner k: f[k], mid(k, k+1), centre, mid(k-1, k)
		for k in f.size():
			quads.append_array([f[k], m[k], ci, m[(k + f.size() - 1) % f.size()]])


func _find_boundary() -> void:
	var uses := {}
	for q in quads.size() / 4:
		for k in 4:
			var key := _ekey(quads[q * 4 + k], quads[q * 4 + (k + 1) % 4])
			uses[key] = uses.get(key, 0) + 1
	fixed = PackedByteArray()
	fixed.resize(points.size())
	for q in quads.size() / 4:
		for k in 4:
			var a := quads[q * 4 + k]
			var b := quads[q * 4 + (k + 1) % 4]
			if uses[_ekey(a, b)] == 1:
				fixed[a] = 1
				fixed[b] = 1


## Pull each quad towards the square that best fits it: rotate corner k by -90°·k
## around the centre, average (= square corner 0), rotate back for every corner.
func _relax() -> void:
	var disp := PackedVector2Array()
	disp.resize(points.size())
	var count := PackedInt32Array()
	count.resize(points.size())
	for q in quads.size() / 4:
		var i0 := quads[q * 4]
		var i1 := quads[q * 4 + 1]
		var i2 := quads[q * 4 + 2]
		var i3 := quads[q * 4 + 3]
		var p0 := points[i0]
		var p1 := points[i1]
		var p2 := points[i2]
		var p3 := points[i3]
		var c := (p0 + p1 + p2 + p3) * 0.25
		var d0 := p0 - c
		var d1 := p1 - c
		var d2 := p2 - c
		var d3 := p3 - c
		# rot(-90)(x, y) = (y, -x); rot(-180) = (-x, -y); rot(-270) = (-y, x)
		var v := (d0 + Vector2(d1.y, -d1.x) + Vector2(-d2.x, -d2.y) + Vector2(-d3.y, d3.x)) * 0.25
		disp[i0] += c + v - p0
		disp[i1] += c + Vector2(-v.y, v.x) - p1
		disp[i2] += c - v - p2
		disp[i3] += c + Vector2(v.y, -v.x) - p3
		count[i0] += 1
		count[i1] += 1
		count[i2] += 1
		count[i3] += 1
	for i in points.size():
		if fixed[i] == 0 and count[i] > 0:
			points[i] += disp[i] / count[i] * RELAX_STRENGTH


func _index() -> void:
	centroids.resize(quads.size() / 4)
	for q in quads.size() / 4:
		var c := Vector2.ZERO
		for k in 4:
			c += points[quads[q * 4 + k]]
		c *= 0.25
		centroids[q] = c
		var cell := Vector2i(floori(c.x / HCELL), floori(c.y / HCELL))
		if not _hash.has(cell):
			_hash[cell] = PackedInt32Array()
		_hash[cell].append(q)
		for k in 4:
			var key := _ekey(quads[q * 4 + k], quads[q * 4 + (k + 1) % 4])
			if not _edges.has(key):
				_edges[key] = PackedInt32Array()
			_edges[key].append(q)


# --- queries ---------------------------------------------------------------------------

func quad_count() -> int:
	return quads.size() / 4


func quad_points(q: int) -> PackedVector2Array:
	return PackedVector2Array([points[quads[q * 4]], points[quads[q * 4 + 1]],
		points[quads[q * 4 + 2]], points[quads[q * 4 + 3]]])


func covers(p: Vector2, margin := 30.0) -> bool:
	return p.distance_to(center) < radius * 0.85 - margin


## Quads whose centroid lies in the first row along one side of a street.
func frontage_quads(a: Vector2, b: Vector2, half_width: float, side: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var dir := (b - a).normalized()
	var nrm := dir.orthogonal() * side
	var length := a.distance_to(b)
	var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2.ONE * TRI * 1.5
	var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2.ONE * TRI * 1.5
	for x in range(floori(lo.x / HCELL), floori(hi.x / HCELL) + 1):
		for y in range(floori(lo.y / HCELL), floori(hi.y / HCELL) + 1):
			var cell := Vector2i(x, y)
			if not _hash.has(cell):
				continue
			for q in _hash[cell]:
				var rel := centroids[q] - a
				var t := rel.dot(dir)
				var d := rel.dot(nrm)
				if t > 1.0 and t < length - 1.0 and d > half_width - TRI * 0.3 and d < half_width + TRI * 0.85:
					out.append(q)
	return out


## Index k of the quad's front edge (vertex k -> k+1): the most street-parallel edge
## nearest the street. -1 if no edge is roughly parallel.
func _front_edge(q: int, a: Vector2, dir: Vector2, nrm: Vector2) -> int:
	var v := quad_points(q)
	var best := -1
	var best_d := INF
	for k in 4:
		var e := v[(k + 1) % 4] - v[k]
		if absf(e.normalized().dot(dir)) < 0.55:
			continue
		var d := ((v[k] + v[(k + 1) % 4]) * 0.5 - a).dot(nrm)
		if d < best_d:
			best_d = d
			best = k
	return best


## Block of cells for a large building facing a street: every cell whose centre falls in
## the street-aligned rectangle [start, start + width] × [0, depth] metres behind the
## street edge. Selecting by geometry (not by walking the mesh) copes with the grid's
## irregular vertices and gives organic outlines.
## The first `forecourt` metres are returned apart (an open square in front, e.g. a
## convent's preaching square); with `courtyard`, cells more than one cell inside the
## remaining block are left open (cortile, cloister).
## Returns {parts, forecourt}: one CCW quad per cell, [0]->[1] parallel to its roof ridge
## (along the nearest side of the block). The street front is snapped onto the street
## edge. Empty dictionary if the block is too fragmented.
func patch(start: float, a: Vector2, b: Vector2, half_width: float, side: float, width: float,
		depth: float, courtyard: bool, forecourt := 0.0) -> Dictionary:
	var dir := (b - a).normalized()
	var nrm := dir.orthogonal() * side
	var edge := half_width + 0.4
	var origin := a + dir * start + nrm * edge
	var cell := TRI * 0.5
	# candidate cells around the rectangle
	var corners := [origin, origin + dir * width, origin + dir * width + nrm * depth, origin + nrm * depth]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in corners:
		lo = lo.min(p)
		hi = hi.max(p)
	var cells := PackedInt32Array()
	for x in range(floori(lo.x / HCELL), floori(hi.x / HCELL) + 1):
		for y in range(floori(lo.y / HCELL), floori(hi.y / HCELL) + 1):
			for q in _hash.get(Vector2i(x, y), PackedInt32Array()):
				var rel := centroids[q] - origin
				var u := rel.dot(dir)
				var w := rel.dot(nrm)
				if u >= 0.0 and u <= width and w >= -cell * 0.4 and w <= depth:
					cells.append(q)
	if cells.size() < width * depth / (cell * cell) * 0.6:
		return {}
	# snap front edges of the first row onto the street edge
	var moved := {}
	for q in cells:
		var k := _front_edge(q, a, dir, nrm)
		if k < 0:
			continue
		var ids := [quads[q * 4 + k], quads[q * 4 + (k + 1) % 4]]
		var mid := (points[ids[0]] + points[ids[1]]) * 0.5
		if (mid - a).dot(nrm) - edge > TRI * 0.6:
			continue
		for vid in ids:
			var d := (points[vid] - a).dot(nrm)
			if d < -TRI * 0.5:
				return {}
			moved[vid] = points[vid] - nrm * (d - edge)
	var parts: Array[PackedVector2Array] = []
	var court: Array[PackedVector2Array] = []
	var block := depth - forecourt
	for q in cells:
		var rel := centroids[q] - origin
		var u := rel.dot(dir)
		var w := rel.dot(nrm) - forecourt
		var poly := PackedVector2Array()
		for j in 4:
			var vid := quads[q * 4 + j]
			poly.append(moved.get(vid, points[vid]))
		var area := 0.0
		for j in 4:
			area += poly[j].cross(poly[(j + 1) % 4]) * 0.5
		var cut := area < 8.0 or not _convex(poly)   # sliver left by snapping
		for p in poly:
			if (p - a).dot(nrm) < edge - 0.2:
				cut = true                    # still crosses the street: leave a notch
		if cut:
			continue
		if w < 0.0:
			court.append(poly)
			continue
		# distance to each side of the building block: front, back, left, right
		var sides := [w, block - w, u, width - u]
		var nearest := 0
		for s in 4:
			if sides[s] < sides[nearest]:
				nearest = s
		if courtyard and sides[nearest] > cell * 1.1:
			continue                          # open courtyard
		var ridge := dir if nearest < 2 else nrm
		parts.append(_rotate_to(poly, ridge))
	if parts.is_empty():
		return {}
	return {parts = parts, forecourt = court}


## Same quad, vertex order rotated so that edge 0->1 is the one most parallel to `axis`.
static func _rotate_to(poly: PackedVector2Array, axis: Vector2) -> PackedVector2Array:
	var best := 0
	var best_dot := -1.0
	for k in 4:
		var dot := absf((poly[(k + 1) % 4] - poly[k]).normalized().dot(axis))
		if dot > best_dot:
			best_dot = dot
			best = k
	var out := PackedVector2Array()
	for k in 4:
		out.append(poly[(best + k) % 4])
	return out


## Lot polygon [front0, front1, back1, back0] made of `depth` cells starting from a
## front-row quad, with the front vertices snapped onto the street edge (a continuous
## street wall). Empty if the cells do not form a usable convex lot.
func lot(q: int, a: Vector2, b: Vector2, half_width: float, side: float, depth: int) -> PackedVector2Array:
	var dir := (b - a).normalized()
	var nrm := dir.orthogonal() * side
	var ids := PackedInt32Array([quads[q * 4], quads[q * 4 + 1], quads[q * 4 + 2], quads[q * 4 + 3]])
	var best := _front_edge(q, a, dir, nrm)
	if best < 0:
		return PackedVector2Array()
	var f0 := ids[best]
	var f1 := ids[(best + 1) % 4]
	var back_a := ids[(best + 2) % 4]     # follows f1
	var back_b := ids[(best + 3) % 4]     # precedes f0
	var cur := q
	for i in depth - 1:
		var key := _ekey(back_a, back_b)
		var next := -1
		for o in _edges.get(key, PackedInt32Array()):
			if o != cur:
				next = o
		if next < 0:
			break
		# in the next quad the shared edge runs back_b -> back_a; the far edge follows
		var k := 0
		for j in 4:
			if quads[next * 4 + j] == back_b and quads[next * 4 + (j + 1) % 4] == back_a:
				k = j
		var na := quads[next * 4 + (k + 2) % 4]
		var nb := quads[next * 4 + (k + 3) % 4]
		back_a = na
		back_b = nb
		cur = next
	var poly := PackedVector2Array([points[f0], points[f1], points[back_a], points[back_b]])
	# Snap the front onto the street edge: pull it forward if it stands back, push it out
	# if the street cuts the cell. The back must stay clear of the street.
	var target := half_width + 0.4
	for i in range(2, 4):
		if (poly[i] - a).dot(nrm) < target + 3.0:
			return PackedVector2Array()
	for i in 2:
		var d := (poly[i] - a).dot(nrm)
		if d < -TRI * 0.5:
			return PackedVector2Array()
		if d - target < TRI * 0.6:
			poly[i] -= nrm * (d - target)
	if not _convex(poly) or absf((poly[2] - poly[0]).cross(poly[3] - poly[1])) * 0.5 < 15.0:
		return PackedVector2Array()
	return poly


static func _convex(poly: PackedVector2Array) -> bool:
	var sign := 0.0
	for i in poly.size():
		var e0 := poly[(i + 1) % poly.size()] - poly[i]
		var e1 := poly[(i + 2) % poly.size()] - poly[(i + 1) % poly.size()]
		var c := e0.cross(e1)
		if absf(c) < 1e-4:
			continue
		if sign == 0.0:
			sign = signf(c)
		elif signf(c) != sign:
			return false
	return true


## Unique edges, for the overlay view.
func edge_segments() -> PackedVector2Array:
	var out := PackedVector2Array()
	var seen := {}
	for q in quads.size() / 4:
		for k in 4:
			var a := quads[q * 4 + k]
			var b := quads[q * 4 + (k + 1) % 4]
			var key := _ekey(a, b)
			if seen.has(key):
				continue
			seen[key] = true
			out.append(points[a])
			out.append(points[b])
	return out
