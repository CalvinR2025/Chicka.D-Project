module board_view;

// Draw the grid, food, feeders, and food key.

import raylib;
import food;
import feeders;
import game_logic;
import devtools;
import layout;
import colors;
import widgets;
import icons;
import game_screen_state;
import std.format : format;

void drawGridCells(ref GameState state, ref GameScreenState ui, Vector2 mouse, bool clicked, bool rightClicked)
{
    bool placingFeeders = state.phase == Phase.PLACING;
    bool brushActive = ui.brushOn && (state.phase == Phase.PLACING || state.phase == Phase.RESOLVING);
    bool interactive = placingFeeders || brushActive;
    int hoveredCell = -1;

    // A restrained moss-dark frame separates the board from the woodland
    // backdrop and gives the grid a physical, readable boundary.
    Rectangle boardFrame = Rectangle(GRID_X - 6.0f, GRID_Y - 6.0f,
                                      GRID_PIXELS + 12.0f, GRID_PIXELS + 12.0f);
    DrawRectangleRec(boardFrame, Color(24, 45, 34, 255));
    DrawRectangleLinesEx(boardFrame, 2.0f, Color(91, 135, 96, 205));

    for (int i = 0; i < GRID_CELLS; i++)
    {
        Rectangle cell = cellRect(i);

        bool hovered = interactive && CheckCollisionPointRec(mouse, cell);
        if (hovered)
            hoveredCell = i;

        DrawRectangleRec(cell, hovered ? UI_GRID_HOVER : UI_GRID_CELL);
        DrawRectangleLinesEx(cell, 1.25f, UI_GRID_BORDER);

        if (ui.showCellNumbers)
            drawTextRight(format("%d", i), cell.x + cell.width - 3.0f, cell.y + cell.height - 15.0f, 14.0f, Colors.GRAY);

        if (hovered && clicked)
        {
            if (brushActive)
                addFood(state, i, ui.brushType);
            else if (placingFeeders)
                toggleFeeder(state, i);
        }

        if (hovered && rightClicked && brushActive)
            removeFood(state, i);
    }

    // Show where food would land: around every feeder, and around the cell
    // under the mouse.
    if (placingFeeders)
    {
        foreach (feeder; state.feeders)
            DrawRectangleRec(scatterArea(feeder.cell, feederSpecs[feeder.kind].radius), withAlpha(Colors.GOLD, 35));

        if (!brushActive && hoveredCell >= 0)
            DrawRectangleLinesEx(scatterArea(hoveredCell, feederSpecs[state.selectedFeeder].radius), 3.0f, withAlpha(Colors.GOLD, 160));
    }
}

// Food on a tile: one small icon per item, bottom of the pile first.
void drawStacks(ref GameState state)
{
    const float step = 16.0f;

    for (int i = 0; i < GRID_CELLS; i++)
    {
        const FoodStack stack = state.stacks[i];
        Rectangle cell = cellRect(i);

        for (int k = 0; k < stack.count; k++)
        {
            float cx = cell.x + 10.0f + (k % 4) * step;
            float cy = cell.y + 12.0f + (k / 4) * step;
            drawFoodIcon(stack.items[k], cx, cy, 15.0f);
        }
    }
}

// A key to the food types: icon, name and points.
void drawFoodLegend()
{
    const float left = 1000.0f;
    const float top = 794.0f;

    drawText("FOOD", left, top, 15.0f, Colors.GRAY);

    foreach (i, type; allFoodTypes)
    {
        float cx = left + (cast(int) i % 2) * 105.0f;
        float cy = top + 22.0f + (cast(int) i / 2) * 38.0f;

        drawFoodIcon(type, cx + 14.0f, cy + 16.0f, 26.0f);
        drawText(foodName(type), cx + 34.0f, cy, 16.0f, Colors.RAYWHITE);
        drawText(format("%d pt", foodPoints(type)), cx + 34.0f, cy + 18.0f, 14.0f, Colors.GOLD);
    }

}

void drawFeeders(ref GameState state)
{
    foreach (feeder; state.feeders)
    {
        Vector2 c = cellCenter(feeder.cell);
        drawIcon(feederIcon(feeder.kind), c.x, c.y, 46.0f, Colors.BROWN);
    }
}


