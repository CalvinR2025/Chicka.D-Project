module grid;

// Board geometry. Cell index = row * GRID_SIZE + column.

import birds : GridPos;
import game_state : GRID_SIZE;

int rowOf(int cell)
{
    return cell / GRID_SIZE;
}

int colOf(int cell)
{
    return cell % GRID_SIZE;
}

int cellIndex(int row, int col)
{
    return row * GRID_SIZE + col;
}

bool inGrid(GridPos p)
{
    return p.row >= 0 && p.row < GRID_SIZE && p.col >= 0 && p.col < GRID_SIZE;
}

// Return in-bounds neighbors within `radius`, including diagonals.
int[] cellsAround(int cell, int radius)
{
    int row = rowOf(cell);
    int col = colOf(cell);

    int[] cells;
    for (int r = row - radius; r <= row + radius; r++)
    {
        for (int c = col - radius; c <= col + radius; c++)
        {
            if (!inGrid(GridPos(r, c)))
                continue;

            if (r == row && c == col)
                continue;

            cells ~= cellIndex(r, c);
        }
    }
    return cells;
}

unittest
{
    assert(cellIndex(4, 4) == 40);
    assert(rowOf(40) == 4 && colOf(40) == 4);
    assert(rowOf(cellIndex(2, 7)) == 2 && colOf(cellIndex(2, 7)) == 7);

    assert(inGrid(GridPos(0, 0)) && inGrid(GridPos(8, 8)));
    assert(!inGrid(GridPos(-1, 3)) && !inGrid(GridPos(3, 9)));
}

unittest
{
    assert(cellsAround(0, 1) == [1, 9, 10]);          // a corner has only 3 neighbors
    assert(cellsAround(40, 2).length == 24);          // 5 x 5 square minus the center
    assert(cellsAround(40, 1).length == 8);
}
