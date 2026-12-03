module main_menu;

import raylib;
import colors : UI_CYAN, UI_CYAN_DARK, UI_MAGENTA, UI_MAGENTA_DARK, UI_BLACK, UI_WHITE;
import audio;
import display;
import menu_background;
import std.string : toStringz;

enum MenuAction
{
    NONE,
    PLAY,
    SETTINGS,
    EXIT
}

// Draw a centered button label.
private void drawCenteredButtonLabel(
    Font font,
    string label,
    Rectangle area,
    float fontSize,
    float spacing
)
{
    Vector2 textSize = MeasureTextEx(font, label.toStringz, fontSize, spacing);

    DrawTextEx(
        font,
        label.toStringz,
        Vector2(
            area.x + (area.width - textSize.x) / 2.0f,
            area.y + (area.height - textSize.y) / 2.0f
        ),
        fontSize,
        spacing,
        Colors.RAYWHITE
    );
}

// Return the selected menu action, if any.
MenuAction drawMainMenu(Font customFont)
{
    const float titleFontSize = 110.0f;
    const float subheaderFontSize = 36.0f;
    const float buttonFontSize = 31.0f;
    const float buttonSpacing = 2.0f;

    // Draw the animated treetop background.
    drawMenuBackground();

    // Center the title using its rendered width.

    const string title = "Chicka.D";
    Vector2 titleSize = MeasureTextEx(customFont, title.toStringz, titleFontSize, 2.5f);

    DrawTextEx(
        customFont,
        title.toStringz,
        Vector2((VIRTUAL_WIDTH - titleSize.x) / 2.0f, 170.0f),
        titleFontSize,
        2.5f,
        UI_CYAN
    );

    const string subtitle = "ChickaDeeDeeDee!";
    Vector2 subtitleSize = MeasureTextEx(customFont, subtitle.toStringz, subheaderFontSize, 2.0f);

    DrawTextEx(
        customFont,
        subtitle.toStringz,
        Vector2((VIRTUAL_WIDTH - subtitleSize.x) / 2.0f, 295.0f),
        subheaderFontSize,
        2.0f,
        Colors.RAYWHITE
    );

    // Keep menu buttons centered and evenly spaced.
    const float buttonWidth = 320.0f;
    const float buttonHeight = 68.0f;
    const float buttonX = (VIRTUAL_WIDTH - buttonWidth) / 2.0f;

    Rectangle playButton = Rectangle(buttonX, 425.0f, buttonWidth, buttonHeight);
    Rectangle settingsButton = Rectangle(buttonX, 525.0f, buttonWidth, buttonHeight);
    Rectangle exitButton = Rectangle(buttonX, 625.0f, buttonWidth, buttonHeight);

    Vector2 mousePosition = GetMousePosition();

    bool playHovered = CheckCollisionPointRec(mousePosition, playButton);
    bool settingsHovered = CheckCollisionPointRec(mousePosition, settingsButton);
    bool exitHovered = CheckCollisionPointRec(mousePosition, exitButton);

    DrawRectangleRec(playButton, UI_BLACK);
    DrawRectangleLinesEx(playButton, 2.0f, playHovered ? UI_CYAN : UI_WHITE);
    drawCenteredButtonLabel(customFont, "Play", playButton, buttonFontSize, buttonSpacing);

    DrawRectangleRec(settingsButton, UI_BLACK);
    DrawRectangleLinesEx(settingsButton, 2.0f, settingsHovered ? UI_MAGENTA : UI_WHITE);
    drawCenteredButtonLabel(customFont, "Settings", settingsButton, buttonFontSize, buttonSpacing);

    DrawRectangleRec(exitButton, UI_BLACK);
    DrawRectangleLinesEx(exitButton, 2.0f, exitHovered ? UI_CYAN : UI_WHITE);
    drawCenteredButtonLabel(customFont, "Exit", exitButton, buttonFontSize, buttonSpacing);

    // Handle button clicks.
    if (IsMouseButtonPressed(MouseButton.MOUSE_BUTTON_LEFT))
    {
        if (playHovered || settingsHovered || exitHovered)
            playMenuConfirm();

        if (playHovered)
            return MenuAction.PLAY;

        if (settingsHovered)
            return MenuAction.SETTINGS;

        if (exitHovered)
            return MenuAction.EXIT;
    }

    return MenuAction.NONE;
}
