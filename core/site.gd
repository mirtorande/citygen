class_name Site
extends RefCounted
## Natural site: rolling terrain, an optional hill (acropolis / castle), an optional
## river crossing west→east and an optional sea to the south. Coordinates in metres,
## x = east, y = south, origin = founding point. Pure function of seed + flags.

const HALF := 1600.0
const RIVER_WIDTH := 34.0
const WATER_LEVEL := 0.0

var has_river: bool
var has_hill: bool
var has_coast: bool
var hill_pos := Vector2(-60, -260)
var hill_radius := 260.0
var hill_height := 38.0
var coast_y := 1150.0
var river: PackedVector2Array = PackedVector2Array()

var _noise := FastNoiseLite.new()


func _init(seed: int, river_on: bool, hill_on: bool, coast_on: bool) -> void:
	has_river = river_on
	has_hill = hill_on
	has_coast = coast_on
	_noise.seed = seed
	_noise.frequency = 0.0016
	_noise.fractal_octaves = 3
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x5EED
	hill_pos = Vector2(rng.randf_range(-250, 250), rng.randf_range(-420, -280))
	if has_river:
		var phase := rng.randf() * TAU
		var y0 := rng.randf_range(110, 190)
		var x := -HALF - 100.0
		while x <= HALF + 100.0:
			var y := y0 + sin(x * 0.0021 + phase) * 120.0 + sin(x * 0.0057 + phase * 2.0) * 35.0
			river.append(Vector2(x, y))
			x += 25.0


func river_distance(p: Vector2) -> float:
	if river.is_empty():
		return INF
	# River vertices are 25 m apart in x: only segments within ±400 m in x can be closest.
	var i0 := clampi(int((p.x - 400.0 + HALF + 100.0) / 25.0), 0, river.size() - 2)
	var i1 := clampi(int((p.x + 400.0 + HALF + 100.0) / 25.0), 0, river.size() - 2)
	var best := INF
	for i in range(i0, i1 + 1):
		var q := Geometry2D.get_closest_point_to_segment(p, river[i], river[i + 1])
		best = minf(best, p.distance_to(q))
	return best


## Closest river point, used for bridges and quays.
func river_y_at(x: float) -> float:
	if river.is_empty():
		return INF
	var i := clampi(int((x + HALF + 100.0) / 25.0), 0, river.size() - 2)
	var t := (x - river[i].x) / 25.0
	return lerpf(river[i].y, river[i + 1].y, clampf(t, 0.0, 1.0))


func coast_line(x: float) -> float:
	return coast_y + sin(x * 0.003) * 60.0 + _noise.get_noise_1d(x * 0.5) * 80.0


func height(p: Vector2) -> float:
	var h := 8.0 + _noise.get_noise_2dv(p) * 14.0
	if has_hill:
		var d := p.distance_to(hill_pos) / hill_radius
		h += hill_height * exp(-d * d * 2.2)
	if has_river:
		var rd := river_distance(p) if absf(p.y - river_y_at(p.x)) < 400.0 else 400.0
		var valley := clampf(rd / 380.0, 0.0, 1.0)
		h = lerpf(2.5, h, smoothstep(0.0, 1.0, valley))
		if rd < RIVER_WIDTH * 0.5:
			h = -1.5
	if has_coast:
		var cy := coast_line(p.x)
		var t := clampf((cy - p.y) / 260.0, 0.0, 1.0)
		h = lerpf(-3.0, h, smoothstep(0.0, 1.0, t))
	return h


func is_water(p: Vector2) -> bool:
	if has_coast and p.y > coast_line(p.x) - 4.0:
		return true
	if has_river and absf(p.y - river_y_at(p.x)) < 200.0 and river_distance(p) < RIVER_WIDTH * 0.5 + 3.0:
		return true
	return false


## Sea only (the river may be bridged). `margin` keeps a street's half width off the water.
func is_sea(p: Vector2, margin := 0.0) -> bool:
	return has_coast and p.y > coast_line(p.x) - 4.0 - margin


func in_bounds(p: Vector2, margin := 40.0) -> bool:
	return absf(p.x) < HALF - margin and absf(p.y) < HALF - margin


func slope(p: Vector2) -> float:
	var e := 6.0
	return Vector2(height(p + Vector2(e, 0)) - height(p - Vector2(e, 0)),
		height(p + Vector2(0, e)) - height(p - Vector2(0, e))).length() / (2.0 * e)
