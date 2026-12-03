module settings_screen;

// Edits GameSettings and returns window actions for app.d to apply.

import raylib;
import colors : UI_CYAN, UI_CYAN_DARK, UI_MAGENTA, UI_MAGENTA_DARK, UI_BLACK, UI_WHITE;
import audio;
import display;
import game_settings;
import std.string : toStringz;

struct SettingsResult
{
    bool back;
    bool toggleFullscreen;   // switch fullscreen on/off right now
    bool refitWindow;        // re-apply the chosen window size right now
}

private enum float PANEL_W = 560.0f;
private enum float ROW_H = 56.0f;
private enum float ROW_GAP = 14.0f;
private enum float TEXT_SIZE = 30.0f;

SettingsResult drawSettingsScreen(ref GameSettings config, Font titleFont, Font bodyFont)
{
    SettingsResult result;

    Vector2 mouse = GetMousePosition();
    bool clicked = IsMouseButtonPressed(MouseButton.MOUSE_BUTTON_LEFT);
    bool fullscreen = IsWindowFullscreen();

    float x = (VIRTUAL_WIDTH - PANEL_W) / 2.0f;

    // Title, centered.
    const float titleSize = 70.0f;
    Vector2 titleExtent = MeasureTextEx(titleFont, "SETTINGS", titleSize, 2.0f);
    DrawTextEx(titleFont, "SETTINGS", Vector2((VIRTUAL_WIDTH - titleExtent.x) / 2.0f, 90.0f),
               titleSize, 2.0f, UI_CYAN);

    float y = 210.0f;

    // Fullscreen right now (same as F11).
    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Fullscreen (F11)",
                fullscreen ? "On" : "Off", true, mouse, clicked))
        result.toggleFullscreen = true;
    y += ROW_H + ROW_GAP;

    // Whether the game opens fullscreen next time. Off by default.
    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Start in fullscreen",
                config.startFullscreen ? "Yes" : "No", true, mouse, clicked))
        config.startFullscreen = !config.startFullscreen;
    y += ROW_H + ROW_GAP;

    // Windowed size: fit the monitor, or the game's own size.
    string sizeText = "Fit to screen";
    if (config.windowSize == WindowSize.ACTUAL)
        sizeText = "Default (1600 x 900)";

    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Window size", sizeText, true, mouse, clicked))
    {
        if (config.windowSize == WindowSize.FIT_SCREEN)
            config.windowSize = WindowSize.ACTUAL;
        else
            config.windowSize = WindowSize.FIT_SCREEN;
    }
    y += ROW_H + ROW_GAP;

    // Snap a window you've dragged or resized back to the chosen size.
    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Re-fit window now", "Apply", !fullscreen, mouse, clicked))
        result.refitWindow = true;
    y += ROW_H + ROW_GAP;

    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Frame rate",
                config.targetFps == 60 ? "60 FPS" : "30 FPS", true, mouse, clicked))
        config.targetFps = config.targetFps == 60 ? 30 : 60;
    y += ROW_H + ROW_GAP;

    if (drawRow(bodyFont, Rectangle(x, y, PANEL_W, ROW_H), "Show FPS",
                config.showFps ? "On" : "Off", true, mouse, clicked))
        config.showFps = !config.showFps;
    y += ROW_H + ROW_GAP + 10.0f;

    Rectangle backArea = Rectangle(x, y, PANEL_W, ROW_H);
    bool backHovered = CheckCollisionPointRec(mouse, backArea);
    DrawRectangleRec(backArea, UI_BLACK);
    DrawRectangleLinesEx(backArea, 2.0f, backHovered ? UI_CYAN : UI_WHITE);

    Vector2 backExtent = MeasureTextEx(bodyFont, "Back", TEXT_SIZE, 1.0f);
    DrawTextEx(bodyFont, "Back",
               Vector2(x + (PANEL_W - backExtent.x) / 2.0f, y + (ROW_H - TEXT_SIZE) / 2.0f - 1.0f),
               TEXT_SIZE, 1.0f, Colors.RAYWHITE);

    if (backHovered && clicked)
    {
        playButtonClick();
        result.back = true;
    }

    const string note = "Settings are saved in settings.cfg. Esc goes back.";
    Vector2 noteExtent = MeasureTextEx(bodyFont, note.toStringz, 22.0f, 1.0f);
    DrawTextEx(bodyFont, note.toStringz,
               Vector2((VIRTUAL_WIDTH - noteExtent.x) / 2.0f, y + ROW_H + 24.0f),
               22.0f, 1.0f, Color(222, 233, 246, 255));

    return result;
}

// Draw a settings row; return true when clicked.

private bool drawRow(Font font, Rectangle area, string label, string value,
                     bool enabled, Vector2 mouse, bool clicked)
{
    bool hovered = enabled && CheckCollisionPointRec(mouse, area);

    Color fill = UI_BLACK;

    Color textColor = Colors.RAYWHITE;
    if (!enabled)
        textColor = Color(222, 233, 246, 255);

    DrawRectangleRec(area, fill);
    DrawRectangleLinesEx(area, 1.5f, hovered ? UI_CYAN : UI_WHITE);

    float textY = area.y + (area.height - TEXT_SIZE) / 2.0f - 1.0f;
    DrawTextEx(font, label.toStringz, Vector2(area.x + 20.0f, textY), TEXT_SIZE, 1.0f, textColor);

    Vector2 valueExtent = MeasureTextEx(font, value.toStringz, TEXT_SIZE, 1.0f);
    DrawTextEx(font, value.toStringz, Vector2(area.x + area.width - 20.0f - valueExtent.x, textY),
               TEXT_SIZE, 1.0f, enabled ? Colors.GOLD : Color(222, 233, 246, 255));

    bool wasClicked = hovered && clicked;
    if (wasClicked)
        playButtonClick();

    return wasClicked;
}
