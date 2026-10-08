class_name Palette
## Fixed 16-colour palette. Geometry stores only an index; the colour is looked up here.

enum {
	GRASS, FIELD, FOREST, WATER,
	EARTH, ROAD, ASPHALT, STONE,
	PLASTER, TERRACOTTA, BRICK, MARBLE,
	TIMBER, SLATE, GLASS, GOLD,
}

const COLORS: Array[Color] = [
	Color("6f9a4a"), # GRASS
	Color("b9a65a"), # FIELD
	Color("3f6b3a"), # FOREST
	Color("3d6f9e"), # WATER
	Color("8a7350"), # EARTH (dirt paths)
	Color("b8a98a"), # ROAD (paved stone street)
	Color("4a4a50"), # ASPHALT
	Color("8f8a80"), # STONE (walls, fortifications)
	Color("e3d3b0"), # PLASTER
	Color("c0613a"), # TERRACOTTA (roofs)
	Color("9a4a35"), # BRICK (industrial)
	Color("f2efe6"), # MARBLE (temples, monuments)
	Color("6b4a30"), # TIMBER (huts, thatch)
	Color("4e5560"), # SLATE (dark roofs, rail)
	Color("8fb4c8"), # GLASS (modern towers)
	Color("d9a934"), # GOLD (domes, highlights)
]

const NAMES: PackedStringArray = [
	"grass", "field", "forest", "water", "earth", "road", "asphalt", "stone",
	"plaster", "terracotta", "brick", "marble", "timber", "slate", "glass", "gold",
]


static func color(index: int) -> Color:
	return COLORS[index]
