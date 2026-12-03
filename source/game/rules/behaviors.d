module behaviors;

// Selects food from a bird's route according to its Behavior.

import birds : BirdCard, BirdKind, Behavior, birdCards;
import food : FoodStack, FoodType, foodPoints, pushFood;
import game_state;

struct Candidate
{
    int cell;
    int index;         // position within the tile's stack
    FoodType type;
    bool previousRound;
}

// Find the next acceptable item on the route. Returns false when none qualifies.
bool findFood(ref GameState state, const(int)[] window,
                      ref const(BirdCard) card, out Candidate pick)
{
    bool found = false;
    int bestRank = 0;

    foreach (cell; window)
    {
        FoodStack* stack = &state.stacks[cell];
        if (stack.count == 0)
            continue;

        if (card.behavior == Behavior.LEFTOVERS && !state.visited[cell])
            continue;

        for (int i = stack.count - 1; i >= 0; i--)
        {
            FoodType type = stack.items[i];

            if (card.behavior == Behavior.ONLY_TYPE && type != card.diet)
                continue;
            // Flowers are nectar resources. Eggs are held at nests and are
            // raided by Crows through resolution.d, never eaten from grid piles.
            if (type == FoodType.FLOWER && card.diet != FoodType.FLOWER)
                continue;
            if (type == FoodType.EGG)
                continue;

            int rank = 0;
            if (card.behavior == Behavior.BEST)
                rank = foodPoints(type);
            else if (card.behavior == Behavior.PILE)
                rank = stack.count;
            else if (card.behavior == Behavior.SCAVENGE)
                rank = (stack.previousRound[i] ? 1000 : 0) + foodPoints(type);

            if (!found || rank > bestRank)
            {
                found = true;
                bestRank = rank;
                pick = Candidate(cell, i, type, stack.previousRound[i]);
            }

            // The simple behaviors take the first acceptable item they see.
            if (card.behavior != Behavior.BEST && card.behavior != Behavior.PILE
                && card.behavior != Behavior.SCAVENGE)
                return true;
        }
    }

    return found;
}

unittest
{
    // FIRST: the first acceptable item, from the top of the first non-empty pile.
    GameState state;
    state.stacks[5].items[0] = FoodType.SEED;
    state.stacks[5].items[1] = FoodType.BERRY;
    state.stacks[5].count = 2;

    int[] window = [4, 5];
    Candidate pick;
    assert(findFood(state, window, birdCards[BirdKind.SPARROW], pick));
    assert(pick == Candidate(5, 1, FoodType.BERRY, false));
}

unittest
{
    // LEFTOVERS: tiles nobody has flown over yet are off limits.
    GameState state;
    state.stacks[5].items[0] = FoodType.SEED;
    state.stacks[5].count = 1;

    int[] window = [5];
    Candidate pick;
    assert(!findFood(state, window, birdCards[BirdKind.CUCKOO], pick));

    state.visited[5] = true;
    assert(findFood(state, window, birdCards[BirdKind.CUCKOO], pick));
    assert(pick.cell == 5);
}


unittest
{
    // PILE selects the tallest pile among all cells in its search window.
    GameState state;
    state.stacks[3].items[0] = FoodType.SEED;
    state.stacks[3].count = 1;
    state.stacks[12].items[0] = FoodType.SEED;
    state.stacks[12].items[1] = FoodType.BERRY;
    state.stacks[12].count = 2;

    int[] window = [3, 12];
    Candidate pick;
    BirdCard pileCard = birdCards[BirdKind.OWL];
    pileCard.behavior = Behavior.PILE;
    assert(findFood(state, window, pileCard, pick));
    assert(pick.cell == 12);
    assert(pick.type == FoodType.BERRY);
}


unittest
{
    GameState state;
    pushFood(state.stacks[10], FoodType.FLOWER);
    pushFood(state.stacks[11], FoodType.EGG); // legacy/save data must not make eggs grid food
    Candidate pick;
    int[] flowerCell = [10];
    int[] eggCell = [11];
    assert(findFood(state, flowerCell, birdCards[BirdKind.HUMMINGBIRD], pick));
    assert(!findFood(state, flowerCell, birdCards[BirdKind.SPARROW], pick));
    assert(!findFood(state, eggCell, birdCards[BirdKind.CROW], pick));
    assert(!findFood(state, eggCell, birdCards[BirdKind.ROBIN], pick));
}

unittest
{
    GameState state;
    pushFood(state.stacks[10], FoodType.BERRY, true);
    Candidate pick;
    int[] window = [10];
    assert(findFood(state, window, birdCards[BirdKind.VULTURE], pick));
    assert(pick.previousRound);
}

unittest
{
    // Vulture prioritizes previous-round food over a fresher, higher-value item.
    GameState state;
    pushFood(state.stacks[10], FoodType.FISH, false);
    pushFood(state.stacks[11], FoodType.SEED, true);
    Candidate pick;
    int[] window = [10, 11];
    assert(findFood(state, window, birdCards[BirdKind.VULTURE], pick));
    assert(pick.cell == 11);
    assert(pick.type == FoodType.SEED);
    assert(pick.previousRound);
}
