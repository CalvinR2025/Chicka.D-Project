module devtools;

// Test helpers used by the in-game developer panel.

import birds;
import food;
import game_logic;
import rules;
import shop;
import std.random : Random, uniform, unpredictableSeed;

// Add one food item to a tile.
void addFood(ref GameState state, int cell, FoodType type)
{
    if (cell < 0 || cell >= GRID_CELLS)
        return;

    pushFood(state.stacks[cell], type);
}

// Remove the top food item from a tile.
void removeFood(ref GameState state, int cell)
{
    if (cell < 0 || cell >= GRID_CELLS || state.stacks[cell].count == 0)
        return;

    state.stacks[cell].count--;
}

// Fill any remaining feeders on random empty cells.
void autoPlaceFeeders(ref GameState state)
{
    if (state.phase != Phase.PLACING)
        return;

    auto rng = Random(unpredictableSeed);

    while (feedersLeft(state) > 0)
    {
        int cell = uniform(0, GRID_CELLS, rng);
        if (feederIndexAt(state, cell) < 0)
            toggleFeeder(state, cell);
    }
}

// Put every card still in the hand into a random empty nest.
void autoPlaceBirds(ref GameState state)
{
    if (state.phase != Phase.PLACING)
        return;

    auto rng = Random(unpredictableSeed);

    for (int slot = 0; slot < HAND_SIZE; slot++)
    {
        if (state.handUsed[slot])
            continue;

        int nest = uniform(0, NEST_COUNT, rng);
        while (state.nestBird[nest] != -1)
            nest = (nest + 1) % NEST_COUNT;

        selectCard(state, slot);
        placeBird(state, nest);
    }
}

// Give eggs to test the shop.
void addEggs(ref GameState state, int amount)
{
    state.run.eggs += amount;
}

// Finish the round and open the shop.
void skipToShop(ref GameState state)
{
    for (int turn = 0; turn <= PLAYER_TURNS_PER_ROUND; turn++)
    {
        if (state.phase == Phase.PLACING)
        {
            autoPlaceFeeders(state);

            if (state.placed.length == 0)
                autoPlaceBirds(state);

            startFlight(state);
        }

        if (state.phase == Phase.RESOLVING)
            resolveAll(state);

        if (state.phase != Phase.RESULTS)
            return;

        if (roundComplete(state))
        {
            enterShop(state);
            return;
        }

        startNextTurn(state);
    }
}

// Cycle the selected card to the next bird type.
void swapSelectedCard(ref GameState state)
{
    if (state.phase != Phase.PLACING || state.selectedCard < 0)
        return;

    int next = (cast(int) state.hand[state.selectedCard] + 1) % cast(int) BIRD_KIND_COUNT;
    state.hand[state.selectedCard] = cast(BirdKind) next;
}

// Example modifiers (from rules.d)

int exampleRuleCount()
{
    return cast(int) exampleRules().length;
}

string exampleRuleName(int which)
{
    return exampleRules()[which].name;
}

bool exampleRuleActive(ref const(GameState) state, int which)
{
    string name = exampleRuleName(which);

    foreach (rule; state.activeRules)
    {
        if (rule.name == name)
            return true;
    }
    return false;
}

// Switch one example modifier on or off.
void toggleExampleRule(ref GameState state, int which)
{
    if (which < 0 || which >= exampleRuleCount())
        return;

    Rule chosen = exampleRules()[which];

    Rule[] kept;
    bool wasActive = false;
    foreach (rule; state.activeRules)
    {
        if (rule.name == chosen.name)
            wasActive = true;
        else
            kept ~= rule;
    }

    if (wasActive)
        state.activeRules = kept;
    else
        insertRule(state.activeRules, chosen);
}

unittest
{
    GameState state;
    newGame(state, 3);

    autoPlaceFeeders(state);
    assert(feedersLeft(state) == 0);

    autoPlaceBirds(state);
    assert(state.placed.length == HAND_SIZE);

    startFlight(state);
    assert(state.phase == Phase.RESOLVING);
    resolveAll(state);
    assert(state.phase == Phase.RESULTS);

    toggleExampleRule(state, 0);
    assert(exampleRuleActive(state, 0));
    toggleExampleRule(state, 0);
    assert(!exampleRuleActive(state, 0));
}

unittest
{
    GameState state;
    newGame(state, 3);

    addFood(state, 5, FoodType.FISH);
    assert(state.stacks[5].count == 1);
    removeFood(state, 5);
    assert(state.stacks[5].count == 0);
}

unittest
{
    // Skip straight to the shop from a fresh round.
    GameState state;
    newGame(state, 4);
    skipToShop(state);
    assert(state.phase == Phase.SHOP);

    addEggs(state, 5);
    assert(state.run.eggs >= 5);
}
