module resolution;

// Resolves bird movement, feeding, returns, and egg laying.
// Birds act by initiative until all routes finish. Rules can modify each turn.

import birds : BirdAbility, BirdCard, BirdKind, BIRD_KIND_COUNT, birdCards, isPredator, canHunt, predatorScore, isRareBird, specialtyFoodBonus;
import food : FoodType, foodPoints, removeFoodAt, pushFood;
import game_state;
import behaviors;
import hook_context;
import nests : flightPath, nestEntryCell;
import rounds : roundComplete;
import rules : Hook, HookContext, Rule, insertRule, runHook, bumperCrop, fishFry, fullCrop, goldenNest;
import grid : cellsAround, cellIndex, rowOf, colOf;
import std.random : Random, uniform;

version (unittest)
{
    import placement;
    import rounds : startNextTurn;
    import test_support;
}

enum MOBBING_RADIUS = 2;
// Predators must cross the prey's tile to catch it; adjacent cells are safe.
enum PREDATOR_HUNT_RADIUS = 0;
enum ROUTE_COMPLETION_POINTS = 2;
enum ROUTE_MULTIPLIER_NUMERATOR = 2; // Neutral x1.0: routes award a clear flat completion bonus.
enum MAX_RETURN_STREAK_BONUS = 4;
enum MAX_FOOD_CHAIN = 3;
enum VULTURE_LEFTOVER_BONUS = 1;
enum RAVEN_TRINKET_CHANCE_PERCENT = 25;
enum ORNITHOLOGIST_DUPLICATE_POINTS = 2;
enum BIRD_WATCHER_UNIQUE_POINTS = 2;
enum MOBBING_CALL_BASE_POINTS = 2;

private int countId(const(string)[] ids, string id)
{
    int count = 0;
    foreach (existing; ids)
        if (existing == id) count++;
    return count;
}

private bool hasRouteModifier(ref const(GameState) state, string id)
{
    foreach (modifier; state.run.campaign.routeModifiers)
        if (modifier.id == id) return true;
    return false;
}

private int distinctBirderCountExcept(ref const(GameState) state, string excludedId)
{
    string[] distinct;
    foreach (id; state.run.campaign.ownedBirderIds)
    {
        if (id == excludedId)
            continue;
        bool alreadySeen;
        foreach (seen; distinct)
            if (seen == id) alreadySeen = true;
        if (!alreadySeen)
            distinct ~= id;
    }
    return cast(int) distinct.length;
}

private int absolute(int value)
{
    return value < 0 ? -value : value;
}

private bool nearCell(int cell, int center, int radius)
{
    return absolute(rowOf(cell) - rowOf(center)) <= radius
        && absolute(colOf(cell) - colOf(center)) <= radius;
}

private bool windowNearCell(const(int)[] window, int center, int radius)
{
    foreach (cell; window)
    {
        if (nearCell(cell, center, radius))
            return true;
    }
    return false;
}

private int distanceToWindow(const(int)[] window, int center)
{
    int best = GRID_SIZE * 2;
    foreach (cell; window)
    {
        int rowDistance = absolute(rowOf(cell) - rowOf(center));
        int colDistance = absolute(colOf(cell) - colOf(center));
        int distance = rowDistance > colDistance ? rowDistance : colDistance;
        if (distance < best)
            best = distance;
    }
    return best;
}

private int birdCurrentCell(ref const(PlacedBird) bird)
{
    if (bird.path.length == 0)
        return -1;

    if (!bird.started || bird.progress <= 0)
        return bird.path[0];

    int index = bird.progress - 1;
    if (index >= cast(int) bird.path.length)
        index = cast(int) bird.path.length - 1;
    return bird.path[index];
}

private int applyEggMultiplier(ref const(GameState) state, int eggs)
{
    if (eggs > 0 && countId(state.run.campaign.ownedTrinketIds, "shiny_thing") > 0)
    {
        long doubled = cast(long) eggs * 2L;
        return doubled > int.max ? int.max : cast(int) doubled;
    }
    return eggs;
}

private int applyHawthorneMultiplier(ref const(GameState) state, int points)
{
    if (points <= 0 || countId(state.run.campaign.ownedTrinketIds, "hawthorne") == 0)
        return points;

    long percent = 100L + 10L * state.run.campaign.hawthorneBirdsEaten;
    long scaled = (cast(long) points * percent + 50L) / 100L;
    if (scaled > int.max)
        return int.max;
    return cast(int) scaled;
}

private int addBirdScore(ref GameState state, int birdIndex, int points)
{
    if (points <= 0 || state.placed[birdIndex].scoreSuppressed)
        return 0;

    if (countId(state.run.campaign.ownedBirderIds, "bucket_lister") > 0
        && isRareBird(state.placed[birdIndex].kind))
        points *= 5;

    points = applyHawthorneMultiplier(state, points);
    state.placed[birdIndex].pointsEarned += points;
    state.placed[birdIndex].roundPointsEarned += points;
    state.score += points;
    return points;
}

// Crow eggs are kept at the nest where they were laid, not as loose grid food.
// A raid is possible only when the Crow's current path cell is the entry tile
// for another nest. Each stolen egg consumes one capacity slot and is removed
// from the player's egg bank, so it cannot be spent again in the shop.
private void raidNestsOnPath(ref GameState state, int birdIndex,
                             const(int)[] window, bool mobbingForage)
{
    ref PlacedBird crow = state.placed[birdIndex];
    if (crow.kind != BirdKind.CROW || crow.room <= 0)
        return;

    foreach (cell; window)
    {
        foreach (nest; 0 .. NEST_COUNT)
        {
            auto entry = nestEntryCell(cast(int) nest);
            int entryCell = cellIndex(entry.row, entry.col);
            if (nest == crow.nest || state.nestEggs[nest] <= 0
                || entryCell != cell)
                continue;

            while (state.nestEggs[nest] > 0 && crow.room > 0)
            {
                state.nestEggs[nest]--;
                if (state.run.eggs > 0)
                    state.run.eggs--;
                if (state.eggsEarned > 0)
                    state.eggsEarned--;

                // The nest is authoritative. Update the bird's visible tally
                // too when its record is still available in this round.
                int owner = state.nestBird[nest];
                if (owner < 0 || owner >= cast(int) state.placed.length
                    || state.placed[owner].nest != nest)
                {
                    owner = -1;
                    foreach (i, candidate; state.placed)
                    {
                        if (cast(int) i != birdIndex && candidate.nest == nest)
                        {
                            owner = cast(int) i;
                            break;
                        }
                    }
                }
                if (owner >= 0 && state.placed[owner].eggsLaid > 0)
                    state.placed[owner].eggsLaid--;

                crow.eggsStolen++;
                crow.room--;
                crow.foodChain = 1; // Eggs are the Crow's only food type.
                crow.lastFood = FoodType.EGG;
                crow.hasLastFood = true;

                HookContext eat = makeContext(state, birdIndex);
                eat.cell = cell;
                eat.foodType = FoodType.EGG;
                eat.points = foodPoints(FoodType.EGG)
                    + specialtyFoodBonus(BirdKind.CROW, FoodType.EGG);
                runHook(state.activeRules, Hook.FOOD_POINTS, eat);

                if (countId(state.run.campaign.ownedBirderIds, "field_observer") > 0)
                    eat.points++;
                if (countId(state.run.campaign.ownedBirderIds, "research_coordinator") > 0)
                    eat.points += distinctBirderCountExcept(state, "research_coordinator");
                if (hasRouteModifier(state, "forager_hollow")
                    || hasRouteModifier(state, "seasonal_bloom"))
                    eat.points++;
                if (hasRouteModifier(state, "exposed_ridge"))
                    eat.points += 2;

                int points = eat.points;
                if (mobbingForage)
                    points *= 2;
                if (crow.scoreSuppressed)
                    points = 0;

                int awarded = addBirdScore(state, birdIndex, points);
                GameEvent event = GameEvent(EventKind.ATE, birdIndex, cell,
                                            FoodType.EGG, awarded);
                event.detail = "Raided another bird's nest";
                state.events ~= event;
            }

            if (crow.room <= 0)
                return;
        }
    }
}

private int uniqueBirdSpeciesInPlay(ref const(GameState) state)
{
    bool[BIRD_KIND_COUNT] seen;
    int count = 0;
    foreach (bird; state.placed)
    {
        if (bird.eaten || seen[bird.kind])
            continue;
        seen[bird.kind] = true;
        count++;
    }
    return count;
}

private int matchingBirdsInPlay(ref const(GameState) state, int birdIndex)
{
    int matches = 0;
    BirdKind kind = state.placed[birdIndex].kind;
    foreach (i, bird; state.placed)
        if (cast(int) i != birdIndex && !bird.eaten && bird.kind == kind)
            matches++;
    return matches;
}

private string ravenTrinketName(string id)
{
    switch (id)
    {
        case "seed_pouch": return "Seed Pouch";
        case "nest_charm": return "Nest Charm";
        case "can_of_worms": return "Can of Worms";
        case "shiny_thing": return "Shiny Thing";
        case "hawthorne": return "Hawthorne";
        case "bumper_crop": return "Forager's Compass";
        case "fish_fry": return "Riverglass Lens";
        case "full_crop": return "Harvest Whistle";
        case "golden_nest": return "Brood Charm";
        default: return "a Trinket";
    }
}

private void tryRavenTrinket(ref GameState state, int birdIndex)
{
    ref PlacedBird raven = state.placed[birdIndex];
    if (raven.kind != BirdKind.RAVEN || raven.ravenRewardAttempted || raven.foodEaten > 0)
        return;

    raven.ravenRewardAttempted = true;
    string[] catalogue = ["seed_pouch", "nest_charm", "can_of_worms", "shiny_thing",
                         "hawthorne", "bumper_crop", "fish_fry", "full_crop", "golden_nest"];
    string[] available;
    foreach (id; catalogue)
    {
        bool owned;
        foreach (existing; state.run.campaign.ownedTrinketIds)
            if (existing == id) owned = true;
        if (!owned)
            available ~= id;
    }
    if (available.length == 0)
        return;

    auto rng = Random(state.seed ^ (0xA511E9B3u + 7919u * cast(uint) birdIndex
        + 104729u * cast(uint) state.playerTurn));
    if (uniform(0, 100, rng) >= RAVEN_TRINKET_CHANCE_PERCENT)
        return;

    string id = available[uniform(0, cast(int) available.length, rng)];
    state.run.campaign.ownedTrinketIds ~= id;
    activateFoundTrinketRule(state, id);
    GameEvent found = GameEvent(EventKind.TRINKET_FOUND, birdIndex, -1, FoodType.SEED, 1);
    found.detail = ravenTrinketName(id);
    state.events ~= found;
}


private void activateFoundTrinketRule(ref GameState state, string id)
{
    Rule rule;
    bool hasRule;
    switch (id)
    {
        case "bumper_crop": rule = bumperCrop(1); hasRule = true; break;
        case "fish_fry": rule = fishFry(); hasRule = true; break;
        case "full_crop": rule = fullCrop(); hasRule = true; break;
        case "golden_nest": rule = goldenNest(1); hasRule = true; break;
        default: break;
    }
    if (!hasRule)
        return;

    foreach (existing; state.activeRules)
        if (existing.name == rule.name)
            return;
    insertRule(state.activeRules, rule);
}

// Find the predator's current or immediately upcoming route cell that is
// close enough to the Chickadee's movement window to trigger a mobbing call.
// Looking ahead is important because Chickadees have higher initiative and
// can complete their short route before a Hawk or Eagle gets its first move.
private int approachingPredatorCell(ref const(PlacedBird) predator, const(int)[] window)
{
    if (predator.eaten || predator.finished || predator.path.length == 0)
        return -1;

    int current = birdCurrentCell(predator);
    if (current >= 0 && windowNearCell(window, current, MOBBING_RADIUS))
        return current;

    // `progress` is the number of cells already entered. Before a bird's
    // first move, path[0] is its current entry cell and path[1] is the next
    // cell. After it has started, `progress` directly indexes the next cell.
    int nextIndex = predator.started ? predator.progress : 1;
    if (nextIndex >= cast(int) predator.path.length)
        return -1;

    int candidate = predator.path[nextIndex];
    return distanceToWindow(window, candidate) <= MOBBING_RADIUS ? candidate : -1;
}

private int[] routeToCell(int startCell, int targetCell)
{
    int[] route;
    int row = rowOf(startCell);
    int col = colOf(startCell);
    const int targetRow = rowOf(targetCell);
    const int targetCol = colOf(targetCell);

    // The grid has no impassable tiles, so a direct eight-way route is enough.
    while (row != targetRow || col != targetCol)
    {
        if (row < targetRow) row++;
        else if (row > targetRow) row--;

        if (col < targetCol) col++;
        else if (col > targetCol) col--;

        route ~= cellIndex(row, col);
    }
    return route;
}

private int[] mobbingFormationSlots(int center)
{
    // Keep the flock tightly clustered around the Chickadee. Large flocks may
    // share the eight adjacent cells rather than spreading two tiles away.
    return cellsAround(center, 1);
}

private void redirectBirdToSwarm(ref GameState state, int birdIndex, int targetCell)
{
    ref PlacedBird bird = state.placed[birdIndex];
    if (bird.eaten || isPredator(bird.kind) || bird.path.length == 0)
        return;

    int[] redirected;
    int currentCell;

    if (bird.finished)
    {
        // A bird that already returned to its nest can still answer the call.
        // It rejoins the formation without earning a second route score or eggs.
        currentCell = bird.path[0];
        redirected ~= currentCell;
        redirected ~= routeToCell(currentCell, targetCell);
        foreach (_; 0 .. 4)
            redirected ~= targetCell;
        bird.progress = 0;
        bird.started = false;
        bird.finished = false;
        bird.room = 0;
        bird.mobbingRecalled = true;
        bird.path = redirected;
        return;
    }

    if (bird.started && bird.progress > 0)
    {
        int keep = bird.progress;
        if (keep > cast(int) bird.path.length)
            keep = cast(int) bird.path.length;
        redirected = bird.path[0 .. keep].dup;
        currentCell = redirected[$ - 1];
    }
    else
    {
        // Preserve the route's entry tile, then turn the remaining route toward
        // the Chickadee so unstarted birds visibly join the flock too.
        currentCell = bird.path[0];
        redirected ~= currentCell;
    }

    redirected ~= routeToCell(currentCell, targetCell);

    // Hold formation for several movement passes before the bird returns home.
    foreach (_; 0 .. 4)
        redirected ~= targetCell;
    bird.path = redirected;
}

private void rallyFlock(ref GameState state, int chickadeeIndex, int center)
{
    int[] slots = mobbingFormationSlots(center);
    int slotIndex = 0;

    // The call protects the entire allied flock from both raptor species.
    // Flying birds change course; returned birds leave their nests and rejoin
    // the formation without repeating their earlier score or egg payout.
    foreach (i; 0 .. state.placed.length)
    {
        ref PlacedBird bird = state.placed[i];
        if (bird.eaten || isPredator(bird.kind))
            continue;

        bird.mobbingProtected = true;
        if (i == chickadeeIndex || bird.path.length == 0 || slots.length == 0)
            continue;

        int target = slots[slotIndex % slots.length];
        slotIndex++;
        redirectBirdToSwarm(state, cast(int) i, target);
    }
}

private void registerMobbing(ref GameState state, int chickadeeIndex, int predatorIndex, int center)
{
    ref PlacedBird predator = state.placed[predatorIndex];
    if (predator.scoreSuppressed || predator.eaten || predator.finished)
        return;

    predator.scoreSuppressed = true;
    state.mobbingChickadee = chickadeeIndex;
    state.mobbingCenter = center;
    state.score -= predator.roundPointsEarned;
    predator.roundPointsEarned = 0;
    predator.pointsEarned = 0;
    state.mobbingZones ~= MobbingZone(chickadeeIndex, predatorIndex, center);
    rallyFlock(state, chickadeeIndex, center);

    int callPoints = MOBBING_CALL_BASE_POINTS;
    if (countId(state.run.campaign.ownedBirderIds, "acoustic_analyst") > 0)
        callPoints *= 2;
    int awardedCallPoints = addBirdScore(state, chickadeeIndex, callPoints);
    GameEvent event = GameEvent(EventKind.MOBBING, chickadeeIndex, center, FoodType.SEED, awardedCallPoints);
    event.sourceBird = predatorIndex;
    state.events ~= event;
}

// Check the next movement window for every Chickadee before a bird moves.
// This makes the call independent of placement order and initiative ties, and
// ensures a predator is rallied before it can complete a catch.
private void activateThreatenedMobbing(ref GameState state)
{
    // A flock call protects the whole round. If the player places another
    // allied bird on a later player turn, bring it into the existing formation
    // before that flight begins as well.
    if (state.mobbingChickadee >= 0
        && state.mobbingChickadee < cast(int) state.placed.length)
    {
        bool needsRally;
        foreach (bird; state.placed)
        {
            if (!bird.eaten && !isPredator(bird.kind) && !bird.mobbingProtected)
                needsRally = true;
        }

        int index = state.mobbingChickadee;
        int center = birdCurrentCell(state.placed[index]);
        if (center < 0)
            center = state.mobbingCenter;

        // Reposition the flock whenever the Chickadee moves. This turns the
        // call into a moving formation rather than a one-time path detour.
        if (center >= 0 && (needsRally || center != state.mobbingCenter))
        {
            state.mobbingCenter = center;
            rallyFlock(state, index, center);
            foreach (ref zone; state.mobbingZones)
            {
                if (zone.chickadeeBird == index)
                    zone.cell = center;
            }
        }
    }

    foreach (chickadeeIndex; 0 .. state.placed.length)
    {
        ref PlacedBird chickadee = state.placed[chickadeeIndex];
        if (chickadee.eaten || chickadee.path.length == 0
            || birdCards[chickadee.kind].ability != BirdAbility.MOBBING_CALL)
            continue;

        int center = birdCurrentCell(chickadee);
        if (center < 0)
            continue;

        // Consider the Chickadee's entire remaining route. This lets a call
        // start before a high-initiative raptor can catch an ally near a later
        // Chickadee waypoint, even if the Chickadee has not moved yet.
        int chickadeeFrom = chickadee.started ? chickadee.progress - 1 : 0;
        if (chickadeeFrom < 0)
            chickadeeFrom = 0;
        if (chickadeeFrom >= cast(int) chickadee.path.length)
            chickadeeFrom = cast(int) chickadee.path.length - 1;
        int[] chickadeeWindow = chickadee.path[chickadeeFrom .. $].dup;

        foreach (predatorIndex; 0 .. state.placed.length)
        {
            if (predatorIndex == chickadeeIndex)
                continue;

            ref PlacedBird predator = state.placed[predatorIndex];
            if (!isPredator(predator.kind) || predator.eaten || predator.finished
                || predator.scoreSuppressed)
                continue;

            if (approachingPredatorCell(predator, chickadeeWindow) >= 0)
                registerMobbing(state, cast(int) chickadeeIndex,
                                cast(int) predatorIndex, center);
        }
    }
}

private void tryPredatorHunt(ref GameState state, int hunterIndex, const(int)[] window)
{
    ref PlacedBird hunter = state.placed[hunterIndex];
    if (!isPredator(hunter.kind) || hunter.hasHunted || hunter.scoreSuppressed)
        return;

    foreach (preyIndex; 0 .. state.placed.length)
    {
        if (preyIndex == hunterIndex)
            continue;

        ref PlacedBird prey = state.placed[preyIndex];
        // Predators catch birds that are already in flight, not birds still
        // waiting in their nests for their first movement.
        if (prey.finished || prey.eaten || prey.mobbingProtected
            || !prey.started || prey.path.length == 0
            || !canHunt(hunter.kind, prey.kind))
            continue;

        int preyCell = birdCurrentCell(prey);
        int encounterCell = -1;
        foreach (cell; window)
        {
            if (nearCell(cell, preyCell, PREDATOR_HUNT_RADIUS))
            {
                encounterCell = cell;
                break;
            }
        }

        if (encounterCell < 0)
            continue;

        hunter.hasHunted = true;
        prey.eaten = true;
        prey.finished = true;
        prey.progress = cast(int) prey.path.length;
        prey.room = 0;
        state.returnStreak = 0;

        // Hawthorne turns each successful hunt into a permanent +10% score
        // stack and treats the eaten bird as two eggs for the flock.
        if (countId(state.run.campaign.ownedTrinketIds, "hawthorne") > 0)
        {
            state.run.campaign.hawthorneBirdsEaten++;
            const int hawthorneEggs = applyEggMultiplier(state, 2);
            hunter.eggsLaid += hawthorneEggs;
            state.run.eggs += hawthorneEggs;
            state.eggsEarned += hawthorneEggs;
            if (hunter.nest >= 0 && hunter.nest < NEST_COUNT)
                state.nestEggs[hunter.nest] += hawthorneEggs;
            state.events ~= GameEvent(EventKind.EGGS_LAID, hunterIndex, -1,
                                      FoodType.EGG, hawthorneEggs);
        }

        // The caught bird remains in `placed` for the event/history, but its
        // nest is immediately freed so another bird can use that slot.
        if (prey.nest >= 0 && prey.nest < NEST_COUNT
            && state.nestBird[prey.nest] == cast(int) preyIndex)
            state.nestBird[prey.nest] = -1;

        int points = hunter.scoreSuppressed ? 0 : predatorScore(hunter.kind);
        addBirdScore(state, hunterIndex, points);

        GameEvent event = GameEvent(EventKind.PREDATOR_EATEN, cast(int) preyIndex, encounterCell, FoodType.SEED, points);
        event.sourceBird = hunterIndex;
        state.events ~= event;
        return;
    }
}

private bool mobbingFoodWindow(ref const(GameState) state, const(int)[] window, out int[] foodWindow)
{
    bool[GRID_CELLS] included;
    bool affected = false;

    foreach (zone; state.mobbingZones)
    {
        if (!windowNearCell(window, zone.cell, MOBBING_RADIUS))
            continue;

        affected = true;
        included[zone.cell] = true;
        foreach (cell; cellsAround(zone.cell, MOBBING_RADIUS))
            included[cell] = true;
    }

    if (affected)
    {
        foreach (cell; 0 .. GRID_CELLS)
        {
            if (included[cell])
                foodWindow ~= cast(int) cell;
        }
    }
    else
    {
        foodWindow = window.dup;
    }

    return affected;
}

private bool allFinished(ref const(GameState) state)
{
    foreach (bird; state.placed)
    {
        if (!bird.finished)
            return false;
    }
    return true;
}

// Advance to the next active bird, starting a new pass when needed.
private void advanceTurnPointer(ref GameState state)
{
    int count = cast(int) state.turnOrder.length;

    while (count > 0 && !allFinished(state))
    {
        if (state.turnIndex >= count)
        {
            state.turnIndex = 0;
            state.pass++;
            state.mobbingZones.length = 0;
        }

        if (!state.placed[state.turnOrder[state.turnIndex]].finished)
            return;

        state.turnIndex++;
    }
}

// Index (into `placed`) of the bird whose turn is next, or -1 if none.
int nextBirdIndex(ref const(GameState) state)
{
    int count = cast(int) state.turnOrder.length;

    for (int k = 0; k < count; k++)
    {
        int position = (state.turnIndex + k) % count;
        int index = state.turnOrder[position];
        if (!state.placed[index].finished)
            return index;
    }
    return -1;
}

// One bird takes one turn.
void resolveNextTurn(ref GameState state)
{
    if (state.phase != Phase.RESOLVING)
        return;

    advanceTurnPointer(state);
    activateThreatenedMobbing(state);
    advanceTurnPointer(state);

    if (allFinished(state))
    {
        finishTurn(state);
        return;
    }

    int index = state.turnOrder[state.turnIndex];
    state.turnIndex++;
    takeTurn(state, index);

    advanceTurnPointer(state);
    if (allFinished(state))
        finishTurn(state);
}

// Every bird that is still flying takes one turn (one pass).
void resolvePass(ref GameState state)
{
    if (state.phase != Phase.RESOLVING)
        return;

    int startPass = state.pass;
    while (state.phase == Phase.RESOLVING && state.pass == startPass)
        resolveNextTurn(state);
}

void resolveAll(ref GameState state)
{
    while (state.phase == Phase.RESOLVING)
        resolveNextTurn(state);
}

// The turn ends when all birds return; round-end rules wait for the final turn.
private void finishTurn(ref GameState state)
{
    if (roundComplete(state))
    {
        HookContext ctx;
        ctx.score = state.score;
        runHook(state.activeRules, Hook.ROUND_END, ctx);

        if (ctx.bonus != 0)
        {
            int bonus = applyHawthorneMultiplier(state, ctx.bonus);
            state.score += bonus;
            state.events ~= GameEvent(EventKind.ROUND_BONUS, -1, -1, FoodType.SEED, bonus);
        }

        if (countId(state.run.campaign.ownedBirderIds, "bird_watcher") > 0)
        {
            int uniqueCount = uniqueBirdSpeciesInPlay(state);
            int bonus = applyHawthorneMultiplier(state, uniqueCount * BIRD_WATCHER_UNIQUE_POINTS);
            if (bonus > 0)
            {
                state.score += bonus;
                GameEvent event = GameEvent(EventKind.BIRDER_BONUS, -1, -1, FoodType.SEED, bonus);
                event.detail = "Bird Watcher";
                state.events ~= event;
            }
        }
    }

    state.phase = Phase.RESULTS;
}

// Crows dynamically prioritize the nearest occupied nest with eggs. This
// replaces the old generic flight path when a raid target becomes available,
// including eggs laid by birds earlier in the same round.
private void retargetCrowToEggNest(ref GameState state, int birdIndex)
{
    ref PlacedBird crow = state.placed[birdIndex];
    if (crow.kind != BirdKind.CROW || crow.eggsStolen > 0 || crow.finished
        || crow.path.length == 0 || crow.room == 0 && crow.started)
        return;

    int currentCell = crow.started && crow.progress > 0
        ? crow.path[crow.progress - 1] : crow.path[0];
    int targetNest = -1;
    int bestDistance = GRID_SIZE * 2;
    foreach (nest; 0 .. NEST_COUNT)
    {
        if (nest == crow.nest || state.nestBird[nest] < 0)
            continue;
        auto entry = nestEntryCell(cast(int) nest);
        int target = cellIndex(entry.row, entry.col);
        int distance = absolute(rowOf(target) - rowOf(currentCell))
                     + absolute(colOf(target) - colOf(currentCell));
        // Prefer nests that already contain eggs, but let Crows line up a raid
        // toward a live nest before its first egg is laid as well.
        if (state.nestEggs[nest] <= 0)
            distance += GRID_SIZE;
        if (distance < bestDistance)
        {
            bestDistance = distance;
            targetNest = cast(int) nest;
        }
    }
    if (targetNest < 0)
        return;

    auto entry = nestEntryCell(targetNest);
    int targetCell = cellIndex(entry.row, entry.col);
    int[] redirected;
    if (crow.started && crow.progress > 0)
    {
        int keep = crow.progress;
        if (keep > cast(int) crow.path.length) keep = cast(int) crow.path.length;
        redirected = crow.path[0 .. keep].dup;
    }
    else
        redirected ~= crow.path[0];

    int from = redirected[$ - 1];
    redirected ~= routeToCell(from, targetCell);
    if (from == targetCell)
        redirected ~= targetCell; // Re-enter the nest tile to trigger the raid.
    crow.path = redirected;
}

// Move the bird, collect food within capacity, then return home and lay eggs.
private void takeTurn(ref GameState state, int index)
{
    retargetCrowToEggNest(state, index);
    PlacedBird* bird = &state.placed[index];
    const BirdCard card = birdCards[bird.kind];

    // First turn: rules may change how much the bird can carry.
    if (!bird.started)
    {
        bird.started = true;

        if (bird.mobbingRecalled)
        {
            bird.room = 0;
        }
        else
        {
            HookContext start = makeContext(state, index);
            start.capacity = card.capacity;
            runHook(state.activeRules, Hook.BIRD_START, start);
            start.capacity += countId(state.run.campaign.ownedTrinketIds, "seed_pouch");
            bird.room = start.capacity;
        }
    }

    // Every species advances exactly one path cell per movement pass.
    // Initiative controls which bird moves first; it never changes distance.
    int from = bird.progress;
    int to = from + 1;
    if (to > cast(int) bird.path.length)
        to = cast(int) bird.path.length;

    const(int)[] window = bird.path[from .. to];
    bird.progress = to;

    state.events ~= GameEvent(EventKind.MOVED, index, bird.path[to - 1], FoodType.SEED, to - from);

    // Re-scan after the active bird moved so a raptor entering the radius is
    // rallied before the hunt check later in this same movement action.
    activateThreatenedMobbing(state);
    tryPredatorHunt(state, index, window);

    int[] foodWindow;
    bool mobbingForage = mobbingFoodWindow(state, window, foodWindow);

    // Crows raid only nests whose edge entry cell lies on their actual route.
    // Eggs are never collected from ordinary grid food stacks.
    raidNestsOnPath(state, index, window, mobbingForage);

    // Eat, one item at a time, until full or nothing acceptable is left.
    while (bird.room > 0)
    {
        Candidate pick;
        if (!findFood(state, foodWindow, card, pick))
            break;

        FoodType type = removeFoodAt(state.stacks[pick.cell], pick.index);

        HookContext eat = makeContext(state, index);
        eat.cell = pick.cell;
        eat.foodType = type;
        eat.points = foodPoints(type) + specialtyFoodBonus(bird.kind, type);
        if (bird.kind == BirdKind.VULTURE && pick.previousRound)
            eat.points += VULTURE_LEFTOVER_BONUS;
        runHook(state.activeRules, Hook.FOOD_POINTS, eat);
        // Field Observer is unique by default, so repeated IDs (possible in
        // imported/test state) must not multiply its pickup bonus.
        if (countId(state.run.campaign.ownedBirderIds, "field_observer") > 0)
            eat.points++;
        if (countId(state.run.campaign.ownedBirderIds, "research_coordinator") > 0)
            eat.points += distinctBirderCountExcept(state, "research_coordinator");
        if (hasRouteModifier(state, "forager_hollow") || hasRouteModifier(state, "seasonal_bloom"))
            eat.points++;
        if (hasRouteModifier(state, "exposed_ridge"))
            eat.points += 2;

        if (!bird.hasLastFood || bird.lastFood == type)
            bird.foodChain = 1;
        else if (bird.foodChain < MAX_FOOD_CHAIN)
            bird.foodChain++;

        bird.lastFood = type;
        bird.hasLastFood = true;

        // A mixed-food chain adds a small flat bonus instead of multiplying
        // the entire pickup value. Repeating the same food resets the chain.
        int chainBonus = bird.foodChain > 1 ? bird.foodChain - 1 : 0;
        int points = eat.points + chainBonus;
        if (mobbingForage && !bird.scoreSuppressed)
            points *= 2;
        if (bird.scoreSuppressed)
            points = 0;

        bird.room--;
        bird.foodEaten++;
        int awardedPoints = addBirdScore(state, index, points);
        state.events ~= GameEvent(EventKind.ATE, index, pick.cell, type, awardedPoints);
    }

    foreach (cell; window)
        state.visited[cell] = true;
    if (mobbingForage)
    {
        foreach (cell; foodWindow)
            state.visited[cell] = true;
    }

    // End of the path: the bird goes home.
    if (bird.progress >= cast(int) bird.path.length)
    {
        bird.finished = true;

        // Previously returned birds only rejoin the physical formation. They
        // do not repeat route bonuses, food payouts, or egg production.
        if (bird.mobbingRecalled)
            return;

        HookContext finish = makeContext(state, index);
        runHook(state.activeRules, Hook.BIRD_END, finish);

        int finishBonus = bird.scoreSuppressed ? 0 : finish.bonus;
        if (mobbingForage && !bird.scoreSuppressed)
            finishBonus *= 2;

        if (finishBonus != 0)
        {
            addBirdScore(state, index, finishBonus);
            state.events ~= GameEvent(EventKind.BONUS, index, -1, FoodType.SEED, finishBonus);
        }

        if (!bird.scoreSuppressed)
        {
            int multipliedTotal = cast(int) ((cast(long) bird.pointsEarned * ROUTE_MULTIPLIER_NUMERATOR + 1) / 2);
            int routeMultiplierBonus = multipliedTotal - bird.pointsEarned;
            int routeBonus = ROUTE_COMPLETION_POINTS + routeMultiplierBonus;
            if (mobbingForage)
                routeBonus *= 2;

            addBirdScore(state, index, routeBonus);
            state.events ~= GameEvent(EventKind.ROUTE_BONUS, index, -1, FoodType.SEED, routeBonus);
        }

        if (countId(state.run.campaign.ownedBirderIds, "ornithologist") > 0)
        {
            int matches = matchingBirdsInPlay(state, index);
            int bonus = matches * ORNITHOLOGIST_DUPLICATE_POINTS;
            if (bonus > 0)
            {
                addBirdScore(state, index, bonus);
                GameEvent event = GameEvent(EventKind.BIRDER_BONUS, index, -1, FoodType.SEED, bonus);
                event.detail = "Ornithologist";
                state.events ~= event;
            }
        }

        if (bird.foodEaten == 0 && bird.eggsStolen == 0)
        {
            state.returnStreak = 0;
            state.events ~= GameEvent(EventKind.HUNGRY, index, -1, FoodType.SEED, 0);
            tryRavenTrinket(state, index);
        }
        else
        {
            state.returnStreak++;
            int streakBonus = state.returnStreak - 1;
            if (streakBonus > MAX_RETURN_STREAK_BONUS)
                streakBonus = MAX_RETURN_STREAK_BONUS;
            if (mobbingForage && !bird.scoreSuppressed)
                streakBonus *= 2;
            if (bird.scoreSuppressed)
                streakBonus = 0;

            if (streakBonus > 0)
            {
                addBirdScore(state, index, streakBonus);
                state.events ~= GameEvent(EventKind.STREAK_BONUS, index, -1, FoodType.SEED, streakBonus);
            }

            // Ordinary food creates eggs at this bird's nest. Eggs stolen by
            // Crows are score pickups only and do not create replacement eggs.
            if (bird.foodEaten > 0)
            {
                HookContext lay = makeContext(state, index);
                lay.eggs = bird.foodEaten * EGGS_PER_FOOD;
                runHook(state.activeRules, Hook.EGGS, lay);
                if (lay.eggs > 0)
                    lay.eggs += countId(state.run.campaign.ownedTrinketIds, "nest_charm");
                if (lay.eggs > 0 && hasRouteModifier(state, "old_growth"))
                    lay.eggs++;

                int eggs = lay.eggs;
                if (eggs < 0)
                    eggs = 0;

                eggs = applyEggMultiplier(state, eggs);

                bird.eggsLaid = eggs;
                state.run.eggs += eggs;
                state.eggsEarned += eggs;
                if (bird.nest >= 0 && bird.nest < NEST_COUNT)
                    state.nestEggs[bird.nest] += eggs;
                if (eggs > 0)
                    state.events ~= GameEvent(EventKind.EGGS_LAID, index, -1, FoodType.SEED, eggs);
            }
        }
    }
}

unittest
{
    // FIRST: takes the first food it reaches, top of the pile first.
    GameState state = freshBirdPhase();
    putFood(state, 12, FoodType.SEED);
    putFood(state, 12, FoodType.BERRY);              // berry is on top
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    // The Sparrow enters cell 3, then cell 12 on its second movement action.
    resolveNextTurn(state);
    resolveNextTurn(state);

    // This check is about food selection, not round-wide modifiers. Verify the
    // actual pickup record so a Birder/Trinket scoring bonus cannot make this
    // behavior test brittle.
    FoodType[] collected;
    foreach (event; state.events)
    {
        if (event.kind != EventKind.ATE)
            continue;
        collected ~= event.foodType;
    }
    // The top Berry is taken first; the Sparrow then fills its second slot
    // with the Seed beneath it during the same movement action.
    assert(collected.length == birdCards[BirdKind.SPARROW].capacity);
    assert(collected[0] == FoodType.BERRY);
    assert(collected[1] == FoodType.SEED);
    assert(state.placed[0].foodEaten == birdCards[BirdKind.SPARROW].capacity);
    assert(state.stacks[12].count == 0);
}

unittest
{
    // BEST: the Shrike (capacity 2) picks the berry over the seeds within reach.
    GameState state = freshBirdPhase();
    // All three items are on this movement cell; BEST takes the berry first,
    // then one seed, rather than comparing across several species-speed cells.
    putFood(state, 3, FoodType.SEED);
    putFood(state, 3, FoodType.SEED);
    putFood(state, 3, FoodType.BERRY);
    place(state, 0, BirdKind.SHRIKE, 3);
    beginFlight(state);
    resolveNextTurn(state);

    assert(state.score == foodPoints(FoodType.BERRY) + foodPoints(FoodType.SEED) + 1);
    assert(state.stacks[3].count == 1);
    assert(state.stacks[3].items[0] == FoodType.SEED);
}

unittest
{
    // ONLY_TYPE: the Finch ignores the berry sitting on top of the seed.
    GameState state = freshBirdPhase();
    putFood(state, 12, FoodType.BERRY);
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.FINCH, 3);
    beginFlight(state);
    // Finch reaches cell 12 on its second one-cell movement action.
    resolveNextTurn(state);
    resolveNextTurn(state);

    assert(state.score == foodPoints(FoodType.SEED) + 1);
    assert(state.stacks[12].count == 1);
    assert(state.stacks[12].items[0] == FoodType.BERRY);
}

unittest
{
    // Legacy egg items on the grid are not food. Crows only raid nest stores.
    GameState state = freshBirdPhase();
    putFood(state, 3, FoodType.EGG);
    putFood(state, 3, FoodType.SEED);
    place(state, 0, BirdKind.CROW, 3);
    beginFlight(state);
    resolveNextTurn(state);

    assert(state.placed[0].foodEaten == 0);
    assert(state.placed[0].eggsStolen == 0);
    assert(state.stacks[3].count == 2);
    foreach (event; state.events)
        assert(!(event.kind == EventKind.ATE && event.foodType == FoodType.EGG));
}

unittest
{
    // LEFTOVERS: the Cuckoo only eats where another bird has already flown.
    GameState state = freshBirdPhase();
    foreach (i; 0 .. 3)
        putFood(state, 16, FoodType.SEED);

    place(state, 0, BirdKind.SPARROW, 7);            // crosses cell 16 on its second pass
    place(state, 1, BirdKind.CUCKOO, 10);            // follows behind through cell 16
    beginFlight(state);
    assert(state.turnOrder == [0, 1]);
    resolveAll(state);

    // Sparrow takes two; the Cuckoo can only take the one item left behind.
    assert(state.placed[0].foodEaten == 2);
    assert(state.placed[1].foodEaten == 1);
    assert(state.score == 10);
    assert(state.stacks[16].count == 0);
}

unittest
{
    // A Cuckoo with no one ahead of it finds nothing: no food, no eggs.
    GameState state = freshBirdPhase();
    putFood(state, 25, FoodType.SEED);
    place(state, 0, BirdKind.CUCKOO, 10);
    beginFlight(state);
    resolveAll(state);

    assert(state.score == ROUTE_COMPLETION_POINTS);
    assert(state.run.eggs == 0);
    assert(state.stacks[25].count == 1);

    bool sawHungry = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.HUNGRY)
            sawHungry = true;
    }
    assert(sawHungry);
}

unittest
{
    // Each bird advances one route cell per pass; initiative controls who moves first.
    GameState state = freshBirdPhase();
    place(state, 0, BirdKind.SPARROW, 3);            // initiative 7, six-cell path
    place(state, 1, BirdKind.CHICKADEE, 6);          // initiative 10, six-cell path
    beginFlight(state);
    assert(state.turnOrder == [1, 0]);               // Chickadee goes first

    resolveNextTurn(state);
    assert(state.placed[1].progress == 1);
    assert(state.placed[0].progress == 0);           // Sparrow hasn't moved yet

    resolveNextTurn(state);
    assert(state.placed[0].progress == 1);
    assert(state.pass == 2);                         // everyone has moved one cell

    resolveNextTurn(state);
    assert(state.placed[1].progress == 2);
    resolveNextTurn(state);
    assert(state.placed[0].progress == 2);
    assert(state.pass == 3);
}

unittest
{
    // Eggs: a bird that returns with food lays one egg per food item.
    GameState state = freshBirdPhase();
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    resolveAll(state);

    assert(state.phase == Phase.RESULTS);
    assert(state.placed[0].eggsLaid == EGGS_PER_FOOD);
    assert(state.nestEggs[state.placed[0].nest] == EGGS_PER_FOOD);
    assert(state.eggsEarned == EGGS_PER_FOOD);
    assert(state.run.eggs == EGGS_PER_FOOD);

    // A rule on the eggs hook adds to that.
    GameState rich = freshBirdPhase();
    insertRule(rich.activeRules, goldenNest(1));
    putFood(rich, 12, FoodType.SEED);
    place(rich, 0, BirdKind.SPARROW, 3);
    beginFlight(rich);
    resolveAll(rich);
    assert(rich.run.eggs == EGGS_PER_FOOD + 1);
}

unittest
{
    // Run round-end rules after the final player turn.
    Rule bonus = Rule("Test Bonus", "", Hook.ROUND_END, 0, (ref HookContext ctx) { ctx.bonus += 10; });

    GameState first = freshBirdPhase();
    insertRule(first.activeRules, bonus);
    place(first, 0, BirdKind.SPARROW, 3);
    beginFlight(first);
    resolveAll(first);
    assert(first.phase == Phase.RESULTS);
    assert(first.score == ROUTE_COMPLETION_POINTS);  // route points apply, but the round bonus waits

    GameState last = freshBirdPhase();
    last.playerTurn = PLAYER_TURNS_PER_ROUND;
    insertRule(last.activeRules, bonus);
    place(last, 0, BirdKind.SPARROW, 3);
    beginFlight(last);
    resolveAll(last);
    assert(last.phase == Phase.RESULTS);
    assert(last.score == 10 + ROUTE_COMPLETION_POINTS);
}


unittest
{
    GameState state;
    PlacedBird wren;
    wren.kind = BirdKind.WREN;
    wren.nest = 0;
    wren.handSlot = -1;
    wren.locked = true;
    wren.path = [40];
    state.placed ~= wren;
    pushFood(state.stacks[40], FoodType.SEED);
    pushFood(state.stacks[40], FoodType.INSECT);
    pushFood(state.stacks[40], FoodType.BERRY);

    takeTurn(state, 0);

    assert(state.placed[0].foodEaten == 1);
    assert(state.placed[0].foodChain == 1);
    assert(state.score == foodPoints(FoodType.INSECT) + 1 + ROUTE_COMPLETION_POINTS);
}

unittest
{
    // A Chickadee mobs a placed Hawk, suppressing its score for the round.
    GameState state;
    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41];
    state.placed ~= hawk;
    pushFood(state.stacks[40], FoodType.SEED);

    takeTurn(state, 0);

    assert(state.placed[1].scoreSuppressed);
    assert(state.placed[0].foodEaten == 1);
    assert(state.events[1].kind == EventKind.MOBBING);
    assert(state.events[1].sourceBird == 1);
    assert(state.events[2].kind == EventKind.ATE);
    assert(state.events[2].points == 4);
}

unittest
{
    // A placed Hawk hunts a nearby small bird and earns its hunt score.
    GameState state;
    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [40]; // Hunting requires a direct route collision.
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;
    state.nestBird[0] = 0;
    state.nestBird[1] = 1;

    takeTurn(state, 0);

    assert(state.placed[0].hasHunted);
    assert(state.placed[1].eaten && state.placed[1].finished);
    assert(state.nestBird[1] == -1); // The consumed bird no longer occupies its nest.
    int hunted = predatorScore(BirdKind.HAWK);
    int multiplied = (hunted * ROUTE_MULTIPLIER_NUMERATOR + 1) / 2;
    assert(state.score == multiplied + ROUTE_COMPLETION_POINTS);
    assert(state.placed[1].eggsLaid == 0);
    assert(state.events[1].kind == EventKind.PREDATOR_EATEN);
    assert(state.events[1].sourceBird == 0);
}

unittest
{
    // Mobbing removes a predator's earlier points and prevents later scoring.
    GameState state;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [42, 41, 40, 39];
    state.placed ~= hawk;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 1;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [44];
    state.placed ~= chickadee;

    pushFood(state.stacks[42], FoodType.INSECT);
    takeTurn(state, 0);
    // The pre-movement mobbing scan detects the Hawk two cells from the
    // Chickadee before it can score the food on this step.
    assert(state.placed[0].scoreSuppressed);
    assert(state.score == MOBBING_CALL_BASE_POINTS);
    assert(state.placed[0].roundPointsEarned == 0);

    takeTurn(state, 1);
    assert(state.placed[0].scoreSuppressed);
    assert(state.placed[0].roundPointsEarned == 0);
    // The call and the Chickadee's protected route are scored; the Hawk's
    // earlier and later food/hunt points remain suppressed.
    int alliedScore = state.score;
    assert(alliedScore >= MOBBING_CALL_BASE_POINTS);

    state.phase = Phase.RESULTS;
    startNextTurn(state);
    pushFood(state.stacks[42], FoodType.INSECT);
    takeTurn(state, 0);
    assert(state.placed[0].scoreSuppressed);
    assert(state.placed[0].foodEaten == 1);
    assert(state.placed[0].pointsEarned == 0);
    assert(state.score == alliedScore);
}

unittest
{
    // Eagles can hunt larger birds; Hawks cannot.
    assert(canHunt(BirdKind.EAGLE, BirdKind.CROW));
    assert(!canHunt(BirdKind.HAWK, BirdKind.CROW));
}

unittest
{
    GameState state;
    PlacedBird first;
    first.kind = BirdKind.SPARROW;
    first.nest = 0;
    first.handSlot = -1;
    first.locked = true;
    first.path = [40];
    state.placed ~= first;

    PlacedBird second;
    second.kind = BirdKind.SPARROW;
    second.nest = 1;
    second.handSlot = -1;
    second.locked = true;
    second.path = [41];
    state.placed ~= second;
    pushFood(state.stacks[40], FoodType.SEED);
    pushFood(state.stacks[41], FoodType.SEED);

    takeTurn(state, 0);
    takeTurn(state, 1);

    assert(state.returnStreak == 2);
    bool sawStreakBonus = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.STREAK_BONUS && event.points == 1)
            sawStreakBonus = true;
    }
    assert(sawStreakBonus);
}


unittest
{
    GameState state;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 2;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [41];
    state.placed ~= sparrow;

    takeTurn(state, 1);
    pushFood(state.stacks[42], FoodType.SEED);
    takeTurn(state, 2);

    assert(state.placed[0].scoreSuppressed);
    assert(state.placed[2].foodEaten == 1);
    assert(state.stacks[42].count == 0);
    assert(state.visited[42]);
    // The call, doubled route award, and doubled seed pickup use the current
    // scoring baseline; only the Chickadee's route has completed so far.
    const int expectedMobbingScore = MOBBING_CALL_BASE_POINTS
        + ROUTE_COMPLETION_POINTS * 2
        + (foodPoints(FoodType.SEED) + specialtyFoodBonus(BirdKind.SPARROW, FoodType.SEED)) * 2;
    assert(state.score == expectedMobbingScore);

    bool sawDoubledForage = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.ATE && event.cell == 42 && event.points == 4)
            sawDoubledForage = true;
    }
    assert(sawDoubledForage);
}

unittest
{
    // One Chickadee can rally multiple placed predators in the same pass.
    GameState state;

    foreach (cell; [40, 42])
    {
        PlacedBird hawk;
        hawk.kind = BirdKind.HAWK;
        hawk.nest = cast(int) state.placed.length;
        hawk.handSlot = -1;
        hawk.locked = true;
        hawk.path = [cell];
        state.placed ~= hawk;
    }

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 2;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [41];
    state.placed ~= chickadee;

    takeTurn(state, 2);

    assert(state.placed[0].scoreSuppressed);
    assert(state.placed[1].scoreSuppressed);
    assert(state.mobbingZones.length == 2);
}

unittest
{
    // A mobbed predator is score-suppressed, and the whole allied flock is protected.
    GameState state;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [40];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 2;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    takeTurn(state, 2);
    assert(state.placed[0].scoreSuppressed);

    takeTurn(state, 0);

    assert(!state.placed[0].hasHunted);
    assert(!state.placed[1].eaten);
    assert(state.placed[1].mobbingProtected);
    assert(state.score == MOBBING_CALL_BASE_POINTS + ROUTE_COMPLETION_POINTS * 2);
    bool sawCatch = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.PREDATOR_EATEN)
            sawCatch = true;
    }
    assert(!sawCatch);
}

unittest
{
    // Mobbing detects a predator approaching on its next movement window,
    // even when the Chickadee moves first and the predator has not moved yet.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41, 42, 43, 44];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [42];
    state.placed ~= sparrow;

    pushFood(state.stacks[42], FoodType.SEED);
    pushFood(state.stacks[42], FoodType.SEED);
    takeTurn(state, 0);

    assert(state.placed[1].scoreSuppressed);
    assert(state.mobbingZones.length == 1);

    // The Sparrow can forage from the mobbing area and receives x2 food score.
    takeTurn(state, 2);
    assert(state.placed[2].foodEaten == 1);
    bool sawDoubledForage = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.ATE && event.bird == 2 && event.points == 4)
            sawDoubledForage = true;
    }
    assert(sawDoubledForage);
}

unittest
{
    // A mobbing call redirects the allied flock around the Chickadee and
    // protects every allied bird from a Hawk/Eagle hunt for the round.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [41, 42, 43];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    takeTurn(state, 0);

    assert(state.placed[0].mobbingProtected);
    assert(state.placed[2].mobbingProtected);
    assert(state.placed[2].path.length > 3);
    int flockTarget = state.placed[2].path[$ - 1];
    assert(flockTarget != 40);
    assert(absolute(rowOf(flockTarget) - rowOf(40)) <= 2);
    assert(absolute(colOf(flockTarget) - colOf(40)) <= 2);

    // The Hawk crosses the Sparrow's current tile but cannot catch a protected bird.
    takeTurn(state, 1);
    assert(!state.placed[2].eaten);
    assert(!state.placed[1].hasHunted);
}

unittest
{
    // Threat detection happens before the next bird moves, even if a raptor
    // is first in the turn order. The flock is protected before it can hunt.
    GameState state;
    state.phase = Phase.RESOLVING;
    state.turnOrder = [0, 1, 2];

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41];
    state.placed ~= hawk;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 1;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [41, 42];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    resolveNextTurn(state);

    assert(state.placed[1].mobbingProtected);
    assert(state.placed[2].mobbingProtected);
    assert(!state.placed[0].hasHunted);
    assert(!state.placed[2].eaten);
}

unittest
{
    // Birds that already returned to their nests still rejoin the Chickadee's
    // formation, but do not receive a second route payout or egg reward.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41];
    state.placed ~= hawk;

    PlacedBird robin;
    robin.kind = BirdKind.ROBIN;
    robin.nest = 2;
    robin.handSlot = -1;
    robin.locked = true;
    robin.path = [50, 49];
    robin.started = true;
    robin.finished = true;
    robin.progress = 2;
    robin.pointsEarned = 9;
    robin.roundPointsEarned = 9;
    robin.eggsLaid = 2;
    state.placed ~= robin;

    takeTurn(state, 0);

    assert(state.placed[2].mobbingProtected);
    assert(state.placed[2].mobbingRecalled);
    assert(!state.placed[2].finished);
    assert(!state.placed[2].started);
    assert(state.placed[2].progress == 0);
    assert(state.placed[2].path.length > 2);
    assert(state.placed[2].pointsEarned == 9);
    assert(state.placed[2].eggsLaid == 2);
}

unittest
{
    // Birds placed on a later player turn join an already-active flock call.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41];
    hawk.scoreSuppressed = true;
    state.placed ~= hawk;

    PlacedBird earlierSparrow;
    earlierSparrow.kind = BirdKind.SPARROW;
    earlierSparrow.nest = 2;
    earlierSparrow.handSlot = -1;
    earlierSparrow.locked = true;
    earlierSparrow.path = [39, 30];
    earlierSparrow.mobbingProtected = true;
    state.placed ~= earlierSparrow;

    state.mobbingChickadee = 0;
    state.mobbingCenter = 40;

    PlacedBird laterRobin;
    laterRobin.kind = BirdKind.ROBIN;
    laterRobin.nest = 3;
    laterRobin.handSlot = -1;
    laterRobin.locked = true;
    laterRobin.path = [48, 39, 30];
    state.placed ~= laterRobin;

    activateThreatenedMobbing(state);

    assert(state.placed[3].mobbingProtected);
    assert(state.placed[3].path.length > 3);
    int target = state.placed[3].path[$ - 1];
    assert(absolute(rowOf(target) - rowOf(40)) <= 1);
    assert(absolute(colOf(target) - colOf(40)) <= 1);
}


unittest
{
    // A not-yet-started raptor's next route cell is checked, not just its
    // entry cell. This prevents it from reaching a prey before the call fires.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [45, 42]; // current cell is distant; next cell is within two
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [42];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    activateThreatenedMobbing(state);

    assert(state.placed[1].scoreSuppressed);
    assert(state.placed[2].mobbingProtected);
    assert(!state.placed[2].eaten);
}

unittest
{
    // The mobbing formation follows the Chickadee as it advances along its route.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40, 41, 42];
    chickadee.started = true;
    chickadee.progress = 1;
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [50, 49, 48];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    activateThreatenedMobbing(state);
    assert(state.mobbingCenter == 40);

    takeTurn(state, 0);

    assert(state.mobbingCenter == 41);
    int target = state.placed[2].path[$ - 1];
    assert(absolute(rowOf(target) - rowOf(41)) <= 1);
    assert(absolute(colOf(target) - colOf(41)) <= 1);
    assert(state.placed[2].mobbingProtected);
    assert(state.mobbingZones.length == 1 && state.mobbingZones[0].cell == 41);
}

unittest
{
    // One call protects the flock from both predator species, not just the
    // raptor that first triggered the call.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40, 41, 42];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [41, 42];
    state.placed ~= hawk;

    PlacedBird eagle;
    eagle.kind = BirdKind.EAGLE;
    eagle.nest = 2;
    eagle.handSlot = -1;
    eagle.locked = true;
    eagle.path = [42, 43];
    state.placed ~= eagle;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 3;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [41];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    PlacedBird robin;
    robin.kind = BirdKind.ROBIN;
    robin.nest = 4;
    robin.handSlot = -1;
    robin.locked = true;
    robin.path = [42];
    robin.started = true;
    robin.progress = 1;
    state.placed ~= robin;

    activateThreatenedMobbing(state);

    assert(state.placed[1].scoreSuppressed);
    assert(state.placed[2].scoreSuppressed);
    assert(state.placed[3].mobbingProtected);
    assert(state.placed[4].mobbingProtected);

    takeTurn(state, 1);
    takeTurn(state, 2);
    assert(!state.placed[3].eaten);
    assert(!state.placed[4].eaten);
    assert(!state.placed[1].hasHunted);
    assert(!state.placed[2].hasHunted);
}

unittest
{
    // Chickadees are immune to both Hawk and Eagle hunts.
    foreach (hunterKind; [BirdKind.HAWK, BirdKind.EAGLE])
    {
        GameState state;
        PlacedBird hunter;
        hunter.kind = hunterKind;
        hunter.nest = 0;
        hunter.handSlot = -1;
        hunter.locked = true;
        hunter.path = [40];
        state.placed ~= hunter;

        PlacedBird chickadee;
        chickadee.kind = BirdKind.CHICKADEE;
        chickadee.nest = 1;
        chickadee.handSlot = -1;
        chickadee.locked = true;
        chickadee.path = [40];
        state.placed ~= chickadee;
        state.nestBird[0] = 0;
        state.nestBird[1] = 1;

        takeTurn(state, 0);
        assert(!state.placed[1].eaten);
        assert(!state.placed[0].hasHunted);
        assert(state.nestBird[1] == 1);
    }
}

unittest
{
    // An adjacent bird is not caught; the predator must cross its exact tile.
    GameState state;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [41];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;

    takeTurn(state, 0);
    assert(!state.placed[1].eaten);
    assert(!state.placed[0].hasHunted);
}

unittest
{
    // A predator cannot catch a bird before that bird has started flying.
    GameState state;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [40];
    state.placed ~= sparrow;

    takeTurn(state, 0);
    assert(!state.placed[1].eaten);
    assert(!state.placed[0].hasHunted);
}

unittest
{
    // A predator entering an already deployed Chickadee's radius triggers
    // Mobbing Call even after the Chickadee has taken its own movement turn.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40, 41, 42, 43, 44];
    chickadee.started = true;
    chickadee.progress = 1;
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [40];
    state.placed ~= hawk;

    takeTurn(state, 1);
    assert(state.placed[1].scoreSuppressed);
    assert(state.mobbingZones.length == 1);

    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 2;
    sparrow.handSlot = -1;
    sparrow.locked = true;
    sparrow.path = [42];
    state.placed ~= sparrow;

    pushFood(state.stacks[42], FoodType.SEED);
    takeTurn(state, 2);

    bool sawDoubledForage = false;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.ATE && event.bird == 2 && event.points == 4)
            sawDoubledForage = true;
    }
    assert(sawDoubledForage);
}

unittest
{
    // Seed Pouch increases every bird's first-flight carrying capacity.
    GameState state = freshBirdPhase();
    state.run.campaign.ownedTrinketIds ~= "seed_pouch";
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    resolveNextTurn(state);
    assert(state.placed[0].room == birdCards[BirdKind.SPARROW].capacity + 1);
}

unittest
{
    // Field Observer adds its score bonus to every collected food item.
    GameState state = freshBirdPhase();
    state.run.campaign.ownedBirderIds ~= "field_observer";
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    // The Sparrow reaches food at cell 12 on its second movement action.
    resolveNextTurn(state);
    resolveNextTurn(state);

    bool foundFoodEvent;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.ATE)
        {
            foundFoodEvent = true;
            assert(event.points == foodPoints(FoodType.SEED) + 2);
        }
    }
    assert(foundFoodEvent);
}

unittest
{
    // Nest Charm adds one egg when a bird returns with food.
    GameState state = freshBirdPhase();
    state.run.campaign.ownedTrinketIds ~= "nest_charm";
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    resolveAll(state);
    assert(state.placed[0].eggsLaid == state.placed[0].foodEaten * EGGS_PER_FOOD + 1);
}

unittest
{
    // Research Coordinator counts distinct other Birders, without double-counting copies.
    GameState state = freshBirdPhase();
    state.run.campaign.ownedBirderIds ~= "field_observer";
    state.run.campaign.ownedBirderIds ~= "feeder_researcher";
    state.run.campaign.ownedBirderIds ~= "research_coordinator";
    state.run.campaign.ownedBirderIds ~= "field_observer";
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    // The Sparrow reaches food at cell 12 on its second movement action.
    resolveNextTurn(state);
    resolveNextTurn(state);

    bool foundFoodEvent;
    foreach (event; state.events)
    {
        if (event.kind == EventKind.ATE)
        {
            foundFoodEvent = true;
            assert(event.points == foodPoints(FoodType.SEED) + 1 + 1 + 2);
        }
    }
    assert(foundFoodEvent);
}

unittest
{
    // Full flight-flow regression: a Chickadee calls the flock before a raptor
    // can hunt, allied birds redirect into its formation, and both raptor types
    // are prevented from catching any protected bird.
    GameState state;

    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.nest = 0;
    chickadee.handSlot = -1;
    chickadee.locked = true;
    chickadee.path = [40, 41, 42];
    state.placed ~= chickadee;

    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 1;
    hawk.handSlot = -1;
    hawk.locked = true;
    hawk.path = [42, 41, 40];
    state.placed ~= hawk;

    PlacedBird eagle;
    eagle.kind = BirdKind.EAGLE;
    eagle.nest = 2;
    eagle.handSlot = -1;
    eagle.locked = true;
    eagle.path = [24, 33, 42]; // Approaches the Chickadee from a separate lane.
    state.placed ~= eagle;

    PlacedBird robin;
    robin.kind = BirdKind.ROBIN;
    robin.nest = 3;
    robin.handSlot = -1;
    robin.locked = true;
    robin.path = [50, 49, 48];
    state.placed ~= robin;

    state.nestBird[0] = 0;
    state.nestBird[1] = 1;
    state.nestBird[2] = 2;
    state.nestBird[3] = 3;

    beginFlight(state);
    resolveAll(state);

    assert(state.placed[0].mobbingProtected);
    assert(state.placed[1].scoreSuppressed);
    assert(state.placed[2].scoreSuppressed);
    assert(state.placed[3].mobbingProtected);
    assert(!state.placed[1].hasHunted && !state.placed[2].hasHunted);
    assert(!state.placed[3].eaten);

    int rallyCell = state.mobbingCenter;
    int robinTarget = state.placed[3].path[$ - 1];
    assert(absolute(rowOf(robinTarget) - rowOf(rallyCell)) <= 1);
    assert(absolute(colOf(robinTarget) - colOf(rallyCell)) <= 1);
}



unittest
{
    // Hummingbirds score their flower-nectar specialty, while other birds ignore it.
    GameState state;
    PlacedBird bird;
    bird.kind = BirdKind.HUMMINGBIRD;
    bird.nest = 0;
    bird.path = [40];
    state.placed ~= bird;
    pushFood(state.stacks[40], FoodType.FLOWER);
    takeTurn(state, 0);
    assert(state.placed[0].foodEaten == 1);
    assert(state.events[1].kind == EventKind.ATE);
    assert(state.events[1].points == foodPoints(FoodType.FLOWER) + 1);
}

unittest
{
    // A Crow steals eggs only when its route crosses another occupied nest's edge tile.
    GameState state;
    enum targetNest = 28; // left edge, one row below the top corner
    PlacedBird crow;
    crow.kind = BirdKind.CROW;
    crow.nest = 0;
    crow.path = flightPath(BirdKind.CROW, crow.nest);
    state.placed ~= crow;

    PlacedBird robin;
    robin.kind = BirdKind.ROBIN;
    robin.nest = targetNest;
    robin.finished = true;
    robin.eggsLaid = 2;
    state.placed ~= robin;
    state.nestBird[targetNest] = 1;
    state.nestEggs[targetNest] = 2;
    state.run.eggs = 2;
    state.eggsEarned = 2;

    while (!state.placed[0].finished)
        takeTurn(state, 0);
    assert(state.placed[0].eggsStolen == 2);
    assert(state.placed[0].foodEaten == 0); // stolen eggs do not generate replacement eggs
    assert(state.nestEggs[targetNest] == 0);
    assert(state.placed[1].eggsLaid == 0);
    assert(state.run.eggs == 0 && state.eggsEarned == 0);
    const int stolenScore = 2 * (foodPoints(FoodType.EGG) + 1);
    const int routeMultiplierBonus = (stolenScore * ROUTE_MULTIPLIER_NUMERATOR + 1) / 2 - stolenScore;
    assert(state.score == stolenScore + ROUTE_COMPLETION_POINTS + routeMultiplierBonus);
}

unittest
{
    // An inland route that never reaches a nest entry tile cannot steal its eggs.
    GameState state;
    enum targetNest = 10;
    PlacedBird crow;
    crow.kind = BirdKind.CROW;
    crow.nest = 0;
    crow.path = [40];
    state.placed ~= crow;
    PlacedBird robin;
    robin.kind = BirdKind.ROBIN;
    robin.nest = targetNest;
    robin.eggsLaid = 2;
    state.placed ~= robin;
    state.nestBird[targetNest] = 1;
    state.nestEggs[targetNest] = 2;
    state.run.eggs = 2;

    takeTurn(state, 0);
    assert(state.placed[0].eggsStolen == 0);
    assert(state.nestEggs[targetNest] == 2);
    assert(state.run.eggs == 2);
}

unittest
{
    // Hawk prey is restricted to small birds; Eagle's broader ability includes Crow.
    GameState hawkState;
    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.path = [40];
    hawkState.placed ~= hawk;
    PlacedBird crow;
    crow.kind = BirdKind.CROW;
    crow.path = [40];
    crow.started = true;
    crow.progress = 1;
    hawkState.placed ~= crow;
    takeTurn(hawkState, 0);
    assert(!hawkState.placed[1].eaten);

    GameState eagleState;
    PlacedBird eagle;
    eagle.kind = BirdKind.EAGLE;
    eagle.path = [40];
    eagleState.placed ~= eagle;
    PlacedBird crowForEagle;
    crowForEagle.kind = BirdKind.CROW;
    crowForEagle.path = [40];
    crowForEagle.started = true;
    crowForEagle.progress = 1;
    eagleState.placed ~= crowForEagle;
    takeTurn(eagleState, 0);
    assert(eagleState.placed[1].eaten);
    assert(eagleState.placed[0].hasHunted);
}

unittest
{
    // Vultures receive the stale-food bonus on food carried over from the previous round.
    GameState state;
    PlacedBird bird;
    bird.kind = BirdKind.VULTURE;
    bird.nest = 0;
    bird.path = [40];
    state.placed ~= bird;
    pushFood(state.stacks[40], FoodType.BERRY, true);
    takeTurn(state, 0);
    assert(state.events[1].kind == EventKind.ATE);
    assert(state.events[1].points == foodPoints(FoodType.BERRY) + VULTURE_LEFTOVER_BONUS);
}

unittest
{
    // Shiny Thing doubles ordinary egg laying and Hawthorne's hunt eggs.
    GameState state;
    state.run.campaign.ownedTrinketIds = ["shiny_thing", "hawthorne"];
    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.nest = 0;
    hawk.path = [40];
    state.placed ~= hawk;
    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    sparrow.nest = 1;
    sparrow.path = [40];
    sparrow.started = true;
    sparrow.progress = 1;
    state.placed ~= sparrow;
    state.nestBird[1] = 1;
    takeTurn(state, 0);
    assert(state.run.eggs == 4);
    assert(state.placed[0].eggsLaid == 4);
    assert(state.nestEggs[0] == 4);
    assert(state.run.campaign.hawthorneBirdsEaten == 1);
}


unittest
{
    // Shiny Thing doubles the eggs a bird lays after returning with food.
    GameState state = freshBirdPhase();
    state.run.campaign.ownedTrinketIds ~= "shiny_thing";
    putFood(state, 12, FoodType.SEED);
    place(state, 0, BirdKind.SPARROW, 3);
    beginFlight(state);
    resolveAll(state);
    assert(state.placed[0].foodEaten == 1);
    assert(state.placed[0].eggsLaid == 2);
    assert(state.run.eggs == 2);
}

unittest
{
    // Bucket Lister multiplies rare-bird scoring without changing common birds.
    GameState state;
    state.run.campaign.ownedBirderIds ~= "bucket_lister";
    PlacedBird raven;
    raven.kind = BirdKind.RAVEN;
    state.placed ~= raven;
    assert(addBirdScore(state, 0, 3) == 15);
    assert(state.score == 15);
}

unittest
{
    // Acoustic Analyst doubles score generated by a Chickadee call.
    GameState state;
    state.run.campaign.ownedBirderIds ~= "acoustic_analyst";
    PlacedBird chickadee;
    chickadee.kind = BirdKind.CHICKADEE;
    chickadee.path = [40];
    state.placed ~= chickadee;
    PlacedBird hawk;
    hawk.kind = BirdKind.HAWK;
    hawk.path = [41, 42];
    state.placed ~= hawk;
    activateThreatenedMobbing(state);
    bool foundCall;
    foreach (event; state.events)
        if (event.kind == EventKind.MOBBING && event.points == MOBBING_CALL_BASE_POINTS * 2)
            foundCall = true;
    assert(foundCall);
    assert(state.placed[1].scoreSuppressed);
}

unittest
{
    // Ornithologist rewards matching birds added to the same flock.
    GameState state;
    state.run.campaign.ownedBirderIds ~= "ornithologist";
    PlacedBird first;
    first.kind = BirdKind.SPARROW;
    first.path = [40];
    state.placed ~= first;
    PlacedBird second;
    second.kind = BirdKind.SPARROW;
    second.path = [41];
    state.placed ~= second;
    takeTurn(state, 0);
    takeTurn(state, 1);
    int bonuses;
    foreach (event; state.events)
        if (event.kind == EventKind.BIRDER_BONUS && event.detail == "Ornithologist")
            bonuses++;
    assert(bonuses == 2);
}

unittest
{
    // Bird Watcher scores once per distinct species at the end of a round.
    GameState state;
    state.playerTurn = PLAYER_TURNS_PER_ROUND;
    state.run.campaign.ownedBirderIds ~= "bird_watcher";
    PlacedBird sparrow;
    sparrow.kind = BirdKind.SPARROW;
    state.placed ~= sparrow;
    PlacedBird raven;
    raven.kind = BirdKind.RAVEN;
    state.placed ~= raven;
    PlacedBird sparrowAgain;
    sparrowAgain.kind = BirdKind.SPARROW;
    state.placed ~= sparrowAgain;
    finishTurn(state);
    bool sawUniqueBonus;
    foreach (event; state.events)
        if (event.kind == EventKind.BIRDER_BONUS && event.detail == "Bird Watcher" && event.points == 4)
            sawUniqueBonus = true;
    assert(sawUniqueBonus);
}

unittest
{
    // Raven can find an unowned random Trinket when it returns without food.
    bool foundTrinket;
    foreach (seed; 1 .. 2049)
    {
        GameState state;
        state.seed = cast(uint) seed;
        PlacedBird raven;
        raven.kind = BirdKind.RAVEN;
        raven.path = [40];
        state.placed ~= raven;
        takeTurn(state, 0);
        if (state.run.campaign.ownedTrinketIds.length > 0)
        {
            foundTrinket = true;
            assert(state.placed[0].ravenRewardAttempted);
            assert(state.events[$ - 1].kind == EventKind.TRINKET_FOUND);
            break;
        }
    }
    assert(foundTrinket);
}

unittest
{
    // Hawthorne adds ten percent per bird eaten to subsequent score awards.
    GameState state;
    state.run.campaign.ownedTrinketIds ~= "hawthorne";
    state.run.campaign.hawthorneBirdsEaten = 2;
    PlacedBird vulture;
    vulture.kind = BirdKind.VULTURE;
    state.placed ~= vulture;
    assert(addBirdScore(state, 0, 10) == 12);
}


unittest
{
    GameState state = freshBirdPhase();
    activateFoundTrinketRule(state, "bumper_crop");
    assert(state.activeRules.length == 1);
    assert(state.activeRules[0].name == "Forager's Compass");
    activateFoundTrinketRule(state, "bumper_crop");
    assert(state.activeRules.length == 1);
}
