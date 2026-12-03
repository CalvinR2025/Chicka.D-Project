module placement;

// Bird placement and flight startup. Food scatters only when flight begins.

import feeding;
import game_state;
import nests;
import turn_order;

version (unittest)
{
    import birds : BirdKind;
    import rounds;
}

// Phase 2: placing birds

// Click a card to select it; click it again to put it back.
void selectCard(ref GameState state, int index)
{
    if (state.phase != Phase.PLACING || index < 0 || index >= HAND_SIZE)
        return;

    if (state.handUsed[index])
        return;

    state.selectedCard = (state.selectedCard == index) ? -1 : index;
}

// Put the selected bird in a nest. It does not fly until the round resolves.
void placeBird(ref GameState state, int nest)
{
    if (state.phase != Phase.PLACING || state.selectedCard < 0)
        return;

    if (nest < 0 || nest >= NEST_COUNT || state.nestBird[nest] != -1)
        return;

    PlacedBird bird;
    bird.kind = state.hand[state.selectedCard];
    bird.nest = nest;
    bird.handSlot = state.selectedCard;
    bird.path = flightPath(bird.kind, nest);

    state.nestBird[nest] = cast(int) state.placed.length;
    state.placed ~= bird;

    state.handUsed[state.selectedCard] = true;
    state.selectedCard = -1;
}

// Take a placed bird back into the hand.
void removeBird(ref GameState state, int nest)
{
    if (state.phase != Phase.PLACING || nest < 0 || nest >= NEST_COUNT)
        return;

    int index = state.nestBird[nest];
    if (index < 0)
        return;

    // Birds from earlier player turns stay on the board until the round ends.
    if (state.placed[index].locked)
        return;

    state.handUsed[state.placed[index].handSlot] = false;
    state.placed = state.placed[0 .. index] ~ state.placed[index + 1 .. $];

    // Indices after the removed bird shifted, so rebuild the nest table.
    state.nestBird[] = -1;
    foreach (i, bird; state.placed)
    {
        // Eaten birds stay in the round history, but never reclaim a nest.
        if (!bird.eaten && bird.nest >= 0 && bird.nest < NEST_COUNT)
            state.nestBird[bird.nest] = cast(int) i;
    }
}

// Require at least one bird to start flight.
bool canBeginFlight(ref const(GameState) state)
{
    if (state.phase != Phase.PLACING)
        return false;

    foreach (bird; state.placed)
    {
        if (!bird.eaten)
            return true;
    }
    return false;
}

// Lock in the placements and start the flight, without scattering any food.
void beginFlight(ref GameState state)
{
    if (!canBeginFlight(state))
        return;

    state.selectedCard = -1;
    state.turnOrder = currentTurnOrder(state);
    state.turnIndex = 0;
    state.pass = 1;
    state.phase = Phase.RESOLVING;
}

// Normal startup requires a feeder and a bird.
bool canStartFlight(ref const(GameState) state)
{
    return canBeginFlight(state) && state.feeders.length > 0;
}

// Scatter food and begin flight after all placements are locked in.
void startFlight(ref GameState state)
{
    if (!canStartFlight(state))
        return;

    disperseFood(state);
    beginFlight(state);
}

unittest
{
    // Allow newly placed birds to be recalled.
    GameState state;
    newGame(state, 1);
    state.hand[0] = BirdKind.ROBIN;
    selectCard(state, 0);
    placeBird(state, 5);
    assert(state.handUsed[0]);
    assert(state.nestBird[5] == 0);

    removeBird(state, 5);
    assert(!state.handUsed[0]);
    assert(state.placed.length == 0);
    assert(state.nestBird[5] == -1);

    // Can't begin with nothing placed.
    beginFlight(state);
    assert(state.phase == Phase.PLACING);
}

unittest
{
    GameState state;
    state.phase = Phase.PLACING;
    PlacedBird eaten;
    eaten.kind = BirdKind.SPARROW;
    eaten.eaten = true;
    state.placed ~= eaten;
    assert(!canBeginFlight(state));
}

unittest
{
    // Starting the flight needs a feeder and a bird, and scatters the food.
    GameState state;
    newGame(state, 1);
    state.hand[0] = BirdKind.ROBIN;
    selectCard(state, 0);
    placeBird(state, 5);
    assert(!canStartFlight(state));                 // no feeder yet

    toggleFeeder(state, 40);
    assert(canStartFlight(state));
    assert(foodRemaining(state) == 5);              // only five flowers spawn naturally; eggs stay in nests

    startFlight(state);
    assert(state.phase == Phase.RESOLVING);
    assert(foodRemaining(state) > 0);
}

unittest
{
    // Earlier-turn birds remain locked in their nests.
    GameState state;
    newGame(state, 1);
    state.hand[0] = BirdKind.ROBIN;
    selectCard(state, 0);
    placeBird(state, 5);

    state.placed[0].locked = true;
    removeBird(state, 5);
    assert(state.placed.length == 1);
    assert(state.nestBird[5] == 0);
}

unittest
{
    // Removing a bird must not restore the nest reference of an eaten bird.
    GameState state;
    state.phase = Phase.PLACING;

    PlacedBird eaten;
    eaten.kind = BirdKind.SPARROW;
    eaten.nest = 5;
    eaten.handSlot = -1;
    eaten.eaten = true;
    eaten.finished = true;
    state.placed ~= eaten;

    PlacedBird removable;
    removable.kind = BirdKind.ROBIN;
    removable.nest = 6;
    removable.handSlot = 0;
    state.placed ~= removable;
    state.handUsed[0] = true;
    state.nestBird[6] = 1;

    removeBird(state, 6);
    assert(state.nestBird[5] == -1);
    assert(state.nestBird[6] == -1);
}
