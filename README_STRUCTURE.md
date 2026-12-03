# ChickaD — Engine and game source layout

The project is organized so ChickaD can become the first game built on a reusable 2D engine.

## Top level

- `source/app.d` — application entry point and engine/game composition root.
- `source/engine/` — target home for reusable runtime systems. See its README before extracting code.
- `source/game/` — ChickaD-specific rules, state, mechanics, audio and presentation.
- `source/resources/` — runtime assets shared by the current application.
- `docs/ARCHITECTURE.md` — dependency direction and current gameplay rules.

## ChickaD game modules

- `game/entities/` — bird cards (including predatory species), feeders, food and shop items.
- `game/board/` — grid and nest geometry.
- `game/state/` — authoritative game state and rule-hook context.
- `game/mechanics/` — feeding, placement, hunts, turn order and resolution.
- `game/rules/` — bird behaviour and gameplay modifiers.
- `game/economy/` — shop and purchase logic.
- `game/presentation/screens/` — main menu, game, settings and shop screens.
- `game/presentation/components/` — board, bird, nest, panel, log and widget drawing.
- `game/presentation/rendering/` — colors, layout, icons, display and resource loading.
- `game/presentation/animation/` — bird movement animations.
- `game/presentation/state/` — UI-only state.
- `game/audio/` — current ChickaD-specific audio wiring.
- `game/config/` — player settings.
- `game/development/` — debugging and test-support utilities.

## Engine extraction rule

The engine must not import `game/` modules. Move code into `source/engine/` only when it is independent of ChickaD and reusable by another game. Keep ChickaD's birds (including Hawks and Eagles), food, scoring, hunting rules, shop and game-specific screens under `source/game/`.

## Runtime assets

Assets remain in `source/resources/` because the existing loaders use relative paths. The app loads the chromatic-aberration post-process shader from `source/resources/shaders/`.

### UI readability

The gameplay canvas is 1600x900, with separate hand, board, right-status, and bottom collectible regions. Shared gameplay text has been scaled up by six points with a 21 px minimum, contrast has been strengthened, and text is rendered without chromatic aberration. The Trinket and Birder shelves span most of the bottom of the canvas.

## Current content systems

- The shop has eight slots; slot eight offers one unowned Trinket or Birder. Slot seven unlocks after the six standard offers and slot eight are purchased, then remains unlocked for the run.
- Bird paths span five to nine grid cells depending on species and nest position. All birds move one cell per action; initiative determines order.
- Flowers spawn naturally as grid resources. Eggs are stored at the nests where birds lay them; Crows can raid another nest when their flight path crosses its edge tile. Specialized feeders include Hummingbird Feeder, Bug Catcher, Berry Bush, and Dense Feeder.
- The starter collection includes Raven, Crow, Hummingbird, Vulture, five Trinkets, and eight Birders. See `docs/ARCHITECTURE.md` for current effects and balancing values.
