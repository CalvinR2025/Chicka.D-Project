module log_view;

// Latest flight event, shown inside the lower right status panel.

import raylib;
import birds;
import food;
import game_logic;
import layout;
import widgets;
import colors : UI_CYAN;
import std.format : format;

void drawLog(ref GameState state)
{
    if (state.events.length == 0)
        return;

    int last = cast(int) state.events.length - 1;
    string latest = eventText(state, state.events[last]);
    // The latest event lives at the foot of the right panel, not beneath the
    // inventory shelf where it could be clipped or drawn over.
    const float x = PANEL_X + 14.0f;
    const float y = LATEST_EVENT_Y;
    const float labelWidth = 58.0f;
    drawText("LATEST", x, y + 2.0f, 12.0f, UI_CYAN);
    drawTextFitted(latest,
        Rectangle(x + labelWidth, y, PANEL_W - labelWidth - 28.0f, 22.0f),
        14.0f, 11.0f, Colors.LIGHTGRAY, false);
}

private string eventText(ref GameState state, GameEvent event)
{
    string who = "";
    if (event.bird >= 0)
        who = birdCards[state.placed[event.bird].kind].name;

    final switch (event.kind)
    {
        case EventKind.MOVED:       return format("%s flies %d cell%s", who, event.points, event.points == 1 ? "" : "s");
        case EventKind.ATE:
            return event.detail.length > 0
                ? format("%s raided a nest for %s (+%d)", who, foodName(event.foodType), event.points)
                : format("%s ate %s (+%d)", who, foodName(event.foodType), event.points);
        case EventKind.HUNGRY:      return format("%s reaches the end and returns hungry (no eggs)", who);
        case EventKind.EGGS_LAID:   return format("%s returns home and lays %d egg%s", who, event.points, event.points == 1 ? "" : "s");
        case EventKind.BONUS:       return format("%s bonus +%d", who, event.points);
        case EventKind.ROUND_BONUS: return format("Round bonus +%d", event.points);
        case EventKind.MOBBING:
            return format("%s calls the flock: birds swarm around it and gain raptor protection", who);
        case EventKind.PREDATOR_EATEN:
            return event.points > 0
                ? format("%s catches %s (+%d)",
                         birdCards[state.placed[event.sourceBird].kind].name, who, event.points)
                : format("%s catches %s (mobbing: no score)",
                         birdCards[state.placed[event.sourceBird].kind].name, who);
        case EventKind.STREAK_BONUS: return format("%s return streak +%d", who, event.points);
        case EventKind.ROUTE_BONUS: return format("%s completes its route (+%d)", who, event.points);
        case EventKind.TRINKET_FOUND: return format("%s finds %s", who, event.detail);
        case EventKind.BIRDER_BONUS: return format("%s bonus +%d (%s)", who.length ? who : "Birder", event.points, event.detail);
    }
}

