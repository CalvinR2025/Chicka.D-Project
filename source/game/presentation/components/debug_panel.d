module debug_panel;

// Developer-only debug controls, opened from the pause menu.

import raylib;
import colors : UI_CYAN, UI_CYAN_DARK, UI_MAGENTA, UI_MAGENTA_DARK, UI_BLACK, UI_WHITE;
import food;
import game_logic;
import devtools;
import layout;
import widgets;
import bird_anim;
import game_screen_state;
import std.format : format;

void drawDebugPanel(ref GameState state, ref GameScreenState ui, Vector2 mouse, bool clicked)
{
    float x = DEBUG_X;
    float y = 60.0f;
    const float rowH = 34.0f;
    const float h = 30.0f;

    drawText("DEBUG", x, y, 20.0f, Colors.GOLD);
    y += 26.0f;
    drawText(format("Seed: %d", state.seed), x, y, 16.0f, Colors.LIGHTGRAY);
    y += 24.0f;

    // Redeal using the same seed.
    // Keep the current run state.
    Rectangle replay = Rectangle(x, y, 82.0f, h);
    Rectangle nextSeed = Rectangle(x + 88.0f, y, 82.0f, h);
    if (drawButton(replay, "Replay", true, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        restartRound(state, state.seed);
    if (drawButton(nextSeed, "Next Seed", true, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        restartRound(state, state.seed + 1);
    y += rowH + 2.0f;

    bool placing = state.phase == Phase.PLACING;
    bool flying = state.phase == Phase.RESOLVING;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Auto Feeders", placing, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        autoPlaceFeeders(state);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Re-scatter Food", flying, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        rescatterFood(state);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Clear Food", true, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        clearAllFood(state);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Auto Birds", placing, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        autoPlaceBirds(state);
    y += rowH;

    bool canSwap = placing && state.selectedCard >= 0;
    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Swap Selected Bird", canSwap, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        swapSelectedCard(state);
    y += rowH;

    // Food brush: left click a tile to add food, right click to remove.
    if (drawButton(Rectangle(x, y, DEBUG_W, h), ui.brushOn ? "Food Brush: On" : "Food Brush: Off", true, mouse, clicked,
                   ui.brushOn ? UI_MAGENTA_DARK : Colors.DARKGRAY, Colors.GRAY, 15.0f))
        ui.brushOn = !ui.brushOn;
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), format("Brush: %s", foodName(ui.brushType)), true, mouse, clicked,
                   Colors.DARKGRAY, Colors.GRAY, 15.0f))
        ui.brushType = cast(FoodType) ((cast(int) ui.brushType + 1) % cast(int) FOOD_TYPE_COUNT);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), ui.showCellNumbers ? "Cell Numbers: On" : "Cell Numbers: Off", true, mouse, clicked,
                   ui.showCellNumbers ? UI_MAGENTA_DARK : Colors.DARKGRAY, Colors.GRAY, 15.0f))
        ui.showCellNumbers = !ui.showCellNumbers;
    y += rowH;

    // Flow shortcuts for testing.
    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Finish Pass", flying, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        resolvePass(state);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "+5 Eggs", true, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
        addEggs(state, 5);
    y += rowH;

    if (drawButton(Rectangle(x, y, DEBUG_W, h), "Skip to Shop", true, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 15.0f))
    {
        ui.autoPlay = false;
        skipToShop(state);
        snapBirdAnimations(state);
    }
    y += rowH + 4.0f;

    // Example modifiers from rules.d.
    drawText("RULE EFFECTS (DEBUG)", x, y, 17.0f, Colors.GOLD);
    y += 24.0f;

    for (int i = 0; i < exampleRuleCount(); i++)
    {
        bool active = exampleRuleActive(state, i);
        string label = format("%s %s", active ? "[x]" : "[ ]", exampleRuleName(i));

        if (drawButton(Rectangle(x, y, DEBUG_W, 28.0f), label, true, mouse, clicked,
                       active ? UI_MAGENTA_DARK : Colors.DARKGRAY, Colors.GRAY, 15.0f))
            toggleExampleRule(state, i);
        y += 31.0f;
    }

    drawLines(["Brush: click adds food,", "right click removes."], x, y + 8.0f, 13.0f, Colors.GRAY);
}
