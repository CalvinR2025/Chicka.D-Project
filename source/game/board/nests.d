module nests;

// Nest geometry and flight paths. Nest indices run clockwise from the top-left.

import birds;
import game_state;
import grid;

NestSide nestSide(int nest)
{
    return cast(NestSide) (nest / GRID_SIZE);
}

int nestPos(int nest)
{
    return nest % GRID_SIZE;
}

// The way a bird faces when it leaves a nest: into the grid.
Heading nestHeading(NestSide side)
{
    final switch (side)
    {
        case NestSide.TOP:    return Heading.SOUTH;
        case NestSide.RIGHT:  return Heading.WEST;
        case NestSide.BOTTOM: return Heading.NORTH;
        case NestSide.LEFT:   return Heading.EAST;
    }
}

// The first grid cell a bird lands on.
GridPos nestEntryCell(int nest)
{
    int pos = nestPos(nest);

    final switch (nestSide(nest))
    {
        case NestSide.TOP:    return GridPos(0, pos);
        case NestSide.RIGHT:  return GridPos(pos, GRID_SIZE - 1);
        case NestSide.BOTTOM: return GridPos(GRID_SIZE - 1, pos);
        case NestSide.LEFT:   return GridPos(pos, 0);
    }
}

// The cells of a walk, stopping where it leaves the grid.
private int[] cellsOnGrid(GridPos[] walk)
{
    int[] cells;
    foreach (p; walk)
    {
        if (!inGrid(p))
            break;

        cells ~= cellIndex(p.row, p.col);
    }

    return cells;
}

// A bird's planned flight from a nest: the cells it crosses, in order.
struct Flight
{
    int[] cells;
    bool mirrored;     // the pattern was flipped left-to-right to stay on the board
}

// Plan a route, mirroring it only when that keeps the bird on the board longer.
Flight planFlight(BirdKind kind, int nest)
{
    GridPos start = nestEntryCell(nest);
    Heading heading = nestHeading(nestSide(nest));

    int[] normal = cellsOnGrid(walkPath(kind, start, heading, false));
    int[] flipped = cellsOnGrid(walkPath(kind, start, heading, true));

    if (flipped.length > normal.length)
        return Flight(flipped, true);

    return Flight(normal, false);
}

int[] flightPath(BirdKind kind, int nest)
{
    return planFlight(kind, nest).cells;
}

unittest
{
    assert(nestSide(0) == NestSide.TOP && nestSide(9) == NestSide.RIGHT);
    assert(nestSide(18) == NestSide.BOTTOM && nestSide(35) == NestSide.LEFT);

    assert(nestEntryCell(9) == GridPos(0, 8));        // first nest on the right side
    assert(nestEntryCell(26) == GridPos(8, 8));       // last nest on the bottom
}

unittest
{
    // Straight, curved and diagonal flight paths on the 9x9 grid.
    assert(flightPath(BirdKind.SPARROW, 3) == [3, 12, 20, 28, 37, 46]);
    assert(flightPath(BirdKind.SWALLOW, 3) == [3, 13, 23, 24, 25, 17]);
    assert(flightPath(BirdKind.SWALLOW, 0) == [0, 10, 20, 21, 22, 14, 6]);   // mirrored long zig-zag
    assert(flightPath(BirdKind.SPARROW, 27) == [0, 1, 11, 21, 22, 23]);
    assert(flightPath(BirdKind.CUCKOO, 10) == [17, 16, 25, 34, 33, 32, 41, 50]);
    assert(flightPath(BirdKind.HUMMINGBIRD, 3) == [3, 13, 23, 32, 41, 51, 61, 70]);
}

unittest
{
    // Swallow's unflipped pattern leaves the board early from this nest, so
    // the planner keeps the longer mirrored route on the 9x9 grid.
    assert(planFlight(BirdKind.SWALLOW, 3).mirrored);
    assert(planFlight(BirdKind.SWALLOW, 0).mirrored);
    assert(planFlight(BirdKind.SPARROW, 0).mirrored);       // mirrored route stays on the board longer
}

unittest
{
    // All species have a multi-cell route on the 9x9 board. Some edge routes
    // shorten when both the original and mirrored pattern leave the grid.
    foreach (kind; allBirdKinds)
    {
        foreach (nest; 0 .. NEST_COUNT)
        {
            int[] path = flightPath(kind, nest);
            assert(path.length >= 5);
            bool[GRID_CELLS] seen;
            foreach (cell; path)
            {
                assert(cell >= 0 && cell < GRID_CELLS);
                assert(!seen[cell]);
                seen[cell] = true;
            }
        }
    }
}
