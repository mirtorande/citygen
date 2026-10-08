class_name Palette
## Fixed 64-colour palette: 16 material families × 4 shades (dark → light).
## Index = family * 4 + shade. Geometry stores only the index.

enum {
	GRASS, FIELD, FOREST, WATER,
	EARTH, ROAD, ASPHALT, STONE,
	PLASTER, OCHRE, TERRACOTTA, BRICK,
	METAL, TIMBER, SLATE, GLASS,
}

const SHADES := 4

# Named entries used directly by typologies and streets.
const MARBLE := STONE * 4 + 3
const TRAVERTINE := STONE * 4 + 2
const GOLD := METAL * 4 + 0
const COPPER := METAL * 4 + 1
const LEAD := METAL * 4 + 2
const BRONZE := METAL * 4 + 3

const COLORS: Array[Color] = [
	# GRASS
	Color("4f7a3a"), Color("5f8c44"), Color("6f9a4a"), Color("86ad5a"),
	# FIELD
	Color("9c8c46"), Color("b0a050"), Color("c4b66a"), Color("d6cb8a"),
	# FOREST
	Color("2c4f2c"), Color("375e33"), Color("3f6b3a"), Color("4f7d45"),
	# WATER
	Color("2b5680"), Color("34628f"), Color("3d6f9e"), Color("5285b2"),
	# EARTH (dirt paths, bare ground)
	Color("6e5a3e"), Color("7d6646"), Color("8a7350"), Color("a08a66"),
	# ROAD (stone paving)
	Color("9a8d72"), Color("a99b7f"), Color("b8a98a"), Color("c9bca0"),
	# ASPHALT
	Color("333338"), Color("3e3e44"), Color("4a4a50"), Color("5c5c63"),
	# STONE (fortification grey, grey stone, travertine, marble)
	Color("6f6b63"), Color("8f8a80"), Color("c2b8a3"), Color("f2efe6"),
	# PLASTER (facades: cream, warm white, rosé, white)
	Color("d8c8a8"), Color("e3d3b0"), Color("e6c4b0"), Color("f1e8d6"),
	# OCHRE (facades: siena, ochre, yellow, pale yellow)
	Color("a8662e"), Color("c98f3e"), Color("dfb556"), Color("e8c97a"),
	# TERRACOTTA (roof tiles)
	Color("9e4b2c"), Color("b4552f"), Color("c0613a"), Color("d27a4e"),
	# BRICK (industrial, insulae)
	Color("7a3a2a"), Color("8a4230"), Color("9a4a35"), Color("b0614a"),
	# METAL (gold, copper verdigris, lead, bronze)
	Color("d9a934"), Color("6aa58f"), Color("8d939b"), Color("8a5a2b"),
	# TIMBER (huts, thatch frames)
	Color("4e3522"), Color("5c3f28"), Color("6b4a30"), Color("80603f"),
	# SLATE (dark roofs, rail ballast)
	Color("3a4048"), Color("454c55"), Color("4e5560"), Color("626a76"),
	# GLASS (modern towers)
	Color("5f8399"), Color("7499ae"), Color("8fb4c8"), Color("b1cfdc"),
]


static func color(index: int) -> Color:
	return COLORS[index]


static func index(family: int, shade: int) -> int:
	return family * SHADES + clampi(shade, 0, SHADES - 1)


static func family_of(index: int) -> int:
	return index / SHADES
