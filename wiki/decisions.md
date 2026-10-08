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
- 16-colour fixed palette (`core/palette.gd`), flat shading.
- Houses ~20–32 vertices (box + gable roof); landmarks may use more (box + roof + tower + spire).

## Not yet decided
- Lot subdivision of whole blocks (Townscaper-style relaxed grid inside blocks) instead of frontage placement.
- Persisting player edits as diffs over the generated history.
