module layout;

// Game-screen layout constants and geometry helpers (1600 x 900 virtual space).

import raylib;
import game_logic;

enum float CELL_SIZE = 70.0f;
enum float NEST_SIZE = 44.0f;
enum float GRID_PIXELS = CELL_SIZE * GRID_SIZE;
enum float GRID_X = 472.0f;
enum float GRID_Y = 76.0f;

enum float HAND_X = 20.0f;
enum float HAND_Y = 100.0f;
enum float CARD_W = 185.0f;
enum float CARD_H = 198.0f;
enum float CARD_GAP = 8.0f;

enum float PHASE_STEPPER_Y = 2.0f;
enum float PHASE_STEPPER_H = 28.0f;
enum float INFO_PANEL_Y = 66.0f;
enum float INFO_PANEL_H = 706.0f;
enum float LATEST_EVENT_Y = 746.0f;
enum float INVENTORY_TOP = 780.0f;
enum float INVENTORY_H = 112.0f;

enum float PANEL_X = 1177.0f;
enum float PANEL_W = 403.0f;

enum float DEBUG_X = 1177.0f;
enum float DEBUG_W = 403.0f;

Rectangle cellRect(int cell)
{
    return Rectangle(
        GRID_X + (cell % GRID_SIZE) * CELL_SIZE,
        GRID_Y + (cell / GRID_SIZE) * CELL_SIZE,
        CELL_SIZE,
        CELL_SIZE
    );
}

Vector2 cellCenter(int cell)
{
    return Vector2(
        GRID_X + (cell % GRID_SIZE) * CELL_SIZE + CELL_SIZE / 2.0f,
        GRID_Y + (cell / GRID_SIZE) * CELL_SIZE + CELL_SIZE / 2.0f
    );
}

Rectangle nestRect(int nest)
{
    int pos = nestPos(nest);

    final switch (nestSide(nest))
    {
        case NestSide.TOP:
            return Rectangle(GRID_X + pos * CELL_SIZE, GRID_Y - NEST_SIZE, CELL_SIZE, NEST_SIZE);
        case NestSide.RIGHT:
            return Rectangle(GRID_X + GRID_PIXELS, GRID_Y + pos * CELL_SIZE, NEST_SIZE, CELL_SIZE);
        case NestSide.BOTTOM:
            return Rectangle(GRID_X + pos * CELL_SIZE, GRID_Y + GRID_PIXELS, CELL_SIZE, NEST_SIZE);
        case NestSide.LEFT:
            return Rectangle(GRID_X - NEST_SIZE, GRID_Y + pos * CELL_SIZE, NEST_SIZE, CELL_SIZE);
    }
}

Vector2 nestCenter(int nest)
{
    Rectangle area = nestRect(nest);
    return Vector2(area.x + area.width / 2.0f, area.y + area.height / 2.0f);
}

// The part of the grid a feeder at `cell` scatters food onto.
Rectangle scatterArea(int cell, int radius)
{
    int row = cell / GRID_SIZE;
    int col = cell % GRID_SIZE;

    int firstRow = row - radius < 0 ? 0 : row - radius;
    int lastRow = row + radius > GRID_SIZE - 1 ? GRID_SIZE - 1 : row + radius;
    int firstCol = col - radius < 0 ? 0 : col - radius;
    int lastCol = col + radius > GRID_SIZE - 1 ? GRID_SIZE - 1 : col + radius;

    return Rectangle(
        GRID_X + firstCol * CELL_SIZE,
        GRID_Y + firstRow * CELL_SIZE,
        (lastCol - firstCol + 1) * CELL_SIZE,
        (lastRow - firstRow + 1) * CELL_SIZE
    );
}


unittest
{
    // The hand, surrounding nests, status panel, and inventory shelf must not
    // overlap at the 1600x900 virtual resolution.
    float handRight = HAND_X + 2.0f * CARD_W + CARD_GAP;
    float lastHandBottom = HAND_Y + 2.0f * (CARD_H + CARD_GAP) + CARD_H;
    float boardRightWithNests = GRID_X + GRID_PIXELS + NEST_SIZE;
    float boardBottomWithNests = GRID_Y + GRID_PIXELS + NEST_SIZE;
    float phaseStepperBottom = PHASE_STEPPER_Y + PHASE_STEPPER_H;

    assert(GRID_X - NEST_SIZE >= handRight + 20.0f);
    assert(boardRightWithNests + 20.0f <= PANEL_X);
    assert(GRID_Y - NEST_SIZE >= phaseStepperBottom);
    assert(lastHandBottom + 40.0f <= INVENTORY_TOP);
    assert(boardBottomWithNests + 20.0f <= INVENTORY_TOP);
    assert(LATEST_EVENT_Y >= 744.0f);
    assert(LATEST_EVENT_Y + 22.0f <= INFO_PANEL_Y + INFO_PANEL_H);
    assert(INVENTORY_TOP + INVENTORY_H <= 900.0f);
}
