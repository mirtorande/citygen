# Design decisions

Log of design decisions and the reasons behind them. Update this page whenever a decision is made or changed.

## Engine: Godot 4 (GDScript)
- Chosen over Vulkan + GLFW: the prototype is mostly UI (sliders, timeline, event log, inspector, wiki) and generation logic; Godot gives all of it for free.
- The generator (`core/`) does not depend on rendering, so it can be ported to C++ / GDExtension if speed ever becomes a problem.

## History is append-only
- Buildings and streets are never deleted: they get `removed = year`. Changes of use or height are new **versions** with a note.
- Consequence: the timeline scrubs both ways for free, and each building's history is its "palimpsest tag".

## Timeline filtering on the GPU
- All versions of all buildings live in one mesh; `CUSTOM0` holds the lifespan and the shader hides the rest.
- Scrubbing changes one uniform: no rebuild, no stutter.

## Eras are operators, not styles
- An era does not just restyle the city: it **rewrites** what it inherits (repurpose, demolish, cut through, build over).
- The era table (`core/eras.gd`) is data; structural operators are code (`core/era_ops*.gd`), one `enter_<id>` and `tick_<id>` per era.
- Era sequence follows Mumford, *The City in History* (1961), extended past 1961 with deindustrialisation and the contemporary city.

## Forces
- Three scalars (mercantile, political, religious), user bias + era bias + noise.
- They drive probabilities (what gets built) and thresholds (macellum only if M > 0.35, bastions if P > 0.55, Via dell'Impero if P > 0.5).

## Determinism
- Everything is a function of the seed and the parameters. All randomness goes through the generator's `RandomNumberGenerator` (`Array.shuffle()` is forbidden: it uses the global RNG).

## Low-poly look
- 64-colour fixed palette (`core/palette.gd`): 16 material families × 4 shades, index = family × 4 + shade. Moved up from 16 colours so that facades, roofs and fields can vary within a material without breaking the limited-palette look.
- Flat shading. Houses ~20–32 vertices (prism + gable roof); landmarks may use more (prism + roof + tower + spire).
- 16×16 pixel-art patterns that store palette *shade steps* and fixed palette indices, not colours: surfaces get texture (windows, tiles, bricks, furrows) and every pixel stays inside the 64-colour palette. No mipmaps (they would average codes); the shader drops the pattern when a texel gets smaller than ~1.5 pixels.

## Lots: relaxed grid for organic eras, rectangles for planned ones
- Organic eras (village → baroque) build houses on cells of a Townscaper-style relaxed quad grid (after Oskar Stålberg): irregular but "almost square" cells give medieval lot patterns without hand-made rules.
- The grid is a fixed cadastre generated once from the seed: streets grow over it, lots are the first row of cells along each street, fronts snapped to the street edge. Planned eras (Roman colonia, commercial grid, Coketown, modern) keep rectangular lots: their geometry is the point.
- Relaxation is clamped by fixed boundary vertices and checked by a test (no folded or tiny cells).
- Palazzi and convents are built on merged cells, chosen by geometry (cell centres inside a street-aligned rectangle) rather than by walking the quad mesh: the relaxed grid's 3- and 5-valent vertices make topological walks fold onto themselves. Courtyards (cortile, cloister) are the cells more than one cell from the block's sides; a convent also reserves the cells in front as its preaching square.

## Water
- Streets may cross the river (bridges, quays) but never the sea: every street sample, widened by half the street width, is checked against the coastline. Sea-side wall and ring-road segments are simply not built. Covered by a test on a coastal seed.

## UI scale
- `+` / `−` (keys or buttons) change the window's content scale in steps from 75 % to 200 %, saved in `user://settings.cfg`. The left panel scrolls and the timeline spans the full width so both stay usable at large sizes.

## Distribution
- macOS export preset (universal binary, ad-hoc signature, bundle id `com.mirto.citygen`): runs on this Mac; other Macs need a Developer ID signature and notarization.
- The wiki is plain Markdown read at runtime, so it must be listed in the preset's include filter (non-resource files are not exported by default).

## Not yet decided
- Persisting player edits as diffs over the generated history.
