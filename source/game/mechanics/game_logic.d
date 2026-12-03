module game_logic;

// Re-exports the gameplay modules and contains tests spanning multiple systems.
// A run contains rounds; each round contains player turns followed by a shop visit.
// Scoring and other modifiers are applied through rules.d.

public import game_state;
public import grid;
public import nests;
public import rounds;
public import feeding;
public import placement;
public import turn_order;
public import resolution;

version (unittest)
{
    import birds : BirdKind;
    import food : FoodType, foodPoints;
    import rules : insertRule, bumperCrop, dawnChorus, tailwind;
    import test_support;
}

unittest
{
    // Modifiers run through the rule engine.
    GameState state = freshBirdPhase();
    insertRule(state.activeRules, bumperCrop(1));
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    resolveAll(state);
    // Seed (1) + Sparrow specialty (1) + Forager's Compass (1), then +2 for route completion.
    assert(state.score == foodPoints(FoodType.SEED) + 2 + ROUTE_COMPLETION_POINTS);

    // An initiative rule changes turn order.
    GameState order = freshBirdPhase();
    place(order, 0, BirdKind.FINCH, 3);
    place(order, 1, BirdKind.CHICKADEE, 5);
    assert(currentTurnOrder(order) == [1, 0]);
    insertRule(order.activeRules, dawnChorus());
    assert(currentTurnOrder(order) == [0, 1]);

    // Migration Analyst increases initiative, not movement distance.
    GameState fast = freshBirdPhase();
    insertRule(fast.activeRules, tailwind(2));
    place(fast, 0, BirdKind.SPARROW, 3);
    beginFlight(fast);
    resolveNextTurn(fast);
    assert(fast.placed[0].progress == 1);
    assert(fast.phase == Phase.RESOLVING);
}

unittest
{
    // A new game resets the run.
    GameState state = freshBirdPhase();
    state.phase = Phase.RESULTS;
    state.playerTurn = PLAYER_TURNS_PER_ROUND;
    state.run.eggs = 7;
    state.run.extraFeeders = 1;
    state.run.bonusBirds ~= BirdKind.OSPREY;
    state.score = 12;
    insertRule(state.activeRules, bumperCrop(1));

    startNextRound(state);
    assert(state.run.round == 2);
    assert(state.run.eggs == 7);
    assert(state.activeRules.length == 1);
    assert(state.phase == Phase.PLACING);
    assert(state.score == 0);                        // per-round values reset
    assert(feedersLeft(state) == FEEDER_COUNT + 1);

    // Skipping is only allowed between rounds.
    state.phase = Phase.PLACING;
    startNextRound(state);
    assert(state.run.round == 2);

    // Redeal the round without resetting the run.
    restartRound(state, 5);
    assert(state.seed == 5);
    assert(state.run.eggs == 7);

    newGame(state, 9);
    assert(state.run.round == 1);
    assert(state.run.eggs == 0);
    assert(state.run.extraFeeders == 0);
    assert(state.run.bonusBirds.length == 0);
    assert(state.activeRules.length == 0);
}
