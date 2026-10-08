class_name Typologies
## Building typologies. Sizes in metres (frontage w, depth d), floors range,
## palette colours (index = family * 4 + shade, see Palette), roof shape and m2 of
## floor area per resident (0 = not housing).
## vary: each building shifts its wall/roof shade by ±1 (plaster may turn ochre).
## Defaults to true for housing.

const P := preload("res://core/palette.gd")
const R := preload("res://core/city_model.gd").Roof

const T := {
	# --- housing -------------------------------------------------------------------------
	"hut":            {w = [5, 7],   d = [5, 7],   f = [1, 1],  wall = P.TIMBER * 4 + 1,     roof = P.FIELD * 4 + 1,      shape = R.GABLE, m2 = 6.0},
	"house":          {w = [6, 9],   d = [8, 12],  f = [1, 2],  wall = P.PLASTER * 4 + 1,    roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 20.0},
	"domus":          {w = [14, 20], d = [20, 30], f = [1, 1],  wall = P.PLASTER * 4 + 3,    roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 40.0},
	"insula":         {w = [16, 24], d = [14, 20], f = [3, 5],  wall = P.BRICK * 4 + 2,      roof = P.TERRACOTTA * 4 + 1, shape = R.GABLE, m2 = 14.0},
	"row_house":      {w = [5, 8],   d = [10, 16], f = [2, 4],  wall = P.PLASTER * 4 + 1,    roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 22.0},
	"tower_house":    {w = [6, 8],   d = [6, 8],   f = [6, 10], wall = P.STONE * 4 + 1,      roof = P.STONE * 4 + 0,      shape = R.FLAT,  m2 = 20.0},
	"palazzo":        {w = [24, 36], d = [24, 32], f = [3, 4],  wall = P.OCHRE * 4 + 1,      roof = P.TERRACOTTA * 4 + 1, shape = R.FLAT,  m2 = 40.0},
	"apartment":      {w = [14, 22], d = [12, 16], f = [4, 6],  wall = P.PLASTER * 4 + 2,    roof = P.TERRACOTTA * 4 + 3, shape = R.GABLE, m2 = 25.0},
	"worker_row":     {w = [5, 6],   d = [8, 10],  f = [2, 2],  wall = P.BRICK * 4 + 1,      roof = P.SLATE * 4 + 1,      shape = R.GABLE, m2 = 14.0},
	"villino":        {w = [10, 14], d = [10, 14], f = [2, 3],  wall = P.OCHRE * 4 + 3,      roof = P.TERRACOTTA * 4 + 3, shape = R.GABLE, m2 = 35.0},
	"slab_block":     {w = [40, 70], d = [12, 14], f = [7, 11], wall = P.STONE * 4 + 2,      roof = P.ASPHALT * 4 + 3,    shape = R.FLAT,  m2 = 25.0},
	"detached":       {w = [10, 13], d = [10, 13], f = [1, 2],  wall = P.PLASTER * 4 + 3,    roof = P.SLATE * 4 + 2,      shape = R.GABLE, m2 = 45.0},
	"loft":           {w = [30, 50], d = [20, 30], f = [3, 4],  wall = P.BRICK * 4 + 3,      roof = P.GLASS * 4 + 1,      shape = R.FLAT,  m2 = 45.0},
	"residential_tower": {w = [24, 30], d = [24, 30], f = [18, 30], wall = P.GLASS * 4 + 1,  roof = P.SLATE * 4 + 0,      shape = R.FLAT,  m2 = 40.0},
	"shop_row":       {w = [6, 9],   d = [12, 16], f = [3, 4],  wall = P.OCHRE * 4 + 2,      roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 28.0},
	"holiday_let":    {w = [5, 9],   d = [10, 16], f = [2, 4],  wall = P.PLASTER * 4 + 1,    roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0, vary = true},
	# --- religious -----------------------------------------------------------------------
	"sanctuary":      {w = [8, 10],  d = [12, 14], f = [1, 1],  wall = P.TIMBER * 4 + 2,     roof = P.FIELD * 4 + 0,      shape = R.GABLE, m2 = 0.0},
	"temple":         {w = [16, 20], d = [30, 36], f = [2, 2],  wall = P.MARBLE,             roof = P.TERRACOTTA * 4 + 1, shape = R.GABLE, m2 = 0.0},
	"church":         {w = [16, 20], d = [36, 44], f = [3, 3],  wall = P.TRAVERTINE,         roof = P.TERRACOTTA * 4 + 1, shape = R.SPIRE, m2 = 0.0},
	"basilica":       {w = [22, 26], d = [50, 60], f = [4, 4],  wall = P.BRICK * 4 + 3,      roof = P.TERRACOTTA * 4 + 1, shape = R.GABLE, m2 = 0.0},
	"cathedral":      {w = [34, 40], d = [80, 95], f = [6, 6],  wall = P.MARBLE,             roof = P.TERRACOTTA * 4 + 0, shape = R.DOME,  m2 = 0.0},
	"monastery":      {w = [45, 60], d = [45, 60], f = [2, 2],  wall = P.STONE * 4 + 1,      roof = P.TERRACOTTA * 4 + 1, shape = R.GABLE, m2 = 0.0},
	"convent":        {w = [40, 50], d = [40, 50], f = [2, 3],  wall = P.BRICK * 4 + 2,      roof = P.TERRACOTTA * 4 + 1, shape = R.SPIRE, m2 = 0.0},
	"baroque_church": {w = [22, 26], d = [40, 46], f = [4, 4],  wall = P.TRAVERTINE,         roof = P.LEAD,               shape = R.DOME,  m2 = 0.0},
	# --- political -----------------------------------------------------------------------
	"chief_hall":     {w = [10, 12], d = [16, 20], f = [1, 1],  wall = P.TIMBER * 4 + 1,     roof = P.FIELD * 4 + 0,      shape = R.GABLE, m2 = 0.0},
	"stoa":           {w = [50, 70], d = [10, 12], f = [1, 1],  wall = P.MARBLE,             roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0},
	"basilica_civil": {w = [26, 30], d = [60, 70], f = [3, 3],  wall = P.MARBLE,             roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0},
	"castle":         {w = [40, 55], d = [40, 55], f = [4, 4],  wall = P.STONE * 4 + 0,      roof = P.STONE * 4 + 0,      shape = R.FLAT,  m2 = 0.0},
	"town_hall":      {w = [24, 30], d = [30, 36], f = [4, 5],  wall = P.STONE * 4 + 1,      roof = P.TERRACOTTA * 4 + 1, shape = R.SPIRE, m2 = 0.0},
	"grand_palace":   {w = [70, 100], d = [50, 70], f = [4, 4], wall = P.OCHRE * 4 + 3,      roof = P.LEAD,               shape = R.FLAT,  m2 = 0.0},
	"ministry":       {w = [50, 70], d = [40, 50], f = [5, 6],  wall = P.TRAVERTINE,         roof = P.STONE * 4 + 1,      shape = R.FLAT,  m2 = 0.0},
	"office_tower":   {w = [30, 40], d = [30, 40], f = [25, 45], wall = P.GLASS * 4 + 2,     roof = P.SLATE * 4 + 0,      shape = R.FLAT,  m2 = 0.0, vary = true},
	# --- mercantile / civic --------------------------------------------------------------
	"macellum":       {w = [30, 36], d = [30, 36], f = [1, 1],  wall = P.MARBLE,             roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0},
	"thermae":        {w = [50, 70], d = [40, 60], f = [2, 2],  wall = P.BRICK * 4 + 2,      roof = P.LEAD,               shape = R.DOME,  m2 = 0.0},
	"theater":        {w = [60, 70], d = [40, 50], f = [3, 3],  wall = P.TRAVERTINE,         roof = P.STONE * 4 + 1,      shape = R.FLAT,  m2 = 0.0},
	"amphitheater":   {w = [90, 110], d = [70, 85], f = [4, 4], wall = P.TRAVERTINE,         roof = P.STONE * 4 + 1,      shape = R.FLAT,  m2 = 0.0},
	"guild_hall":     {w = [16, 22], d = [20, 26], f = [3, 3],  wall = P.STONE * 4 + 1,      roof = P.TERRACOTTA * 4 + 1, shape = R.GABLE, m2 = 0.0},
	"loggia":         {w = [20, 26], d = [10, 12], f = [2, 2],  wall = P.TRAVERTINE,         roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0},
	"warehouse":      {w = [20, 30], d = [30, 40], f = [2, 3],  wall = P.BRICK * 4 + 2,      roof = P.TERRACOTTA * 4 + 0, shape = R.GABLE, m2 = 0.0, vary = true},
	"hospital":       {w = [60, 80], d = [40, 50], f = [3, 3],  wall = P.PLASTER * 4 + 3,    roof = P.TERRACOTTA * 4 + 2, shape = R.GABLE, m2 = 0.0},
	"factory":        {w = [40, 70], d = [40, 60], f = [2, 3],  wall = P.BRICK * 4 + 1,      roof = P.SLATE * 4 + 1,      shape = R.GABLE, m2 = 0.0, vary = true},
	"station":        {w = [80, 100], d = [24, 30], f = [3, 3], wall = P.TRAVERTINE,         roof = P.SLATE * 4 + 1,      shape = R.GABLE, m2 = 0.0},
	"department_store": {w = [40, 50], d = [30, 40], f = [5, 6], wall = P.PLASTER * 4 + 3,   roof = P.SLATE * 4 + 2,      shape = R.FLAT,  m2 = 0.0},
	"mall":           {w = [120, 160], d = [80, 110], f = [2, 2], wall = P.STONE * 4 + 3,    roof = P.ASPHALT * 4 + 3,    shape = R.FLAT,  m2 = 0.0},
	"logistics_shed": {w = [100, 140], d = [60, 80], f = [2, 2], wall = P.SLATE * 4 + 3,     roof = P.ASPHALT * 4 + 3,    shape = R.FLAT,  m2 = 0.0},
	"museum":         {w = [40, 70], d = [40, 60], f = [2, 3],  wall = P.MARBLE,             roof = P.GLASS * 4 + 3,      shape = R.FLAT,  m2 = 0.0},
	# --- open spaces & misc (floors 0 = paved / green slab) -------------------------------
	"plaza":          {w = [40, 60], d = [40, 60], f = [0, 0],  wall = P.ROAD * 4 + 3,       roof = P.ROAD * 4 + 3,       shape = R.FLAT,  m2 = 0.0},
	"garden":         {w = [40, 80], d = [40, 80], f = [0, 0],  wall = P.FOREST * 4 + 3,     roof = P.GRASS * 4 + 3,      shape = R.FLAT,  m2 = 0.0},
	"park":           {w = [80, 160], d = [80, 160], f = [0, 0], wall = P.FOREST * 4 + 2,    roof = P.GRASS * 4 + 2,      shape = R.FLAT,  m2 = 0.0},
	"ruin":           {w = [6, 9],   d = [8, 12],  f = [1, 1],  wall = P.STONE * 4 + 1,      roof = P.EARTH * 4 + 1,      shape = R.FLAT,  m2 = 0.0},
	"tower":          {w = [8, 10],  d = [8, 10],  f = [3, 3],  wall = P.STONE * 4 + 1,      roof = P.STONE * 4 + 0,      shape = R.FLAT,  m2 = 0.0},
}


static func get_type(id: String) -> Dictionary:
	return T[id]


static func is_housing(id: String) -> bool:
	return T[id].m2 > 0.0


static func varies(t: Dictionary) -> bool:
	return t.get("vary", t.m2 > 0.0)
