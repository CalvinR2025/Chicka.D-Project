module feeding;

// Feeder placement and food scattering.

import food;
import feeders;
import game_state;
import grid;
import std.random : Random, uniform;

version (unittest) import rounds;

enum IN_ROUND_EXTRA_FEEDER_COST = 5;
enum MAX_EXTRA_FEEDERS = 3;

// Food

int foodRemaining(ref const(GameState) state)
{
    int total = 0;
    foreach (stack; state.stacks)
        total += stack.count;
    return total;
}

void clearAllFood(ref GameState state)
{
    foreach (ref stack; state.stacks)
        stack.count = 0;
}

private FoodType randomFoodType(ref const(FeederSpec) spec, ref Random rng)
{
    int total = 0;
    foreach (weight; spec.weights)
        total += weight;

    int roll = uniform(0, total, rng);
    foreach (type; allFoodTypes)
    {
        roll -= spec.weights[type];
        if (roll < 0)
            return type;
    }

    return FoodType.SEED;
}

// Prefer nearby cells; use the closest open cell if local piles are full.
private int scatterTarget(ref GameState state, int feederCell, const(int)[] nearby, ref Random rng)
{
    int[] available;
    foreach (cell; nearby)
    {
        if (cell != feederCell && state.stacks[cell].count < MAX_STACK)
            available ~= cell;
    }

    if (available.length > 0)
        return available[uniform(0, cast(int) available.length, rng)];

    // Fall back to the nearest tile with space.
    int feederRow = rowOf(feederCell);
    int feederCol = colOf(feederCell);
    int bestDistance = GRID_SIZE * 2;
    available.length = 0;

    foreach (cell; 0 .. GRID_CELLS)
    {
        if (cell == feederCell || state.stacks[cell].count >= MAX_STACK)
            continue;

        int rowDistance = rowOf(cast(int) cell) - feederRow;
        int colDistance = colOf(cast(int) cell) - feederCol;
        if (rowDistance < 0) rowDistance = -rowDistance;
        if (colDistance < 0) colDistance = -colDistance;
        int distance = rowDistance + colDistance;

        if (distance < bestDistance)
        {
            bestDistance = distance;
            available.length = 0;
        }

        if (distance == bestDistance)
            available ~= cast(int) cell;
    }

    if (available.length == 0)
        return -1; // The entire board is full; no legal destination remains.

    return available[uniform(0, cast(int) available.length, rng)];
}


private int countId(const(string)[] ids, string id)
{
    int count = 0;
    foreach (existing; ids)
        if (existing == id) count++;
    return count;
}

private void pushSpawnedFood(ref GameState state, int cell, FoodType type)
{
    if (!pushFood(state.stacks[cell], type))
        return;

    if (type == FoodType.WORM
        && countId(state.run.campaign.ownedTrinketIds, "can_of_worms") > 0)
        pushFood(state.stacks[cell], FoodType.WORM);
}

// Scatter each feeder's food; the same seed produces the same layout.
void disperseFood(ref GameState state)
{
    state.dispersals++;

    auto rng = Random(state.seed + 7919u * state.dispersals);

    foreach (feeder; state.feeders)
    {
        const FeederSpec spec = feederSpecs[feeder.kind];
        int[] nearby = cellsAround(feeder.cell, spec.radius);
        if (nearby.length == 0)
            continue;

        int drops = spec.drops;
        drops += countId(state.run.campaign.ownedBirderIds, "feeder_researcher");
        if (state.run.campaign.activeBossChallengeId == "boss_drought")
            drops--;
        if (drops < 1)
            drops = 1;

        for (int drop = 0; drop < drops; drop++)
        {
            int target = scatterTarget(state, feeder.cell, nearby, rng);
            if (target < 0)
                break;

            // scatterTarget only returns a cell with room, so this succeeds.
            FoodType type = randomFoodType(spec, rng);
            pushSpawnedFood(state, target, type);
        }
    }
}

// Phase 1: feeders

// How many feeders the player may place this round.
int feederLimit(ref const(GameState) state)
{
    return FEEDER_COUNT + state.run.extraFeeders;
}

int feedersLeft(ref const(GameState) state)
{
    return feederLimit(state) - cast(int) state.feeders.length;
}


// Spend eggs during the placement phase to permanently increase the run's
// per-turn feeder allowance. The shop and in-round purchase share the same cap.
bool purchaseExtraFeeder(ref GameState state)
{
    if (state.phase != Phase.PLACING || state.run.extraFeeders >= MAX_EXTRA_FEEDERS
        || state.run.eggs < IN_ROUND_EXTRA_FEEDER_COST)
        return false;

    state.run.eggs -= IN_ROUND_EXTRA_FEEDER_COST;
    state.run.extraFeeders++;
    return true;
}

// Index into `feeders` of the feeder on this cell, or -1.
int feederIndexAt(ref const(GameState) state, int cell)
{
    foreach (i, feeder; state.feeders)
    {
        if (feeder.cell == cell)
            return cast(int) i;
    }
    return -1;
}

// Throw away the food on the board and scatter it again.
void rescatterFood(ref GameState state)
{
    clearAllFood(state);
    disperseFood(state);
}

// How many feeders of this kind are on the board.
int feedersOfKind(ref const(GameState) state, FeederKind kind)
{
    int count = 0;
    foreach (feeder; state.feeders)
    {
        if (feeder.kind == kind)
            count++;
    }
    return count;
}

// Remaining placements, limited by both the global and per-kind caps.
bool feederUnlocked(ref const(GameState) state, FeederKind kind)
{
    return state.run.unlockedFeeders[kind];
}

int feedersAvailable(ref const(GameState) state, FeederKind kind)
{
    if (!feederUnlocked(state, kind))
        return 0;

    int available = feedersLeft(state);

    int cap = feederSpecs[kind].perRound;
    if (cap > 0)
    {
        int roomForKind = cap - feedersOfKind(state, kind);
        if (roomForKind < available)
            available = roomForKind;
    }

    return available < 0 ? 0 : available;
}

bool canPlaceFeeder(ref const(GameState) state, FeederKind kind)
{
    return feedersAvailable(state, kind) > 0;
}

// Select the feeder type for the next grid click.
void selectFeeder(ref GameState state, FeederKind kind)
{
    if (state.phase == Phase.PLACING && feederUnlocked(state, kind))
        state.selectedFeeder = kind;
}

// Place a feeder or pick up the one on the clicked cell.
void toggleFeeder(ref GameState state, int cell)
{
    if (state.phase != Phase.PLACING || cell < 0 || cell >= GRID_CELLS)
        return;

    int existing = feederIndexAt(state, cell);

    if (existing >= 0)
        state.feeders = state.feeders[0 .. existing] ~ state.feeders[existing + 1 .. $];
    else if (canPlaceFeeder(state, state.selectedFeeder))
        state.feeders ~= Feeder(state.selectedFeeder, cell);
}

unittest
{

    GameState state;
    newGame(state, 1);
    clearAllFood(state);                            // test only this feeder's scatter

    toggleFeeder(state, 40);                        // center of the board
    assert(feedersLeft(state) == FEEDER_COUNT - 1);

    toggleFeeder(state, 41);
    toggleFeeder(state, 41);                        // place then pick back up
    assert(feedersLeft(state) == FEEDER_COUNT - 1);

    int naturalFood = foodRemaining(state);         // empty baseline for this feeder-only test
    disperseFood(state);
    assert(foodRemaining(state) == naturalFood + feederSpecs[0].drops);
    assert(state.stacks[40].count == 0);            // not on the feeder itself

    foreach (i; 0 .. GRID_CELLS)
    {
        if (state.stacks[i].count == 0)
            continue;

        int dRow = i / GRID_SIZE - 4;
        int dCol = i % GRID_SIZE - 4;
        if (dRow < 0) dRow = -dRow;
        if (dCol < 0) dCol = -dCol;
        assert(dRow <= feederSpecs[0].radius && dCol <= feederSpecs[0].radius);
    }

    // Same seed, same scatter.
    GameState other;
    newGame(other, 1);
    clearAllFood(other);
    toggleFeeder(other, 40);
    disperseFood(other);
    assert(other.stacks == state.stacks);

    // Re-scattering replaces existing food.
    disperseFood(state);
    assert(foodRemaining(state) == naturalFood + 2 * feederSpecs[0].drops);
    rescatterFood(state);
    assert(foodRemaining(state) == feederSpecs[0].drops);
}

unittest
{
    // A second kind of feeder: the Fish Pond is limited to one per round.
    GameState state;
    newGame(state, 1);

    selectFeeder(state, FeederKind.FISH_POND);
    toggleFeeder(state, 40);
    toggleFeeder(state, 10);                         // refused: only one pond
    assert(state.feeders.length == 1);
    assert(state.feeders[0].kind == FeederKind.FISH_POND);

    selectFeeder(state, FeederKind.BIRD_FEEDER);
    toggleFeeder(state, 10);                         // an ordinary feeder is fine
    assert(state.feeders.length == 2);

    toggleFeeder(state, 40);                         // pick the pond back up...
    assert(feedersOfKind(state, FeederKind.FISH_POND) == 0);

    selectFeeder(state, FeederKind.FISH_POND);       // ...and it can be placed again
    toggleFeeder(state, 41);
    assert(feedersOfKind(state, FeederKind.FISH_POND) == 1);
}

unittest
{
    // A pond scatters only what its table allows, and only within its radius.
    GameState state;
    newGame(state, 3);
    clearAllFood(state);                            // only the pond's profile is under test

    selectFeeder(state, FeederKind.FISH_POND);
    toggleFeeder(state, 40);
    disperseFood(state);

    const FeederSpec pond = feederSpecs[FeederKind.FISH_POND];
    assert(foodRemaining(state) == pond.drops);

    foreach (i; 0 .. GRID_CELLS)
    {
        foreach (k; 0 .. state.stacks[i].count)
        {
            FoodType type = state.stacks[i].items[k];
            assert(type == FoodType.INSECT || type == FoodType.FISH);

            int dRow = i / GRID_SIZE - 4;
            int dCol = i % GRID_SIZE - 4;
            if (dRow < 0) dRow = -dRow;
            if (dCol < 0) dCol = -dCol;
            assert(dRow <= pond.radius && dCol <= pond.radius);
        }
    }
}

unittest
{
    // Remaining feeder placements by type.
    GameState state;
    newGame(state, 1);
    assert(feedersAvailable(state, FeederKind.BIRD_FEEDER) == FEEDER_COUNT);
    assert(feedersAvailable(state, FeederKind.FISH_POND) == 1);
    assert(feedersAvailable(state, FeederKind.HUMMINGBIRD_FEEDER) == 0);

    selectFeeder(state, FeederKind.FISH_POND);
    toggleFeeder(state, 40);
    assert(feedersAvailable(state, FeederKind.BIRD_FEEDER) == FEEDER_COUNT - 1);
    assert(feedersAvailable(state, FeederKind.FISH_POND) == 0);
}

unittest
{
    // Corner feeders still scatter every item when nearby piles are full.
    GameState state;
    newGame(state, 17);
    clearAllFood(state);
    toggleFeeder(state, 0);

    const FeederSpec spec = feederSpecs[FeederKind.BIRD_FEEDER];
    int[] nearby = cellsAround(0, spec.radius);
    foreach (cell; nearby)
    {
        foreach (_; 0 .. MAX_STACK)
            assert(pushFood(state.stacks[cell], FoodType.SEED));
    }

    int before = foodRemaining(state);
    disperseFood(state);
    assert(foodRemaining(state) == before + spec.drops);

    foreach (cell; 0 .. GRID_CELLS)
        assert(state.stacks[cell].count <= MAX_STACK);
    assert(state.stacks[0].count == 0); // Food never lands underneath its feeder.
}

unittest
{
    // Edge feeders must place every drop on an in-bounds cell.
    const int[8] edgeCells = [0, 4, 8, 36, 44, 72, 76, 80];
    foreach (feederCell; edgeCells)
    {
        GameState state;
        newGame(state, 29);
        clearAllFood(state);
        toggleFeeder(state, feederCell);
        disperseFood(state);

        assert(foodRemaining(state) == feederSpecs[FeederKind.BIRD_FEEDER].drops);
        assert(state.stacks[feederCell].count == 0);
        foreach (cell; 0 .. GRID_CELLS)
            assert(state.stacks[cell].count <= MAX_STACK);
    }
}


unittest
{
    // The drought boss reduces each feeder's drops, but never below one.
    GameState state;
    newGame(state, 77);
    state.feeders ~= Feeder(FeederKind.BIRD_FEEDER, 40);
    state.run.campaign.activeBossChallengeId = "boss_drought";
    disperseFood(state);
    assert(foodRemaining(state) == 5 + feederSpecs[FeederKind.BIRD_FEEDER].drops - 1);
}

unittest
{
    // The Feeder Researcher adds one drop per feeder and can offset a drought.
    GameState state;
    newGame(state, 78);
    state.feeders ~= Feeder(FeederKind.BIRD_FEEDER, 40);
    state.run.campaign.ownedBirderIds ~= "feeder_researcher";
    state.run.campaign.activeBossChallengeId = "boss_drought";
    disperseFood(state);
    assert(foodRemaining(state) == 5 + feederSpecs[FeederKind.BIRD_FEEDER].drops);
}


unittest
{
    GameState state;
    newGame(state, 91);
    assert(!feederUnlocked(state, FeederKind.DENSE_FEEDER));
    selectFeeder(state, FeederKind.DENSE_FEEDER);
    assert(state.selectedFeeder == FeederKind.BIRD_FEEDER);
    state.run.unlockedFeeders[FeederKind.DENSE_FEEDER] = true;
    selectFeeder(state, FeederKind.DENSE_FEEDER);
    assert(state.selectedFeeder == FeederKind.DENSE_FEEDER);
    assert(feedersAvailable(state, FeederKind.DENSE_FEEDER) == 1);
}

unittest
{
    // Each specialized feeder drops only its intended foods and respects its range.
    foreach (kind; [FeederKind.HUMMINGBIRD_FEEDER, FeederKind.BUG_CATCHER,
                    FeederKind.BERRY_BUSH, FeederKind.DENSE_FEEDER])
    {
        GameState state;
        newGame(state, 91);
        clearAllFood(state);
        state.run.unlockedFeeders[kind] = true;
        state.feeders ~= Feeder(kind, 40);
        disperseFood(state);

        const FeederSpec spec = feederSpecs[kind];
        assert(spec.weights[FoodType.EGG] == 0); // eggs are nest stores, never feeder drops
        assert(foodRemaining(state) == spec.drops);
        if (kind == FeederKind.DENSE_FEEDER)
        {
            assert(spec.radius == 1);
            assert(spec.drops == 8);                // twice the standard feeder's four drops
        }

        foreach (cell; 0 .. GRID_CELLS)
        {
            foreach (k; 0 .. state.stacks[cell].count)
            {
                FoodType type = state.stacks[cell].items[k];
                assert(spec.weights[type] > 0);
                int dRow = cell / GRID_SIZE - 4;
                int dCol = cell % GRID_SIZE - 4;
                if (dRow < 0) dRow = -dRow;
                if (dCol < 0) dCol = -dCol;
                assert(dRow <= spec.radius && dCol <= spec.radius);
            }
        }
    }
}

unittest
{
    GameState state;
    newGame(state, 92);
    clearAllFood(state);
    state.run.campaign.ownedTrinketIds ~= "can_of_worms";
    pushSpawnedFood(state, 40, FoodType.WORM);
    assert(state.stacks[40].count == 2);
    assert(state.stacks[40].items[0] == FoodType.WORM);
    assert(state.stacks[40].items[1] == FoodType.WORM);
}

 unittest
 {
    GameState state;
    newGame(state, 73);
    state.run.eggs = IN_ROUND_EXTRA_FEEDER_COST - 1;
    assert(!purchaseExtraFeeder(state));
    assert(state.run.extraFeeders == 0);
    state.run.eggs++;
    assert(purchaseExtraFeeder(state));
    assert(state.run.eggs == 0 && state.run.extraFeeders == 1);
    state.run.eggs = 99;
    state.run.extraFeeders = MAX_EXTRA_FEEDERS;
    assert(!purchaseExtraFeeder(state));
 }
