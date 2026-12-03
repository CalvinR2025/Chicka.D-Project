module rounds;

// Starts runs, rounds, and player turns.
// Board and round totals persist between turns; a new round clears the board.

import birds : BirdKind, BIRD_KIND_COUNT, allBirdKinds;
import game_state;
import feeders : FeederKind;
import food : FoodType, FoodStack, pushFood, removeFoodType, markFoodAsPreviousRound;
import rules : Rule;
import std.random : Random, randomShuffle, unpredictableSeed, uniform;

version (unittest)
{
    import feeders : Feeder;
}

// Copies of every bird the player starts with. Bought birds add to this.
enum COPIES_PER_BIRD = 2;

// A brand new run: no eggs, no modifiers, no extra birds.
void newGame(ref GameState state)
{
    newGame(state, unpredictableSeed);
}

void newGame(ref GameState state, uint seed)
{
    Run run = Run.init;
    run.campaign.runSeed = seed;
    run.unlockedFeeders[FeederKind.BIRD_FEEDER] = true;
    run.unlockedFeeders[FeederKind.FISH_POND] = true;
    dealRound(state, seed, run, null);
}

// Restart the round but keep the run. A fixed seed repeats the deal and scatter.
void restartRound(ref GameState state, uint seed)
{
    Run run = state.run;
    Rule[] rules = state.activeRules;
    dealRound(state, seed, run, rules);
}

// Player turns

bool roundComplete(ref const(GameState) state)
{
    return state.playerTurn >= PLAYER_TURNS_PER_ROUND;
}

bool canStartNextTurn(ref const(GameState) state)
{
    return state.phase == Phase.RESULTS && !roundComplete(state);
}

// Deal a fresh hand while keeping the board, score, eggs, run, and modifiers.
void startNextTurn(ref GameState state)
{
    if (!canStartNextTurn(state))
        return;

    GameState next;
    next.run = state.run;
    next.activeRules = state.activeRules;
    next.seed = state.seed;
    next.dispersals = state.dispersals;      // so each turn scatters differently
    next.feeders = state.feeders;            // the board stays until the round ends
    next.returnStreak = state.returnStreak;
    next.selectedFeeder = state.selectedFeeder;
    next.stacks = state.stacks;
    foreach (ref stack; next.stacks)
        removeFoodType(stack, FoodType.EGG);
    next.mobbingChickadee = state.mobbingChickadee;
    next.mobbingCenter = state.mobbingCenter;

    foreach (bird; state.placed)
    {
        PlacedBird again;
        again.kind = bird.kind;
        again.nest = bird.nest;
        again.path = bird.path;
        again.handSlot = -1;
        again.locked = true;
        again.hasHunted = bird.hasHunted;
        again.scoreSuppressed = bird.scoreSuppressed;
        again.mobbingProtected = bird.mobbingProtected;
        again.roundPointsEarned = bird.roundPointsEarned;
        // A Raven can find a Trinket after each hungry return, once per flight.
        again.ravenRewardAttempted = false;

        // A predator's catch removes the bird for the rest of this round.
        if (bird.eaten)
        {
            again.started = true;
            again.finished = true;
            again.eaten = true;
            again.progress = cast(int) again.path.length;
        }

        // Eaten birds remain in the history but no longer reserve a nest.
        if (!again.eaten && again.nest >= 0 && again.nest < NEST_COUNT)
            next.nestBird[again.nest] = cast(int) next.placed.length;
        next.placed ~= again;
    }
    // Nest eggs survive player turns, even though each bird gets a fresh flight record.
    next.nestEggs = state.nestEggs;
    next.playerTurn = state.playerTurn + 1;
    next.score = state.score;
    next.eggsEarned = state.eggsEarned;
    next.turnStartScore = state.score;
    next.turnStartEggs = state.eggsEarned;

    dealHand(next);
    state = next;
}

// Rounds

// The next round needs the current one to be finished (or the shop to be open).
bool canStartNextRound(ref const(GameState) state)
{
    return (state.phase == Phase.RESULTS && roundComplete(state)) || state.phase == Phase.SHOP;
}

// Start a new round while preserving run upgrades and resources.
void startNextRound(ref GameState state)
{
    if (!canStartNextRound(state))
        return;

    Run run = state.run;
    run.round++;
    // Food left on the board survives into the next round and is marked stale.
    // New feeder drops remain fresh, giving Vultures a clear scavenging target.
    foreach (i; 0 .. GRID_CELLS)
    {
        run.previousFood[i] = state.stacks[i];
        // Eggs belong to nests, never to grid food piles. This also cleans up
        // old saves created before eggs were removed from the board.
        removeFoodType(run.previousFood[i], FoodType.EGG);
        markFoodAsPreviousRound(run.previousFood[i]);
    }
    Rule[] rules = state.activeRules;
    dealRound(state, state.seed + 1, run, rules);
}

private void dealRound(ref GameState state, uint seed, Run run, Rule[] rules)
{
    state = GameState.init;
    state.run = run;
    state.activeRules = rules;
    state.seed = seed;
    state.stacks = run.previousFood;

    // Do not reintroduce egg clutches from a pre-change save or checkpoint.
    foreach (ref stack; state.stacks)
        removeFoodType(stack, FoodType.EGG);

    // Flowers appear naturally once per round. Eggs are laid and stored in
    // nestEggs when birds return; they are never spawned as grid resources.
    auto rng = Random(seed ^ 0x9E3779B9u);
    bool[GRID_CELLS] occupied;
    foreach (_; 0 .. 5)
    {
        int cell;
        do
        {
            int row = uniform(1, GRID_SIZE - 1, rng);
            int col = uniform(1, GRID_SIZE - 1, rng);
            cell = row * GRID_SIZE + col;
        } while (occupied[cell]);
        occupied[cell] = true;
        pushFood(state.stacks[cell], FoodType.FLOWER);
    }

    dealHand(state);
}

// The flock

// How many copies of each bird the player owns.
int[BIRD_KIND_COUNT] flockCounts(ref const(Run) run)
{
    int[BIRD_KIND_COUNT] counts;

    foreach (kind; allBirdKinds)
        counts[kind] = COPIES_PER_BIRD;

    foreach (kind; run.bonusBirds)
        counts[kind]++;

    return counts;
}

// The total number of bird cards the player owns.
int flockSize(ref const(Run) run)
{
    int total = 0;
    foreach (count; flockCounts(run))
        total += count;

    return total;
}

// Build the draw pile from birds not already on the board.
BirdKind[] drawPile(ref const(GameState) state)
{
    BirdKind[] pile;
    foreach (kind; allBirdKinds)
    {
        foreach (copy; 0 .. COPIES_PER_BIRD)
            pile ~= kind;
    }
    foreach (kind; state.run.bonusBirds)
        pile ~= kind;

    foreach (bird; state.placed)
    {
        for (int i = 0; i < cast(int) pile.length; i++)
        {
            if (pile[i] == bird.kind)
            {
                pile = pile[0 .. i] ~ pile[i + 1 .. $];
                break;
            }
        }
    }

    return pile;
}

// Shuffle the draw pile and deal this turn's hand.
private void dealHand(ref GameState state)
{
    BirdKind[] deck = drawPile(state);

    auto rng = Random(state.seed + 101u * cast(uint) (state.playerTurn - 1));
    randomShuffle(deck, rng);

    for (int i = 0; i < HAND_SIZE; i++)
        state.hand[i] = deck[i];
}

unittest
{
    // The same seed deals the same hand.
    GameState a;
    GameState b;
    newGame(a, 7);
    newGame(b, 7);
    assert(a.hand == b.hand);
    assert(a.seed == 7);
    assert(a.phase == Phase.PLACING);
    assert(a.playerTurn == 1);
}

unittest
{
    // New turn: keep round totals and board; reset the hand and nest placements.
    GameState state;
    newGame(state, 7);
    foreach (ref stack; state.stacks) stack.count = 0;
    state.feeders ~= Feeder(FeederKind.FISH_POND, 40);
    pushFood(state.stacks[41], FoodType.SEED);
    state.visited[41] = true;
    state.score = 12;
    state.eggsEarned = 3;
    state.run.eggs = 5;
    state.phase = Phase.RESULTS;
    assert(!roundComplete(state));

    // A bird that has flown this turn, resting on its eggs.
    PlacedBird flown;
    flown.kind = BirdKind.SPARROW;
    flown.nest = 3;
    flown.path = [3, 12, 21, 30];
    flown.handSlot = 0;
    flown.progress = 4;
    flown.started = true;
    flown.finished = true;
    flown.foodEaten = 2;
    flown.eggsLaid = 2;
    state.placed ~= flown;
    state.nestBird[3] = 0;
    state.nestEggs[3] = 2;
    pushFood(state.stacks[41], FoodType.EGG); // old/pre-change grid data is sanitized on turn deal

    startNextTurn(state);
    assert(state.playerTurn == 2);
    assert(state.score == 12 && state.eggsEarned == 3 && state.run.eggs == 5);
    assert(state.turnStartScore == 12 && state.turnStartEggs == 3);
    assert(state.phase == Phase.PLACING);
    assert(state.placed.length == 1);                // the bird stays in its nest...
    assert(state.nestBird[3] == 0);
    assert(state.nestEggs[3] == 2);
    assert(state.placed[0].locked && state.placed[0].handSlot == -1);
    assert(!state.placed[0].started && !state.placed[0].finished);   // ...and flies again from scratch
    assert(state.placed[0].progress == 0 && state.placed[0].foodEaten == 0 && state.placed[0].eggsLaid == 0);
    assert(state.placed[0].path == [3, 12, 21, 30]);
    assert(state.feeders.length == 1);               // the board carries over...
    assert(state.stacks[41].count == 1);             // ...with any food left on it
    assert(state.stacks[41].items[0] == FoodType.SEED); // ...but no grid eggs
    assert(!state.visited[41]);                      // but each flight starts with a clean slate
    assert(state.seed == 7 && state.run.round == 1);

    // Not allowed in the middle of a turn.
    startNextTurn(state);
    assert(state.playerTurn == 2);

    state.phase = Phase.RESULTS;
    startNextTurn(state);
    assert(state.playerTurn == 3);
    assert(roundComplete(state));

    // Not allowed once the round is complete.
    state.phase = Phase.RESULTS;
    startNextTurn(state);
    assert(state.playerTurn == 3);
}


unittest
{
    // A bird's hunt and mobbing state persists across player turns in the round.
    GameState state;
    newGame(state, 7);
    state.phase = Phase.RESULTS;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 3;
    hawk.path = [3, 12, 21, 30];
    hawk.hasHunted = true;
    hawk.scoreSuppressed = true;
    state.placed ~= hawk;
    state.nestBird[3] = 0;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 4;
    sparrow.path = [4, 13, 22];
    sparrow.mobbingProtected = true;
    sparrow.mobbingRecalled = true;
    state.placed ~= sparrow;
    state.nestBird[4] = 1;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 5;
    chickadee.path = [40];
    state.placed ~= chickadee;
    state.nestBird[5] = 2;
    state.mobbingChickadee = 2;
    state.mobbingCenter = 40;

    startNextTurn(state);

    assert(state.placed.length == 3);
    assert(state.placed[0].kind == BirdKind.HAWK);
    assert(state.placed[0].hasHunted);
    assert(state.placed[0].scoreSuppressed);
    assert(state.placed[1].mobbingProtected);
    assert(!state.placed[1].mobbingRecalled); // Only the temporary rally flight resets.
    assert(state.mobbingChickadee == 2);
    assert(state.mobbingCenter == 40);
    assert(state.mobbingZones.length == 0);
}

unittest
{
    // Raven's no-food reward chance is refreshed on each fresh flight.
    GameState state;
    newGame(state, 15);
    state.phase = Phase.RESULTS;
    PlacedBird raven;
    raven.kind = BirdKind.RAVEN;
    raven.nest = 3;
    raven.handSlot = -1;
    raven.locked = true;
    raven.path = [3, 12, 21, 30];
    raven.started = true;
    raven.finished = true;
    raven.ravenRewardAttempted = true;
    state.placed ~= raven;
    state.nestBird[3] = 0;
    startNextTurn(state);
    assert(state.placed[0].kind == BirdKind.RAVEN);
    assert(!state.placed[0].ravenRewardAttempted);
}

unittest
{
    // Advance the seed and start the next round, keeping the current run.
    GameState state;
    newGame(state, 7);
    foreach (ref stack; state.stacks) stack.count = 0;
    state.run.eggs = 5;
    state.score = 12;
    state.phase = Phase.RESULTS;

    startNextRound(state);                           // only turn 1 of the round is done
    assert(state.run.round == 1);

    state.feeders ~= Feeder(FeederKind.BIRD_FEEDER, 40);
    pushFood(state.stacks[41], FoodType.SEED);

    state.playerTurn = PLAYER_TURNS_PER_ROUND;
    startNextRound(state);
    assert(state.run.round == 2);
    assert(state.feeders.length == 0);
    bool foundStaleSeed;
    foreach (i; 0 .. state.stacks[41].count)
        if (state.stacks[41].items[i] == FoodType.SEED && state.stacks[41].previousRound[i])
            foundStaleSeed = true;
    assert(foundStaleSeed); // leftover food carries into the new round for Vultures
    assert(state.placed.length == 0);
    assert(state.run.eggs == 5);
    assert(state.seed == 8);
    assert(state.score == 0);                        // per-round values reset
    assert(state.playerTurn == 1);
    assert(state.phase == Phase.PLACING);

    // Not allowed from the middle of a round.
    startNextRound(state);
    assert(state.run.round == 2);

    // Redealing keeps the run too, and a new game wipes it.
    restartRound(state, 3);
    assert(state.seed == 3 && state.run.eggs == 5);

    newGame(state, 9);
    assert(state.run.round == 1 && state.run.eggs == 0);
}

unittest
{
    // Every new round naturally generates five flowers and no grid eggs.
    GameState state;
    newGame(state, 23);
    int flowers;
    int eggs;
    foreach (cell; 0 .. GRID_CELLS)
    {
        foreach (i; 0 .. state.stacks[cell].count)
        {
            if (state.stacks[cell].items[i] == FoodType.FLOWER) flowers++;
            if (state.stacks[cell].items[i] == FoodType.EGG) eggs++;
        }
    }
    assert(flowers == 5);
    assert(eggs == 0);
}

unittest
{
    // Legacy/save data cannot reintroduce eggs as loose grid food on a new round.
    GameState state;
    newGame(state, 57);
    pushFood(state.stacks[40], FoodType.EGG);
    state.phase = Phase.SHOP;
    startNextRound(state);

    foreach (stack; state.stacks)
    {
        foreach (i; 0 .. stack.count)
            assert(stack.items[i] != FoodType.EGG);
    }
}

unittest
{
    // The flock: two of every bird, plus whatever was bought.
    Run run;
    foreach (count; flockCounts(run))
        assert(count == COPIES_PER_BIRD);

    assert(flockSize(run) == cast(int) (BIRD_KIND_COUNT * COPIES_PER_BIRD));

    run.bonusBirds ~= BirdKind.OSPREY;
    assert(flockCounts(run)[BirdKind.OSPREY] == COPIES_PER_BIRD + 1);
    assert(flockSize(run) == cast(int) (BIRD_KIND_COUNT * COPIES_PER_BIRD) + 1);
}

unittest
{
    // Predators are part of the player's ordinary draw pile.
    GameState state;
    newGame(state, 11);

    int hawks = 0;
    int eagles = 0;
    foreach (kind; drawPile(state))
    {
        if (kind == BirdKind.HAWK) hawks++;
        if (kind == BirdKind.EAGLE) eagles++;
    }

    assert(hawks == COPIES_PER_BIRD);
    assert(eagles == COPIES_PER_BIRD);
}

unittest
{
    // Birds already on the board are not dealt again.
    GameState state;
    newGame(state, 1);
    assert(cast(int) drawPile(state).length == flockSize(state.run));

    PlacedBird bird;
    bird.kind = BirdKind.SPARROW;
    state.placed ~= bird;

    BirdKind[] pile = drawPile(state);
    assert(cast(int) pile.length == flockSize(state.run) - 1);

    int sparrows = 0;
    foreach (kind; pile)
    {
        if (kind == BirdKind.SPARROW)
            sparrows++;
    }
    assert(sparrows == COPIES_PER_BIRD - 1);
}

unittest
{
    // An eaten bird does not reclaim its nest when the next player turn is dealt.
    GameState state;
    newGame(state, 7);
    state.phase = Phase.RESULTS;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 2;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 3;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [40];
    sparrow.eaten = true;
    sparrow.finished = true;
    state.placed ~= sparrow;
    state.nestBird[2] = 0;
    state.nestBird[3] = 1;

    // Existing eaten entries are retained, but their nest slot stays free.
    startNextTurn(state);
    assert(state.placed.length == 2);
    assert(state.placed[1].eaten);
    assert(state.nestBird[3] == -1);
}
