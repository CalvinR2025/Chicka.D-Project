module game_screen;

// Draw the game view and return menu actions to app.d.

import raylib;
import colors : UI_CYAN, UI_CYAN_DARK, UI_MAGENTA_DARK, UI_BLACK, withAlpha;
import game_logic;
import layout;
import widgets;
import icons;
import bird_anim;
import game_screen_state;
import shop_screen;
import campaign_screens;
import hand_view;
import info_panel;
import board_view;
import bird_view;
import nest_view : NestTip, drawNests, drawHoveredNestPath;
import display : VIRTUAL_WIDTH, VIRTUAL_HEIGHT;
import menu_background : drawGameplayBackground;
import log_view;
import debug_panel;
import std.format : format;

private enum float AUTO_STEP_DELAY = 0.30f;

enum GameScreenAction
{
    NONE,
    BACK_TO_MENU,
    OPEN_SETTINGS,
    TOGGLE_FULLSCREEN
}

GameScreenAction drawGameScreen(ref GameState state, ref GameScreenState ui, Font font, IconSet icons)
{
    setUiFont(font);
    setUiIcons(icons);
    drawGameplayBackground();

    Vector2 mouse = GetMousePosition();
    bool clicked = IsMouseButtonPressed(MouseButton.MOUSE_BUTTON_LEFT);
    bool rightClicked = IsMouseButtonPressed(MouseButton.MOUSE_BUTTON_RIGHT);
    float dt = GetFrameTime();

    // Escape/P opens the same pause overlay as the on-screen control.
    if (IsKeyPressed(KeyboardKey.KEY_ESCAPE) || IsKeyPressed(KeyboardKey.KEY_P))
        ui.pauseOpen = !ui.pauseOpen;

    if (ui.pauseOpen)
        return drawPauseMenu(state, ui, mouse, clicked);

    if (state.run.campaign.screen != CampaignScreen.NONE)
    {
        drawCampaignScreen(state, mouse, clicked);
        return GameScreenAction.NONE;
    }

    updateBirdAnimations(state, dt);

    if (state.phase != Phase.RESOLVING)
        ui.autoPlay = false;

    if (ui.autoPlay && !anyBirdAnimating(state))
    {
        ui.autoTimer += dt;
        if (ui.autoTimer >= AUTO_STEP_DELAY)
        {
            resolveNextTurn(state);
            ui.autoTimer = 0.0f;
        }
    }
    else if (!ui.autoPlay)
    {
        ui.autoTimer = 0.0f;
    }

    int next = -1;
    if (state.phase == Phase.RESOLVING)
        next = nextBirdIndex(state);

    ui.hoveredBird = -1;

    drawPhaseStepper(state);
    if (drawButton(Rectangle(18.0f, 16.0f, 128.0f, 38.0f), "Pause  [Esc]", true,
                   mouse, clicked, Colors.DARKGRAY, UI_CYAN_DARK, 17.0f))
    {
        ui.pauseOpen = true;
        return drawPauseMenu(state, ui, mouse, clicked);
    }

    string flockLabel = format("Flock (%d)", flockSize(state.run));
    if (drawButton(Rectangle(190.0f, 70.0f, 132.0f, 34.0f), ui.flockOpen ? "Back to Game" : flockLabel,
                   true, mouse, clicked, UI_CYAN_DARK, UI_CYAN, 16.0f))
        ui.flockOpen = !ui.flockOpen;

    if (ui.flockOpen)
    {
        drawFlock(state, ui, mouse, clicked);
        if (ui.debugOpen)
            drawDebugPanel(state, ui, mouse, clicked);
        return GameScreenAction.NONE;
    }

    if (state.phase == Phase.RESULTS || state.phase == Phase.SHOP)
        drawRunSummary(state);
    else
        drawHand(state, mouse, clicked);

    if (state.phase == Phase.SHOP)
        drawShop(state, mouse, clicked);
    else
    {
        drawInfoPanel(state, ui, mouse, clicked, next);
        // Board, bottom to top: cells -> food -> paths -> feeders -> nests -> birds.
        drawGridCells(state, ui, mouse, clicked, rightClicked);
        drawStacks(state);
        drawFlightPaths(state, ui, next);
        drawFeeders(state);
        NestTip nestTip = drawNests(state, mouse, clicked, next);
        drawBirdTokens(state, ui, mouse, next);
        drawHoveredNestPath(state, mouse);
        if (nestTip.visible)
            drawBirdTooltip(nestTip.kind, nestTip.lines, mouse, VIRTUAL_WIDTH, VIRTUAL_HEIGHT);
        drawLog(state);
    }

    if (state.phase != Phase.SHOP)
        drawRunInventory(state);

    if (ui.debugOpen)
        drawDebugPanel(state, ui, mouse, clicked);

    return GameScreenAction.NONE;
}

private GameScreenAction drawPauseMenu(ref GameState state, ref GameScreenState ui,
                                       Vector2 mouse, bool clicked)
{
    DrawRectangle(0, 0, VIRTUAL_WIDTH, VIRTUAL_HEIGHT, withAlpha(Colors.BLACK, 205));

    Rectangle panel = Rectangle((VIRTUAL_WIDTH - 520.0f) / 2.0f, 180.0f, 520.0f, 560.0f);
    DrawRectangleRec(panel, UI_BLACK);
    DrawRectangleLinesEx(panel, 2.0f, UI_CYAN);
    drawTextCentered("PAUSED", panel.x + panel.width / 2.0f, panel.y + 34.0f, 36.0f, UI_CYAN);
    drawTextCentered("Game paused", panel.x + panel.width / 2.0f, panel.y + 82.0f, 17.0f, Colors.LIGHTGRAY);

    float x = panel.x + 60.0f;
    float width = panel.width - 120.0f;
    float y = panel.y + 130.0f;
    const float h = 48.0f;
    const float gap = 13.0f;

    if (drawButton(Rectangle(x, y, width, h), "Resume", true, mouse, clicked,
                   UI_CYAN_DARK, UI_CYAN, 21.0f))
    {
        ui.pauseOpen = false;
        return GameScreenAction.NONE;
    }
    y += h + gap;

    if (drawButton(Rectangle(x, y, width, h), "Settings", true, mouse, clicked,
                   Colors.DARKGRAY, Colors.GRAY, 20.0f))
    {
        ui.pauseOpen = false;
        return GameScreenAction.OPEN_SETTINGS;
    }
    y += h + gap;

    string fullscreenLabel = IsWindowFullscreen() ? "Exit Fullscreen" : "Fullscreen";
    if (drawButton(Rectangle(x, y, width, h), fullscreenLabel, true, mouse, clicked,
                   Colors.DARKGRAY, Colors.GRAY, 20.0f))
    {
        ui.pauseOpen = false;
        return GameScreenAction.TOGGLE_FULLSCREEN;
    }
    y += h + gap;

    string debugLabel = ui.debugOpen ? "Debug: On" : "Debug: Off";
    if (drawButton(Rectangle(x, y, width, h), debugLabel, true, mouse, clicked,
                   ui.debugOpen ? UI_MAGENTA_DARK : Colors.DARKGRAY, Colors.GRAY, 20.0f))
    {
        ui.debugOpen = !ui.debugOpen;
        ui.pauseOpen = false;
        return GameScreenAction.NONE;
    }
    y += h + gap;

    if (drawButton(Rectangle(x, y, width, h), "New Game", true, mouse, clicked,
                   Colors.DARKGRAY, Colors.GRAY, 20.0f))
    {
        newGame(state);
        ui = GameScreenState.init;
        return GameScreenAction.NONE;
    }
    y += h + gap;

    if (drawButton(Rectangle(x, y, width, h), "Back to Menu", true, mouse, clicked,
                   UI_MAGENTA_DARK, UI_MAGENTA_DARK, 20.0f))
    {
        ui.pauseOpen = false;
        return GameScreenAction.BACK_TO_MENU;
    }

    return GameScreenAction.NONE;
}

// Current round phase, displayed as a compact progress indicator.
private void drawPhaseStepper(ref GameState state)
{
    const string[4] names = ["Place", "Flight", "Results", "Shop"];
    int current = cast(int) state.phase;

    float startX = (VIRTUAL_WIDTH - (94.0f + 3.0f * 96.0f)) / 2.0f;
    for (int i = 0; i < 4; i++)
    {
        Rectangle chip = Rectangle(startX + i * 96.0f, PHASE_STEPPER_Y, 94.0f, PHASE_STEPPER_H);

        Color fill = Colors.DARKGRAY;
        Color textColor = Colors.GRAY;
        if (i == current)
        {
            fill = UI_CYAN_DARK;
            textColor = Colors.RAYWHITE;
        }
        else if (i < current)
        {
            fill = UI_MAGENTA_DARK;
            textColor = Colors.RAYWHITE;
        }

        DrawRectangleRec(chip, fill);
        drawTextCentered(format("%d %s", i + 1, names[i]), chip.x + chip.width / 2.0f,
                         chip.y + 5.0f, 15.0f, textColor);
    }
}
