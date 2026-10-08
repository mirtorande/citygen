# How the generator works

The city is **simulated forward in 10-year steps** from the founding (1000 BC) to today. Nothing is ever deleted: every building and street stores a lifespan *[built, removed)* and every building keeps a list of **versions** (use, floors, materials, note, era). The timeline slider only filters by year.

## One step
- **Forces** (mercantile M, political P, religious R) drift towards *user bias + era bias*, with noise.
- **Population** follows a logistic curve towards the era capacity, scaled by the forces.
- **Events**: fires, floods, earthquakes, sacks, plagues (1348, 1630), aerial bombing (1940s).
- **Era tick**: landmarks with probability proportional to the forces (churches ∝ R, palazzi ∝ P+M, guild halls ∝ M…).
- **Housing balance**: if residents > housing capacity, build homes (era typologies) along streets or add floors inside the walls; if there is too much housing, abandon some → ruins → quarried for spolia.

## Era change
Each era has an **enter operator** that rewrites the inherited city: Roman grid over the Greek town, temples into churches, amphitheater into a ring of houses, cathedral on the early church, Via Nuova through the medieval fabric, walls into boulevards, factories into museums.

## Growth styles
- **organic**: short lanes branching from existing streets at irregular angles.
- **grid**: segments snapped to a lattice (Roman 72 m, modern 90 m).
- **suburban**: bent loops off arterials, houses with setbacks.

## Lots
- **Relaxed grid (organic eras: village → baroque)**: a Townscaper-style cadastre (`core/cadastre.gd`) covers the 700 m around the founding point. Hexagonal triangular lattice (14 m) → random pairs of triangles merged into quads → every face subdivided into quads → each quad pulled towards a square of its own size and orientation (14 iterations, boundary fixed). Cells are ~6.5 m: one house front.
- A house lot is the first-row cell along a street plus 0–2 cells behind it (depth from the typology); its front vertices are snapped onto the street edge, so fronts are continuous while side and back boundaries stay irregular. Cells deeper inside the block stay free: gardens and courtyards.
- **Rectangles (planned eras: Roman, commercial grid, industrial, modern)**: lots placed contiguously along the street from a per-side cursor; suburban types with setbacks at random points.
- **Merged cells (palazzi, convents)**: in the organic eras a palazzo takes every cell whose centre falls in a street-aligned rectangle (~20–28 × 20–26 m), front snapped to the street; cells more than one cell inside are left open as the **cortile**. A mendicant convent does the same at the outer edge of the walled town (~28–34 × 28 m) with a **cloister**, plus the first 14 m in front as its **preaching square**, and a bell tower. Selecting cells by geometry rather than walking the mesh copes with the grid's irregular vertices; each cell gets its own gable whose ridge follows the nearest side of the block. Where there is no cadastre, palazzi fall back to rectangles that demolish the houses they cover; churches and insulae always use rectangles.
- *Show cadastre* in the View panel draws the grid.

## Rendering
Three meshes (terrain, streets, buildings) with one shader. Each vertex stores *(from_year, to_year, building_id, era_code)* in `CUSTOM0`; the shader collapses what is not standing in the selected year. Buildings are prisms on rectangular or quad footprints (or several quads for merged cells) with flat, gable, dome or spire roofs: ~20–32 vertices per house, landmarks more.

**16×16 patterns** (`rendering/patterns.gd`): 20 procedural pixel-art tiles in a texture array — plaster facade with windows and green shutters, brick with windows, ashlar with slits, colonnade (marble), planks, curtain wall, roof tiles, thatch, slate, metal seams, flat roof, grass, furrowed fields, tree crowns, water ripples, paving, asphalt, earth. A texel holds a shade step (−1/0/+1) inside the surface's material family or a fixed palette index (windows, shutters), so every pixel is still one of the 64 colours. Walls tile one storey (3.2 m) from ground level, roofs follow the slope, streets run along their axis. Far away (a texel smaller than ~1.5 pixels) the plain colour is used, to avoid moiré.

Colours come from a fixed **64-colour palette**: 16 material families × 4 shades (`core/palette.gd`). Each typology names a precise colour (marble temples, travertine churches and stations, brick insulae and factories, lead domes on baths and baroque churches, Brunelleschi-red cathedral dome, glass towers). Housing, warehouses and factories shift by ±1 shade per building, and 30 % of plaster houses are ochre, so a row of houses has different facades; a building keeps its colours across versions of the same material, and a ruin keeps its material at the darkest shade. Streets go from dirt to paving (dark lanes, light main axes and pedestrian zones) to asphalt (dark motorways, light local roads); the terrain has shaded fields, bare steep slopes, beaches, shallows and deep sea.

## Code map
- `core/generator.gd`: loop, spatial hashes, placement, demolition, versions.
- `core/eras.gd`: era table + generic growth.
- `core/era_ops*.gd`: era operators and events.
- `core/cadastre.gd`: relaxed quad grid and lot extraction.
- `core/typologies.gd`: building types.
- `rendering/`: meshes, shader, camera.

## Running
- Viewer: `godot --path citygen` (or open `citygen/project.godot` in the editor and press F5).
- Tests: `godot --headless --path citygen -s res://tests/run_tests.gd` (determinism, lifespans, every era simulated, palimpsest survivors).
- UI size: `+` / `−` keys or the buttons in the left panel (75–200 %, saved in `user://settings.cfg`).
- Export (macOS, universal, ad-hoc signed): `godot --headless --path citygen --export-release "macOS" export/CityGen.zip`. The preset packs the wiki Markdown (`wiki/*.md`, `wiki/eras/*.md`) and leaves out `tests/`.