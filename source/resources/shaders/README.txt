Shader assets

chromatic_aberration.fs
  Retained as an unused legacy asset. It is no longer loaded by source/app.d;
  the game render path draws the UI without chromatic-aberration post-processing
  so text and interface edges remain crisp.

main_menu.fs
  Legacy menu shader asset. The current menu background is drawn with raylib
  2D primitives in game/presentation/rendering/menu_background.d; this shader
  is not currently loaded by the app.

gameplay_background.fs
  Animated midnight-purple gameplay background with thin luminous white bands,
  cyan/magenta fractal filaments, soft glow, and slow sway. Loaded by
  game/presentation/rendering/menu_background.d for non-menu gameplay screens.

Gameplay shader rendering note
  The background is drawn as a textured full-screen quad using an owned 1x1
  white texture, not as an untextured DrawRectangle shape. The shader depends on
  fragTexCoord spanning 0..1; untextured shape primitives may not provide a
  varying UV range on some backends, resulting in a flat-looking output.
