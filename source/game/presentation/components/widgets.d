module widgets;

// Shared UI drawing helpers. Call setUiFont() once per frame.

import raylib;
import audio;
import birds;
import colors;
import food : FoodType;
import icons;
import std.array : split;
import std.format : format;
import std.string : toStringz;

private Font uiFont;
private IconSet uiIcons;
private enum float TEXT_SPACING = 1.0f;
private enum float TEXT_SIZE_INCREASE = 6.0f;
private enum float MIN_UI_TEXT_SIZE = 18.0f;

private float readableTextSize(float size)
{
    float scaled = size + TEXT_SIZE_INCREASE;
    return scaled < MIN_UI_TEXT_SIZE ? MIN_UI_TEXT_SIZE : scaled;
}

private Color readableTextColor(Color color)
{
    if (color.r == Colors.GRAY.r && color.g == Colors.GRAY.g && color.b == Colors.GRAY.b)
        return UI_TEXT_MUTED;
    if (color.r == Colors.LIGHTGRAY.r && color.g == Colors.LIGHTGRAY.g && color.b == Colors.LIGHTGRAY.b)
        return UI_TEXT_SECONDARY;
    return color;
}

void setUiFont(Font font)
{
    uiFont = font;
}

void setUiIcons(IconSet icons)
{
    uiIcons = icons;
}

void drawText(string text, float x, float y, float size, Color color)
{
    float actualSize = readableTextSize(size);
    DrawTextEx(uiFont, text.toStringz, Vector2(x, y), actualSize, TEXT_SPACING, readableTextColor(color));
}

float textWidth(string text, float size)
{
    return MeasureTextEx(uiFont, text.toStringz, readableTextSize(size), TEXT_SPACING).x;
}

void drawTextCentered(string text, float centerX, float y, float size, Color color)
{
    drawText(text, centerX - textWidth(text, size) / 2.0f, y, size, color);
}

void drawTextRight(string text, float rightX, float y, float size, Color color)
{
    drawText(text, rightX - textWidth(text, size), y, size, color);
}

// Draw text inside a fixed rectangle, shrinking it when needed so labels never
// escape buttons, chips, or card titles. This deliberately bypasses the global
// minimum text size after fitting, while retaining the shared color treatment.
void drawTextFitted(string text, Rectangle area, float preferredSize,
                    float minimumSize, Color color, bool centered = true)
{
    float size = readableTextSize(preferredSize);
    if (minimumSize < 12.0f)
        minimumSize = 12.0f;
    float maxWidth = area.width - 12.0f;
    float maxHeight = area.height - 4.0f;
    if (maxWidth < 1.0f) maxWidth = area.width;
    if (maxHeight < 1.0f) maxHeight = area.height;

    Vector2 measured = MeasureTextEx(uiFont, text.toStringz, size, TEXT_SPACING);
    while (size > minimumSize && (measured.x > maxWidth || measured.y > maxHeight))
    {
        size -= 1.0f;
        measured = MeasureTextEx(uiFont, text.toStringz, size, TEXT_SPACING);
    }

    if (measured.x > maxWidth)
    {
        string clipped = text;
        while (clipped.length > 1)
        {
            size_t cutPoint = clipped.length - 1;
            // Remove the complete final UTF-8 code point, not just its last byte.
            while (cutPoint > 0 && (cast(ubyte) clipped[cutPoint] & 0xC0) == 0x80)
                cutPoint--;
            clipped = clipped[0 .. cutPoint];
            string candidate = clipped ~ "…";
            measured = MeasureTextEx(uiFont, candidate.toStringz, size, TEXT_SPACING);
            if (measured.x <= maxWidth)
            {
                text = candidate;
                break;
            }
        }
        measured = MeasureTextEx(uiFont, text.toStringz, size, TEXT_SPACING);
    }

    float x = centered ? area.x + (area.width - measured.x) / 2.0f : area.x + 6.0f;
    float y = area.y + (area.height - measured.y) / 2.0f;
    DrawTextEx(uiFont, text.toStringz, Vector2(x, y), size, TEXT_SPACING, readableTextColor(color));
}

void drawLines(const(string)[] lines, float x, float y, float size, Color color)
{
    float actualSize = readableTextSize(size);
    foreach (i, line; lines)
        drawText(line, x, y + cast(float) i * (actualSize + 2.0f), size, color);
}

// Splits text into lines no wider than maxWidth.
string[] wrapText(string text, float maxWidth, float size)
{
    string[] lines;
    string current = "";

    foreach (word; text.split())
    {
        string trial = word;
        if (current.length > 0)
            trial = current ~ " " ~ word;

        if (current.length > 0 && textWidth(trial, size) > maxWidth)
        {
            lines ~= current;
            current = word;
        }
        else
        {
            current = trial;
        }
    }

    if (current.length > 0)
        lines ~= current;

    return lines;
}

// Draw wrapped text into a fixed card/panel area. Font size is reduced as
// needed so longer bird abilities do not spill outside the card.
void drawParagraphFitted(string text, Rectangle area, float preferredSize,
                         float minimumSize, Color color, bool centered = false)
{
    float size = readableTextSize(preferredSize);
    if (minimumSize < 11.0f) minimumSize = 11.0f;
    string[] lines;
    while (true)
    {
        lines.length = 0;
        string current;
        foreach (word; text.split())
        {
            string trial = current.length == 0 ? word : current ~ " " ~ word;
            if (current.length > 0
                && MeasureTextEx(uiFont, trial.toStringz, size, TEXT_SPACING).x > area.width - 8.0f)
            {
                lines ~= current;
                current = word;
            }
            else
                current = trial;
        }
        if (current.length > 0) lines ~= current;
        float lineHeight = size + 2.0f;
        if (lines.length * lineHeight <= area.height || size <= minimumSize)
            break;
        size -= 1.0f;
        if (size < minimumSize) size = minimumSize;
    }

    float lineHeight = size + 2.0f;
    float y = area.y + (area.height - lines.length * lineHeight) / 2.0f;
    foreach (line; lines)
    {
        Vector2 measured = MeasureTextEx(uiFont, line.toStringz, size, TEXT_SPACING);
        float x = centered ? area.x + (area.width - measured.x) / 2.0f : area.x + 4.0f;
        DrawTextEx(uiFont, line.toStringz, Vector2(x, y), size, TEXT_SPACING, readableTextColor(color));
        y += lineHeight;
    }
}

// Draws wrapped text and returns the y position just below it.
float drawParagraph(string text, float x, float y, float maxWidth, float size, Color color)
{
    float actualSize = readableTextSize(size);
    foreach (line; wrapText(text, maxWidth, size))
    {
        drawText(line, x, y, size, color);
        y += actualSize + 2.0f;
    }
    return y;
}

// Draws a button and returns true if it was clicked this frame.
bool drawButton(Rectangle area, string label, bool enabled, Vector2 mouse,
                bool clicked, Color normal, Color hover, float fontSize)
{
    bool hovered = enabled && CheckCollisionPointRec(mouse, area);

    DrawRectangleRec(area, UI_BLACK);

    bool magentaAccent = normal.r == UI_MAGENTA.r || hover.r == UI_MAGENTA.r
        || normal.r == UI_MAGENTA_DARK.r || hover.r == UI_MAGENTA_DARK.r;
    bool cyanAccent = normal.g == UI_CYAN.g || hover.g == UI_CYAN.g
        || normal.g == UI_CYAN_DARK.g || hover.g == UI_CYAN_DARK.g;
    Color accent = magentaAccent ? UI_MAGENTA : UI_CYAN;

    Color border = UI_WHITE;
    if (hovered)
        border = accent;
    else if (!enabled)
        border = withAlpha(UI_WHITE, 120);
    DrawRectangleLinesEx(area, 1.5f, border);

    Color textColor = Colors.RAYWHITE;
    if (!enabled)
        textColor = UI_TEXT_MUTED;

    drawTextFitted(label, area, fontSize, 14.0f, textColor, true);

    bool wasClicked = hovered && clicked;
    if (wasClicked)
        playButtonClick();

    return wasClicked;
}

// A small dark label that follows the mouse (used for hints).
void drawTooltip(string text, Vector2 mouse, float screenWidth)
{
    const float size = 16.0f;
    float actualSize = readableTextSize(size);
    float width = textWidth(text, size) + 16.0f;

    float x = mouse.x + 18.0f;
    if (x + width > screenWidth - 5.0f)
        x = mouse.x - width - 10.0f;

    Rectangle box = Rectangle(x, mouse.y + 18.0f, width, actualSize + 12.0f);
    DrawRectangleRec(box, withAlpha(Colors.BLACK, 220));
    DrawRectangleLinesEx(box, 1.0f, UI_CYAN);
    drawText(text, box.x + 8.0f, box.y + 5.0f, size, Colors.RAYWHITE);
}

// Show a bird card beside the cursor, keeping it within the screen.
void drawBirdTooltip(BirdKind kind, const(string)[] notes, Vector2 mouse, float screenWidth, float screenHeight)
{
    const float cardW = 320.0f;
    const float cardH = 126.0f;
    const float noteSize = 16.0f;
    float actualNoteSize = readableTextSize(noteSize);

    float notesH = 0.0f;
    if (notes.length > 0)
        notesH = cast(float) notes.length * (actualNoteSize + 4.0f) + 10.0f;

    float totalH = cardH + notesH;

    float x = mouse.x + 18.0f;
    if (x + cardW > screenWidth - 5.0f)
        x = mouse.x - cardW - 12.0f;

    float y = mouse.y + 18.0f;
    if (y + totalH > screenHeight - 5.0f)
        y = mouse.y - totalH - 12.0f;
    if (y < 5.0f)
        y = 5.0f;

    drawBirdCardFace(kind, Rectangle(x, y, cardW, cardH), Colors.DARKGRAY, 2.0f, Colors.RAYWHITE);

    if (notes.length > 0)
    {
        Rectangle box = Rectangle(x, y + cardH, cardW, notesH);
        DrawRectangleRec(box, withAlpha(Colors.BLACK, 235));
        DrawRectangleLinesEx(box, 1.0f, UI_CYAN);

        foreach (i, note; notes)
            drawText(note, x + 10.0f, y + cardH + 5.0f + cast(float) i * (actualNoteSize + 4.0f), noteSize, Colors.RAYWHITE);
    }
}

// Draw a centered icon, or a fallback square if its texture is missing.
void drawIcon(Icon icon, float cx, float cy, float size, Color fallback)
{
    Texture2D texture = uiIcons.textures[icon];

    if (texture.id == 0)
    {
        DrawRectangle(cast(int) (cx - size / 2.0f), cast(int) (cy - size / 2.0f), cast(int) size, cast(int) size, fallback);
        return;
    }

    Rectangle source = Rectangle(0.0f, 0.0f, texture.width, texture.height);
    Rectangle target = Rectangle(cx - size / 2.0f, cy - size / 2.0f, size, size);
    DrawTexturePro(texture, source, target, Vector2(0.0f, 0.0f), 0.0f, Colors.WHITE);
}

void drawFoodIcon(FoodType type, float cx, float cy, float size)
{
    drawIcon(foodIcon(type), cx, cy, size, foodColor(type));
}

// An egg icon centered on (cx, cy). scale 1.0 is 16 pixels.
void drawEgg(float cx, float cy, float scale)
{
    drawIcon(Icon.EGG, cx, cy, 16.0f * scale, eggColor());
}

// Draw a bird card; the caller supplies its fill and border colors.
void drawBirdCardFace(BirdKind kind, Rectangle card, Color fill, float borderWidth, Color border)
{
    const BirdCard info = birdCards[kind];

    DrawRectangleRec(card, fill);
    DrawRectangleLinesEx(card, borderWidth, border);
    DrawRectangle(cast(int) card.x, cast(int) card.y, 8, cast(int) card.height, birdColor(kind));

    // The larger hand cards use bounded rows for every label and description.
    if (card.height >= 195.0f && card.width <= 205.0f)
    {
        float textX = card.x + 14.0f;
        float textW = card.width - 24.0f;
        drawTextFitted(info.name, Rectangle(textX, card.y + 4.0f, textW - 35.0f, 22.0f),
                       18.0f, 14.0f, UI_TEXT_PRIMARY, false);
        drawTextFitted(info.patternName, Rectangle(textX, card.y + 27.0f, textW, 18.0f),
                       15.0f, 12.0f, UI_TEXT_SECONDARY, false);
        drawTextFitted(format("INIT %d   CAP %d", info.initiative, info.capacity),
                       Rectangle(textX, card.y + 47.0f, textW, 20.0f),
                       15.0f, 12.0f, Colors.GOLD, false);
        drawPatternPreview(kind, Rectangle(card.x + card.width - 39.0f, card.y + 5.0f, 30.0f, 36.0f));

        drawParagraphFitted(behaviorText(info, kind),
                            Rectangle(textX, card.y + 68.0f, textW, 42.0f),
                            15.0f, 12.0f, UI_TEXT_SECONDARY);
        if (info.ability != BirdAbility.NONE)
        {
            drawTextFitted(abilityText(info), Rectangle(textX, card.y + 112.0f, textW, 19.0f),
                           15.0f, 12.0f, UI_MAGENTA, false);
            drawParagraphFitted(handAbilitySummary(info.ability),
                                Rectangle(textX, card.y + 132.0f, textW, 60.0f),
                                15.0f, 11.0f, UI_TEXT_PRIMARY);
        }
        else
        {
            drawTextFitted("ABILITY", Rectangle(textX, card.y + 122.0f, textW, 18.0f),
                           14.0f, 12.0f, UI_TEXT_MUTED, false);
            drawTextFitted("No special ability", Rectangle(textX, card.y + 144.0f, textW, 20.0f),
                           14.0f, 12.0f, UI_TEXT_MUTED, false);
        }
        return;
    }

    // Compact cards retain the same key facts; hover cards carry full ability notes.
    drawText(info.name, card.x + 16.0f, card.y + 4.0f, 24.0f, Colors.RAYWHITE);
    drawText(info.patternName, card.x + 16.0f, card.y + 29.0f, 15.0f, Colors.LIGHTGRAY);
    drawText(format("Initiative %d   Eats %d", info.initiative, info.capacity),
             card.x + 16.0f, card.y + 48.0f, 15.0f, Colors.GOLD);
    drawText(behaviorText(info, kind), card.x + 16.0f, card.y + 67.0f, 14.0f, Colors.LIGHTGRAY);
    if (info.ability != BirdAbility.NONE)
        drawText(abilityText(info), card.x + 16.0f, card.y + 83.0f, 14.0f, UI_MAGENTA);

    drawPatternPreview(kind, Rectangle(card.x + card.width - 62.0f, card.y + 8.0f, 54.0f, card.height - 16.0f));
}

private string handAbilitySummary(BirdAbility ability)
{
    final switch (ability)
    {
        case BirdAbility.NONE: return "No special ability.";
        case BirdAbility.MOBBING_CALL: return "Rallies nearby birds to protect the flock from raptors.";
        case BirdAbility.HUNT_SMALL_BIRDS: return "Catches small birds in flight once per round.";
        case BirdAbility.HUNT_ANY_BIRD: return "Catches any bird in flight once per round.";
        case BirdAbility.NEST_RAIDER: return "Steals eggs from another bird's nest when its route reaches the nest.";
        case BirdAbility.RAVEN_TRINKET: return "May find a random Trinket if it returns without food.";
        case BirdAbility.VULTURE_SCAVENGE: return "Gains bonus points from food left over from earlier rounds.";
    }
}

// Draw the flight pattern facing down; the gold square marks its start.
void drawPatternPreview(BirdKind kind, Rectangle area)
{
    GridPos[] cells = relativePath(kind);

    int minRow = cells[0].row, maxRow = cells[0].row;
    int minCol = cells[0].col, maxCol = cells[0].col;
    foreach (c; cells)
    {
        if (c.row < minRow) minRow = c.row;
        if (c.row > maxRow) maxRow = c.row;
        if (c.col < minCol) minCol = c.col;
        if (c.col > maxCol) maxCol = c.col;
    }

    float cols = cast(float) (maxCol - minCol + 1);
    float rows = cast(float) (maxRow - minRow + 1);
    float miniX = area.width / cols;
    float miniY = area.height / rows;
    float mini = miniX < miniY ? miniX : miniY;
    if (mini > 10.0f) mini = 10.0f;
    if (mini < 3.0f) mini = 3.0f;
    float width = cols * mini;
    float height = rows * mini;
    float originX = area.x + (area.width - width) / 2.0f;
    float originY = area.y + (area.height - height) / 2.0f;

    foreach (i, c; cells)
    {
        Rectangle square = Rectangle(
            originX + (c.col - minCol) * mini,
            originY + (c.row - minRow) * mini,
            mini - 1.0f,
            mini - 1.0f
        );

        Color color = birdColor(kind);
        if (i == 0)
            color = Colors.GOLD;

        DrawRectangleRec(square, color);
    }
}
