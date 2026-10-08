class_name CityModel
extends RefCounted
## Complete history of a generated city. Nothing is ever deleted: every element
## carries a lifespan [built, removed) and buildings carry a list of versions.
## The viewer filters by year; the generator only appends.

const FOREVER := 1_000_000

enum Roof { FLAT, GABLE, DOME, SPIRE }


class Version:
	var year: int
	var type: String        # typology id, e.g. "domus", "church", "factory"
	var floors: int
	var wall: int           # Palette index
	var roof_color: int     # Palette index
	var roof: int           # CityModel.Roof
	var residents: float    # people housed by this version (0 for non-residential)
	var note: String        # why this version exists (rule / event)
	var era: String


class Building:
	var id: int
	var center: Vector2
	var size: Vector2       # x = frontage, y = depth (metres); for polygon lots, local extents
	var angle: float        # radians, frontage direction
	var poly := PackedVector2Array()   # explicit quad footprint (cadastre lots), CCW, [0]->[1] = street front
	## Merged cadastre cells (palazzi, convents): one CCW quad per cell, [0]->[1] parallel
	## to its roof ridge. center/size/angle then describe the whole block.
	var parts: Array[PackedVector2Array] = []
	var built: int
	var removed: int = FOREVER
	var landmark: bool = false
	var name: String = ""
	var versions: Array[Version] = []

	func current(year: int) -> Version:
		if year < built or year >= removed:
			return null
		var found: Version = null
		for v in versions:
			if v.year <= year:
				found = v
		return found

	## Outline used for hashing and terrain sampling: the quad, or the block's local box.
	func corners() -> PackedVector2Array:
		if not poly.is_empty():
			return poly
		var ax := Vector2(cos(angle), sin(angle)) * size.x * 0.5
		var ay := Vector2(-sin(angle), cos(angle)) * size.y * 0.5
		return PackedVector2Array([center - ax - ay, center + ax - ay, center + ax + ay, center - ax + ay])

	## Exact solid footprint(s): what collides and what is rendered.
	func footprints() -> Array[PackedVector2Array]:
		if not parts.is_empty():
			return parts
		var one: Array[PackedVector2Array] = [corners()]
		return one

	func contains(p: Vector2) -> bool:
		if not poly.is_empty() or not parts.is_empty():
			for f in footprints():
				if Geometry2D.is_point_in_polygon(p, f):
					return true
			return false
		var d := (p - center).rotated(-angle)
		return absf(d.x) <= size.x * 0.5 and absf(d.y) <= size.y * 0.5

	func area() -> float:
		if poly.is_empty() and parts.is_empty():
			return size.x * size.y
		var s := 0.0
		for f in footprints():
			var a := 0.0
			for i in f.size():
				a += f[i].cross(f[(i + 1) % f.size()])
			s += absf(a) * 0.5
		return s


class Street:
	var id: int
	var a: Vector2
	var b: Vector2
	var width: float
	var kind: String        # path, road, cardo, decumanus, boulevard, avenue, highway, rail, wall
	var color: int
	var built: int
	var removed: int = FOREVER
	var name: String = ""


class Event:
	var year: int
	var major: bool
	var text: String
	var building_ids: PackedInt32Array = PackedInt32Array()


var seed: int
var params: Dictionary
var buildings: Array[Building] = []
var streets: Array[Street] = []
var events: Array[Event] = []
## Sampled history curves: Array of {year, population, m, p, r, era}
var timeline: Array[Dictionary] = []
var start_year: int
var end_year: int


func add_building(center: Vector2, size: Vector2, angle: float, year: int) -> Building:
	var b := Building.new()
	b.id = buildings.size()
	b.center = center
	b.size = size
	b.angle = angle
	b.built = year
	buildings.append(b)
	return b


func add_version(b: Building, year: int, era: String, type: String, floors: int, wall: int,
		roof_color: int, roof: int, note: String) -> Version:
	var v := Version.new()
	v.year = year
	v.era = era
	v.type = type
	v.floors = floors
	v.wall = wall
	v.roof_color = roof_color
	v.roof = roof
	v.note = note
	b.versions.append(v)
	return v


func add_street(a: Vector2, b: Vector2, width: float, kind: String, color: int, year: int, name := "") -> Street:
	var s := Street.new()
	s.id = streets.size()
	s.a = a
	s.b = b
	s.width = width
	s.kind = kind
	s.color = color
	s.built = year
	s.name = name
	streets.append(s)
	return s


func log_event(year: int, major: bool, text: String, ids := PackedInt32Array()) -> void:
	var e := Event.new()
	e.year = year
	e.major = major
	e.text = text
	e.building_ids = ids
	events.append(e)


func era_at(year: int) -> String:
	var era := ""
	for t in timeline:
		if t.year <= year:
			era = t.era
	return era


func sample_at(year: int) -> Dictionary:
	var found: Dictionary = {}
	for t in timeline:
		if t.year <= year:
			found = t
	return found
