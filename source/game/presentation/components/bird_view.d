module bird_view;

// Draws bird routes, flight tokens, and the active-bird highlight.

import raylib;
import birds;
import game_logic;
import layout;
import colors;
import widgets;
import bird_anim;
import game_screen_state;
import std.math : sin, sqrt;

// A small arrowhead in the middle of a path segment, pointing along it.
private void drawArrow(Vector2 from, Vector2 to, Color color)
{
    float dx = to.x - from.x;
    float dy = to.y - from.y;
    float length = sqrt(dx * dx + dy * dy);
    if (length < 1.0f)
        return;

    float ux = dx / length;
    float uy = dy / length;
    Vector2 tip = Vector2((from.x + to.x) / 2.0f + ux * 5.0f, (from.y + to.y) / 2.0f + uy * 5.0f);

    const float size = 10.0f;
    Vector2 wingA = Vector2(tip.x - ux * size + uy * size * 0.6f, tip.y - uy * size - ux * size * 0.6f);
    Vector2 wingB = Vector2(tip.x - ux * size - uy * size * 0.6f, tip.y - uy * size + ux * size * 0.6f);

    DrawLineEx(wingA, tip, 3.0f, color);
    DrawLineEx(wingB, tip, 3.0f, color);
}

// A path is a line through the centers of the cells the bird crosses.
void drawPath(const(int)[] path, Color color, bool arrows)
{
    for (size_t i = 0; i + 1 < path.length; i++)
    {
        Vector2 a = cellCenter(path[i]);
        Vector2 b = cellCenter(path[i + 1]);
        DrawLineEx(a, b, 6.0f, color);

        if (arrows)
            drawArrow(a, b, Colors.RAYWHITE);
    }

    foreach (i, cell; path)
    {
        Vector2 center = cellCenter(cell);
        DrawCircle(cast(int) center.x, cast(int) center.y, i == 0 ? 9.0f : 5.0f, color);
    }
}

// Dim unselected routes; highlight the active route and show its flown section.
void drawFlightPaths(ref GameState state, ref GameScreenState ui, int next)
{
    foreach (i, bird; state.placed)
    {
        if (bird.eaten || bird.nest < 0 || bird.nest >= NEST_COUNT || bird.path.length == 0)
            continue;

        int index = cast(int) i;
        Color color = birdColor(bird.kind);
        bool focus = index == next || index == ui.hoveredBird;

        // Faint line from the nest to the first cell.
        DrawLineEx(nestCenter(bird.nest), cellCenter(bird.path[0]), 3.0f, withAlpha(color, 90));

        if (!bird.finished)
        {
            ubyte faint = 60;
            if (focus)
                faint = 150;

            drawPath(bird.path, withAlpha(color, faint), focus || state.phase == Phase.PLACING);
            if (bird.mobbingProtected)
            {
                drawPath(bird.path, withAlpha(UI_CYAN, 150), false);
                Vector2 target = cellCenter(bird.path[$ - 1]);
                DrawCircleLines(cast(int) target.x, cast(int) target.y, 19.0f, UI_CYAN);
                DrawCircleLines(cast(int) target.x, cast(int) target.y, 23.0f, UI_MAGENTA);
            }
        }

        if (bird.progress > 0)
            drawPath(bird.path[0 .. bird.progress], withAlpha(color, 220), false);
    }
}

// A ring that grows and shrinks, used to say "this is the one to watch".
void drawPulse(Vector2 center, float radius)
{
    float pulse = 3.0f * sin(cast(float) GetTime() * 7.0f);
    DrawCircleLines(cast(int) center.x, cast(int) center.y, radius + pulse, Colors.RAYWHITE);
    DrawCircleLines(cast(int) center.x, cast(int) center.y, radius + pulse + 1.0f, Colors.RAYWHITE);
}

// Draw the bird at its animated route or return position.
private Vector2 blend(Vector2 a, Vector2 b, float t)
{
    return Vector2(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
}

private Vector2 tokenPosition(ref const(PlacedBird) bird, BirdAnim anim)
{
    Vector2 nest = nestCenter(bird.nest);
    float along = anim.along;
    Vector2 position = nest;

    if (along >= 0.0f)
    {
        int last = cast(int) bird.path.length - 1;
        int from = cast(int) along;
        if (from > last)
            from = last;
        int to = from + 1 > last ? last : from + 1;

        position = blend(cellCenter(bird.path[from]), cellCenter(bird.path[to]), along - from);
    }
    else if (along > -1.0f)
    {
        // Between the nest and the first cell.
        position = blend(nest, cellCenter(bird.path[0]), along + 1.0f);
    }

    if (bird.finished)
        position = blend(position, nest, anim.home);

    return position;
}

// Draw bird tokens; highlight the active or hovered bird.
void drawBirdTokens(ref GameState state, ref GameScreenState ui, Vector2 mouse, int next)
{
    foreach (i, bird; state.placed)
    {
        int index = cast(int) i;
        BirdAnim anim = animOf(bird.nest);

        if (!bird.started || bird.eaten)
            continue;

        if (bird.finished && anim.home >= 1.0f)
            continue;

        Vector2 position = tokenPosition(bird, anim);

        // Small offsets so birds sharing a tile don't hide each other.
        if (!bird.finished)
        {
            position.x += ((index % 3) - 1) * 7.0f;
            position.y += ((index / 3) % 2) * 7.0f - 3.0f;
        }

        bool overToken = CheckCollisionPointCircle(mouse, position, 17.0f);
        if (overToken)
            ui.hoveredBird = index;

        bool highlighted = index == next || index == ui.hoveredBird;
        string name = birdCards[bird.kind].name;

        if (highlighted)
            drawPulse(position, 22.0f);

        DrawCircle(cast(int) position.x, cast(int) position.y, 17.0f, Colors.RAYWHITE);
        DrawCircle(cast(int) position.x, cast(int) position.y, 15.0f, birdColor(bird.kind));
        drawTextCentered(name[0 .. 1], position.x, position.y - 10.0f, 22.0f, Colors.BLACK);

        if (bird.mobbingProtected)
        {
            DrawCircleLines(cast(int) position.x, cast(int) position.y, 20.0f, UI_CYAN);
            DrawCircleLines(cast(int) position.x, cast(int) position.y, 23.0f, UI_MAGENTA);
        }

        if (highlighted)
        {
            float tagWidth = textWidth(name, 15.0f) + 12.0f;
            Rectangle tag = Rectangle(position.x - tagWidth / 2.0f, position.y - 46.0f, tagWidth, 22.0f);
            DrawRectangleRec(tag, withAlpha(Colors.BLACK, 210));
            drawTextCentered(name, position.x, tag.y + 3.0f, 15.0f, Colors.RAYWHITE);
        }
    }
}
