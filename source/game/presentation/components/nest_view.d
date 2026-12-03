module nest_view;

// Draws nests, placement targets, route previews, and hover cards.

import raylib;
import birds : BirdAbility, BirdCard, BirdKind, abilityDescription, birdCards, relativePath;
import game_logic;
import layout;
import colors;
import widgets;
import icons;
import bird_anim;
import bird_view;
import std.format : format;

struct NestTip
{
    bool visible;
    BirdKind kind;
    string[] lines;
}

NestTip drawNests(ref GameState state, Vector2 mouse, bool clicked, int next)
{
    NestTip tip;
    // Turn-order number for each placed bird (shown inside its nest).
    int[] order = state.phase == Phase.PLACING ? currentTurnOrder(state) : state.turnOrder;
    int[] rank = new int[state.placed.length];
    foreach (pos, index; order)
        rank[index] = cast(int) pos + 1;

    // Show the bird card beside the hovered nest.
    for (int nest = 0; nest < NEST_COUNT; nest++)
    {
        Rectangle area = nestRect(nest);
        Vector2 center = nestCenter(nest);
        int cx = cast(int) center.x;
        int cy = cast(int) center.y;

        bool placing = state.phase == Phase.PLACING;
        int index = state.nestBird[nest];
        bool occupied = index >= 0;
        bool available = placing && state.selectedCard >= 0 && !occupied;
        bool hovered = CheckCollisionPointRec(mouse, area);

        // Eggs are stored in the nest, separate from grid food piles.
        bool hasEggs = state.nestEggs[nest] > 0;

        Icon nestIcon = Icon.NEST_EMPTY;
        if (hasEggs)
            nestIcon = Icon.NEST_EGGS;

        drawIcon(nestIcon, center.x, center.y, 40.0f, Colors.BROWN);

        if (occupied)
        {
            const PlacedBird bird = state.placed[index];
            BirdAnim anim = animOf(nest);
            Color color = birdColor(bird.kind);

            if (!bird.started)
            {
                // Bird waiting in its nest.
                DrawCircle(cx, cy, 13.0f, color);
                drawTextCentered(format("%d", rank[index]), cast(float) cx, cast(float) cy - 9.0f, 18.0f, Colors.BLACK);

                // A white ring marks birds placed in an earlier player turn.
                if (bird.locked)
                    DrawCircleLines(cx, cy, 16.0f, Colors.RAYWHITE);

                if (index == next)
                    drawPulse(center, 20.0f);
            }
            else if (bird.eaten)
            {
                DrawCircle(cx, cy, 14.0f, Colors.DARKGRAY);
                DrawCircleLines(cx, cy, 15.0f, Colors.RED);
                drawTextCentered("X", cast(float) cx, cast(float) cy - 11.0f, 22.0f, Colors.RED);
            }
            else if (bird.finished && anim.home >= 1.0f)
            {
                // Bird returned home; show its egg count.
                DrawCircle(cx - 13, cy - 12, 5.0f, color);
            }
            else
            {
                // Away: leave a ring in its color.
                DrawCircleLines(cx, cy, 12.0f, color);
            }

            // Eggs remain visible while the resident bird is away on a later
            // player turn, not only on the turn when they were laid.
            if (state.nestEggs[nest] > 0)
            {
                DrawRectangle(cx - 11, cy + 5, 22, 15, withAlpha(Colors.BLACK, 190));
                drawTextCentered(format("x%d", state.nestEggs[nest]), cast(float) cx,
                                 cast(float) cy + 5.0f, 13.0f, Colors.GOLD);
            }

            // Cyan/magenta double rings make flock-protected birds easy to spot.
            if (bird.mobbingProtected && !bird.eaten)
            {
                DrawCircleLines(cx, cy, 20.0f, UI_CYAN);
                DrawCircleLines(cx, cy, 23.0f, UI_MAGENTA);
            }

            // Show the bird card and current position.
            if (hovered)
            {
                tip.visible = true;
                tip.kind = bird.kind;
                tip.lines = [format("Turn order: %d", rank[index])];
                const BirdCard info = birdCards[bird.kind];
                if (info.ability != BirdAbility.NONE)
                    tip.lines ~= abilityDescription(info);

                if (bird.scoreSuppressed)
                    tip.lines ~= "Mobbing call: no score this round.";
                if (bird.mobbingProtected)
                    tip.lines ~= "Flock protected: Hawks and Eagles cannot hunt this bird this round.";
                if (bird.hasHunted)
                    tip.lines ~= "Hunt used this round.";

                if (bird.eaten)
                {
                    tip.lines ~= "Eaten by a predator. No eggs laid.";
                    tip.lines ~= "Unavailable for the rest of this round.";
                }
                else if (placing && bird.locked)
                {
                    tip.lines ~= "Placed in an earlier turn.";
                    tip.lines ~= "It stays until the shop.";
                }
                else if (placing)
                {
                    tip.lines ~= "Click to take it back.";
                }
                else if (bird.finished)
                {
                    tip.lines ~= format("This turn: +%d points", bird.pointsEarned);
                }
                if (state.nestEggs[nest] > 0)
                    tip.lines ~= format("Nest holds %d egg%s", state.nestEggs[nest], state.nestEggs[nest] == 1 ? "" : "s");
                if (bird.eggsStolen > 0)
                {
                    tip.lines ~= format("Eggs stolen this turn: %d", bird.eggsStolen);
                }
                else if (bird.started && !bird.finished)
                {
                    tip.lines ~= format("On its way: %d of %d cells", bird.progress, cast(int) bird.path.length);
                }
            }

            // Birds placed this turn can be picked up again; locked ones cannot.
            if (placing && hovered && !bird.locked)
            {
                DrawCircleLines(cx, cy, 19.0f, UI_CYAN);
                DrawCircleLines(cx, cy, 20.0f, UI_CYAN);

                if (clicked)
                    removeBird(state, nest);
            }
        }
        else if (hasEggs)
        {
            DrawRectangle(cx - 11, cy + 5, 22, 15, withAlpha(Colors.BLACK, 170));
            drawTextCentered(format("x%d", state.nestEggs[nest]), cast(float) cx,
                             cast(float) cy + 5.0f, 13.0f, Colors.GOLD);
        }
        else if (available)
        {
            // Rings show where the selected bird could go.
            Color ring = UI_TEXT_MUTED;
            if (hovered)
                ring = UI_CYAN;

            DrawCircleLines(cx, cy, 19.0f, ring);
            DrawCircleLines(cx, cy, 20.0f, ring);

            if (hovered)
            {
                // Preview the route and its length.
                BirdKind kind = state.hand[state.selectedCard];
                Flight flight = planFlight(kind, nest);
                int[] cells = flight.cells;
                int fullLength = cast(int) relativePath(kind).length;

                tip.visible = true;
                tip.kind = kind;

                if (cast(int) cells.length < fullLength)
                {
                    tip.lines = [format("Flight: %d of %d cells (leaves the board)", cast(int) cells.length, fullLength)];
                }
                else
                {
                    tip.lines = [format("Flight: %d cells", cast(int) cells.length)];
                }

                if (flight.mirrored)
                    tip.lines ~= "Flipped to stay on the board.";

                if (clicked)
                    placeBird(state, nest);
            }
        }
    }

    return tip;
}

// Draw the hovered route last so it stays visible.
void drawHoveredNestPath(ref GameState state, Vector2 mouse)
{
    for (int nest = 0; nest < NEST_COUNT; nest++)
    {
        if (!CheckCollisionPointRec(mouse, nestRect(nest)))
            continue;

        BirdKind kind;
        const(int)[] path;

        int index = state.nestBird[nest];
        if (index >= 0)
        {
            const PlacedBird bird = state.placed[index];
            kind = bird.kind;
            path = bird.path;
        }
        else if (state.phase == Phase.PLACING && state.selectedCard >= 0)
        {
            kind = state.hand[state.selectedCard];
            path = planFlight(kind, nest).cells;
        }
        else
        {
            return;
        }

        if (path.length == 0)
            return;

        Color color = birdColor(kind);
        Vector2 start = nestCenter(nest);
        Vector2 first = cellCenter(path[0]);
        DrawLineEx(start, first, 5.0f, withAlpha(color, 235));
        drawPath(path, withAlpha(color, 235), true);

        // Red endpoint: the route leaves the board before the pattern ends.
        if (cast(int) path.length < cast(int) relativePath(kind).length)
        {
            Vector2 last = cellCenter(path[$ - 1]);
            DrawCircleLines(cast(int) last.x, cast(int) last.y, 14.0f, Colors.RED);
            DrawCircleLines(cast(int) last.x, cast(int) last.y, 15.0f, Colors.RED);
        }

        Vector2 center = nestCenter(nest);
        DrawCircleLines(cast(int) center.x, cast(int) center.y, 23.0f, Colors.RAYWHITE);
        DrawCircleLines(cast(int) center.x, cast(int) center.y, 24.0f, color);
        return;
    }
}
