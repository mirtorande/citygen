class_name Patterns
## Procedural 16×16 pixel-art patterns, one layer per surface kind, stacked in a
## Texture2DArray. Texels do not store colours: R holds a shade step (-1, 0, +1) inside
## the surface's own material family, G an optional fixed palette index (+1) for
## details such as windows and shutters. Every rendered pixel is therefore still one of
## the 64 palette colours.

enum Surf { WALL, PLAIN, ROOF, GROUND }

enum {
	FLAT, PLASTER, BRICK, BRICK_PLAIN, STONE, STONE_PLAIN, MARBLE, TIMBER, GLASS,
	TILES, THATCH, SLATE_ROOF, METAL_ROOF, FLAT_ROOF,
	GRASS, FIELD, FOREST, WATER, PAVING, ASPHALT, EARTH,
	COUNT,
}

const SIZE := 16
const WINDOW := Palette.SLATE * 4 + 0
const SHUTTER := Palette.FOREST * 4 + 1
const DOOR := Palette.TIMBER * 4 + 0


static func build() -> Texture2DArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = 16
	var images: Array[Image] = []
	for layer in COUNT:
		var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RG8)
		for y in SIZE:
			for x in SIZE:
				var t := _texel(layer, x, y, rng)
				img.set_pixel(x, y, Color((t.x + 1) * 0.5, (t.y + 1) / 255.0, 0.0))
		images.append(img)
	var tex := Texture2DArray.new()
	tex.create_from_images(images)
	return tex


## Pattern layer for a surface of the given palette colour.
static func layer_for(color: int, surf: int) -> int:
	var fam := Palette.family_of(color)
	match surf:
		Surf.WALL, Surf.PLAIN:
			var plain := surf == Surf.PLAIN
			match fam:
				Palette.PLASTER, Palette.OCHRE:
					return FLAT if plain else PLASTER
				Palette.BRICK:
					return BRICK_PLAIN if plain else BRICK
				Palette.STONE:
					if color == Palette.MARBLE and not plain:
						return MARBLE
					return STONE_PLAIN if plain else STONE
				Palette.TIMBER:
					return TIMBER
				Palette.GLASS:
					return GLASS
				Palette.SLATE:
					return STONE_PLAIN
				Palette.ROAD:
					return PAVING
				Palette.FOREST, Palette.GRASS:
					return FOREST
		Surf.ROOF:
			match fam:
				Palette.TERRACOTTA:
					return TILES
				Palette.FIELD:
					return THATCH
				Palette.SLATE:
					return SLATE_ROOF
				Palette.METAL:
					return METAL_ROOF
				Palette.GLASS:
					return GLASS
				Palette.ROAD:
					return PAVING
				Palette.GRASS:
					return GRASS
				Palette.FOREST:
					return FOREST
				Palette.STONE, Palette.ASPHALT, Palette.EARTH:
					return FLAT_ROOF
		Surf.GROUND:
			match fam:
				Palette.GRASS:
					return GRASS
				Palette.FIELD:
					return FIELD
				Palette.FOREST:
					return FOREST
				Palette.WATER:
					return WATER
				Palette.ROAD, Palette.STONE:
					return PAVING
				Palette.ASPHALT:
					return ASPHALT
				Palette.EARTH, Palette.SLATE:
					return EARTH
	return FLAT


## (shade step, fixed palette index or -1) for one texel. Row 0 is the top of a storey
## on walls; on roofs rows run down the slope.
static func _texel(layer: int, x: int, y: int, rng: RandomNumberGenerator) -> Vector2i:
	var noise := rng.randf()
	match layer:
		PLASTER:
			if y == 0:
				return Vector2i(1, -1)                       # string course
			if y >= 4 and y <= 11:
				if x >= 6 and x <= 9:
					return Vector2i(0, WINDOW)
				if x == 5 or x == 10:
					return Vector2i(0, SHUTTER)
			if y == 12 and x >= 5 and x <= 10:
				return Vector2i(1, -1)                       # sill
			return Vector2i(-1 if noise < 0.06 else 0, -1)
		BRICK, BRICK_PLAIN:
			if layer == BRICK and y >= 4 and y <= 11 and x >= 5 and x <= 10:
				return Vector2i(0, WINDOW) if y > 4 else Vector2i(1, -1)
			if y % 3 == 2:
				return Vector2i(1, -1)                       # mortar course
			var offset := 4 if (y / 3) % 2 == 1 else 0
			if (x + offset) % 8 == 7:
				return Vector2i(1, -1)
			return Vector2i(-1 if noise < 0.12 else 0, -1)
		STONE, STONE_PLAIN:
			if layer == STONE and y >= 5 and y <= 10 and x >= 7 and x <= 8:
				return Vector2i(0, WINDOW)                   # slit window
			if y % 4 == 3:
				return Vector2i(-1, -1)
			var offset := 4 if (y / 4) % 2 == 1 else 0
			if (x + offset) % 8 == 7:
				return Vector2i(-1, -1)
			return Vector2i(1 if noise < 0.05 else 0, -1)
		MARBLE:
			if y <= 1:
				return Vector2i(0, -1)                       # entablature
			if y == 2:
				return Vector2i(-1, -1)
			if x % 4 == 3:
				return Vector2i(-1, -1)                      # shadow between columns
			return Vector2i(1 if x % 4 == 1 else 0, -1)
		TIMBER:
			if x % 3 == 2:
				return Vector2i(-1, -1)
			return Vector2i(1 if noise < 0.08 else 0, -1)
		GLASS:
			if x % 4 == 0 or y % 4 == 0:
				return Vector2i(-1, -1)                      # mullions
			return Vector2i(1 if (x + y) % 7 == 0 else 0, -1)
		TILES:
			if y % 4 == 3:
				return Vector2i(-1, -1)
			if y % 4 == 0 and x % 2 == 0:
				return Vector2i(1, -1)
			return Vector2i(-1 if x % 2 == 1 and noise < 0.3 else 0, -1)
		THATCH:
			if (x + y * 2) % 5 == 0:
				return Vector2i(-1, -1)
			return Vector2i(1 if noise < 0.15 else 0, -1)
		SLATE_ROOF:
			if y % 3 == 2:
				return Vector2i(-1, -1)
			var offset := 2 if (y / 3) % 2 == 1 else 0
			return Vector2i(-1 if (x + offset) % 4 == 3 else 0, -1)
		METAL_ROOF:
			return Vector2i(1 if x % 3 == 0 else 0, -1)      # standing seams
		FLAT_ROOF:
			return Vector2i(-1 if noise < 0.1 else (1 if noise > 0.95 else 0), -1)
		GRASS:
			return Vector2i(-1 if noise < 0.18 else (1 if noise > 0.9 else 0), -1)
		FIELD:
			return Vector2i(-1 if y % 3 == 0 else (1 if noise > 0.92 else 0), -1)
		FOREST:
			# three tree crowns: lit top, shaded bottom
			for c in [Vector2(4, 4), Vector2(11, 7), Vector2(5, 12)]:
				var d := Vector2(x, y).distance_to(c)
				if d < 3.2:
					return Vector2i(1 if y < c.y else 0, -1)
				if d < 4.0 and y > c.y:
					return Vector2i(-1, -1)
			return Vector2i(-1 if noise < 0.4 else 0, -1)
		WATER:
			if (y % 5 == 2 and (x + y) % 8 < 3):
				return Vector2i(1, -1)                       # ripples
			return Vector2i(0, -1)
		PAVING:
			if x % 4 == 3 or y % 4 == 3:
				return Vector2i(-1, -1)
			return Vector2i(1 if noise < 0.1 else 0, -1)
		ASPHALT:
			return Vector2i(-1 if noise < 0.1 else (1 if noise > 0.93 else 0), -1)
		EARTH:
			return Vector2i(-1 if noise < 0.15 else (1 if noise > 0.88 else 0), -1)
	return Vector2i(0, -1)
