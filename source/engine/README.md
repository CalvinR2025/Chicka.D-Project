# Engine layer (target architecture)

This directory is intentionally a set of architectural boundaries, not a claim
that the current game code has already been extracted into a reusable engine.
ChickaD is currently the first game built on the project; its implementation
lives under `source/game/`.

## Intended responsibilities

- `core/`: application lifecycle, frame timing, engine services, event/message bus.
- `platform/`: window creation, OS integration, file dialogs, platform details.
- `graphics/`: renderer abstraction, cameras, draw commands, textures and shaders.
- `assets/`: asset IDs, loading, caching, lifetime and hot-reload policy.
- `audio/`: generic sound/music playback and audio resource management.
- `input/`: keyboard, mouse, controller state and action mapping.
- `scene/`: scene lifecycle, transitions, entity/component or object ownership.
- `ui/`: reusable UI primitives and layout, independent of ChickaD screens.
- `debug/`: engine diagnostics, profiling and developer overlays.

## Extraction rule

Move code here only when it can serve a second, unrelated game without knowing
about ChickaD's birds, feeders, nests, scoring, shop, or rules. Keep game-specific
policy and presentation under `source/game/`. Avoid adding empty framework
classes until a real second use case establishes their API.
