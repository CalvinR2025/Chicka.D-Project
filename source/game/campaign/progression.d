module progression;

// Campaign flow, route generation, boss challenges, and season rewards.
// Balance data is concentrated here so route/reward tuning stays separate from screens.

import game_state;
import birds : BirdKind, allBirdKinds;
import rounds : restartRound, startNextRound, roundComplete;
import rules : Rule, goldenNest, insertRule;
import std.random : Random, uniform;

struct SeasonReward
{
    string id;
    string name;
    string description;
}

struct RouteOption
{
    string id;
    string name;
    string description;
    string challengeId;
    string[] modifierIds;
    int risk;
    int rewardTier;
}

struct RouteChoice
{
    RouteOption[ROUTES_PER_MAP] options;
}

// Round four of each season is always its boss/challenge round.
bool isBossRound(ref const(Run) run)
{
    return run.campaign.roundInSeason == ROUNDS_PER_SEASON;
}

int campaignRound(ref const(Run) run)
{
    return (run.campaign.season - 1) * ROUNDS_PER_SEASON + run.campaign.roundInSeason;
}

// Keep the score curve configurable; the initial target and growth rate still
// belong to game-balance decisions rather than screen code.
int scoreRequirement(int campaignRoundNumber, int initialTarget, int increasePerRound)
{
    if (campaignRoundNumber < 1) campaignRoundNumber = 1;
    return initialTarget + (campaignRoundNumber - 1) * increasePerRound;
}

// Deterministic two-branch map. Both options are regenerated identically if
// the screen is redrawn or the player returns to it.
RouteChoice generateRouteChoice(ref const(GameState) state)
{
    RouteOption[4] pool;

    pool[0] = RouteOption(
        "sheltered_canopy", "Sheltered Canopy",
        "Low risk. Non-predatory birds gain +1 initiative during the next round.",
        "clear_skies", ["sheltered_canopy"], 1, 1);
    pool[1] = RouteOption(
        "foragers_hollow", "Forager's Hollow",
        "Moderate risk. Food is worth one extra point for the next two rounds.",
        "abundant_ground", ["forager_hollow"], 2, 2);
    pool[2] = RouteOption(
        "exposed_ridge", "Exposed Ridge",
        "High risk. Non-predatory birds lose 1 initiative, but food is worth two extra points next round.",
        "crosswind", ["exposed_ridge"], 3, 3);
    pool[3] = RouteOption(
        "old_growth_grove", "Old-Growth Grove",
        "Low risk. Birds returning with food lay one extra egg for the rest of the run.",
        "ancient_forest", ["old_growth"], 1, 2);

    auto rng = Random(state.run.campaign.runSeed
        + 104729u * cast(uint) campaignRound(state.run)
        + 31u * cast(uint) state.run.campaign.season);

    int first = uniform(0, cast(int) pool.length, rng);
    int second = uniform(0, cast(int) pool.length - 1, rng);
    if (second >= first) second++;

    RouteChoice choice;
    choice.options[0] = pool[first];
    choice.options[1] = pool[second];
    return choice;
}

// Expire modifiers after the round they affected, before attaching the next
// route's modifiers. MULTI_ROUND counts completed rounds after acquisition.
void advanceRouteModifierDurations(ref CampaignProgress campaign)
{
    ActiveRouteModifier[] remaining;
    foreach (modifier; campaign.routeModifiers)
    {
        final switch (modifier.duration)
        {
            case ModifierDuration.NEXT_ROUND:
                break;
            case ModifierDuration.MULTI_ROUND:
                if (modifier.roundsRemaining > 1)
                {
                    ActiveRouteModifier next = modifier;
                    next.roundsRemaining--;
                    remaining ~= next;
                }
                break;
            case ModifierDuration.REST_OF_RUN:
                remaining ~= modifier;
                break;
        }
    }
    campaign.routeModifiers = remaining;
}

private ActiveRouteModifier routeModifierFor(string id)
{
    final switch (routeModifierDuration(id))
    {
        case ModifierDuration.NEXT_ROUND:
            return ActiveRouteModifier(id, ModifierDuration.NEXT_ROUND, 1);
        case ModifierDuration.MULTI_ROUND:
            return ActiveRouteModifier(id, ModifierDuration.MULTI_ROUND, 2);
        case ModifierDuration.REST_OF_RUN:
            return ActiveRouteModifier(id, ModifierDuration.REST_OF_RUN, 0);
    }
}

private ModifierDuration routeModifierDuration(string id)
{
    switch (id)
    {
        case "sheltered_canopy":
        case "exposed_ridge":
            return ModifierDuration.NEXT_ROUND;
        case "forager_hollow":
            return ModifierDuration.MULTI_ROUND;
        case "old_growth":
            return ModifierDuration.REST_OF_RUN;
        default:
            return ModifierDuration.NEXT_ROUND;
    }
}

// Select a route, apply its run modifier, and prepare either the next normal
// round or the boss challenge selection screen.
void selectRoute(ref GameState state, int optionIndex)
{
    if (state.run.campaign.screen != CampaignScreen.ROUTE_MAP
        || optionIndex < 0 || optionIndex >= ROUTES_PER_MAP)
        return;

    RouteChoice choice = generateRouteChoice(state);
    RouteOption selected = choice.options[optionIndex];

    advanceRouteModifierDurations(state.run.campaign);
    foreach (id; selected.modifierIds)
        state.run.campaign.routeModifiers ~= routeModifierFor(id);

    state.run.campaign.routeChoicePending = false;
    state.run.campaign.screen = CampaignScreen.NONE;
    state.run.campaign.roundInSeason++;

    if (isBossRound(state.run))
    {
        state.run.campaign.screen = CampaignScreen.BOSS_CHALLENGE;
        return;
    }

    startNextRound(state);
}

// Boss round choice: environmental pressure or a score challenge. The score
// challenge uses the player's own previous-round score rather than an invented
// fixed target.
void beginBossChallenge(ref GameState state, string challengeId)
{
    if (state.run.campaign.screen != CampaignScreen.BOSS_CHALLENGE)
        return;

    if (challengeId != "boss_drought" && challengeId != "boss_high_mark")
        return;

    state.run.campaign.activeBossChallengeId = challengeId;
    state.run.campaign.screen = CampaignScreen.NONE;
    startNextRound(state);
}

// Check the boss result before allowing the season reward choice.
void resolveBossResult(ref GameState state)
{
    if (!isBossRound(state.run) || !roundComplete(state))
        return;

    if (state.run.campaign.activeBossChallengeId == "boss_high_mark"
        && state.score <= state.run.campaign.previousRoundScore)
    {
        state.run.campaign.screen = CampaignScreen.FAILURE;
        return;
    }

    prepareSeasonRewards(state);
    state.run.campaign.screen = CampaignScreen.SEASON_REWARD;
    state.run.campaign.seasonRewardPending = true;
    state.run.campaign.seasonRewardChoicePending = true;
}

private void prepareSeasonRewards(ref GameState state)
{
    if (state.run.campaign.rewardChoicesReady)
        return;

    RewardOption[4] pool;
    pool[0] = RewardOption(
        "golden_roost", "Golden Roost", "Permanent Upgrade",
        "Birds that return with food lay one extra egg.",
        RewardKind.PERMANENT_UPGRADE, 1, 0, BirdKind.SPARROW);
    pool[1] = RewardOption(
        "seasonal_bloom", "Seasonal Bloom", "Seasonal Bonus",
        "Food is worth one extra point during the next season.",
        RewardKind.SEASONAL_BONUS, 1, ROUNDS_PER_SEASON, BirdKind.SPARROW);
    pool[2] = RewardOption(
        "egg_cache", "Egg Cache", "Resource Reward",
        "Immediately gain five eggs to spend in the shop.",
        RewardKind.RESOURCE, 5, 0, BirdKind.SPARROW);
    pool[3] = RewardOption(
        "flock_expansion", "Flock Expansion", "Flock Expansion",
        "Add one additional bird card to your flock.",
        RewardKind.FLOCK_EXPANSION, 1, 0, BirdKind.SPARROW);

    auto rng = Random(state.run.campaign.runSeed + 65537u * cast(uint) state.run.campaign.season);
    int first = uniform(0, cast(int) pool.length, rng);
    int second = uniform(0, cast(int) pool.length - 1, rng);
    if (second >= first) second++;
    int third = uniform(0, cast(int) pool.length - 2, rng);
    int low = first < second ? first : second;
    int high = first > second ? first : second;
    if (third >= low) third++;
    if (third >= high) third++;

    state.run.campaign.rewardChoices[0] = pool[first];
    state.run.campaign.rewardChoices[1] = pool[second];
    state.run.campaign.rewardChoices[2] = pool[third];
    state.run.campaign.rewardChoicesReady = true;
}

// Claim exactly one of the three generated season rewards, then open the shop.
void chooseSeasonReward(ref GameState state, int optionIndex)
{
    if (state.run.campaign.screen != CampaignScreen.SEASON_REWARD
        || optionIndex < 0 || optionIndex >= SEASON_REWARD_CHOICES)
        return;

    RewardOption reward = state.run.campaign.rewardChoices[optionIndex];
    final switch (reward.kind)
    {
        case RewardKind.PERMANENT_UPGRADE:
            insertRule(state.activeRules, goldenNest(reward.amount));
            break;
        case RewardKind.SEASONAL_BONUS:
            // One extra count accounts for the modifier-duration tick when
            // leaving the boss shop; the effect then lasts all four next-season rounds.
            state.run.campaign.routeModifiers ~= ActiveRouteModifier(
                reward.id, ModifierDuration.MULTI_ROUND, reward.duration + 1);
            break;
        case RewardKind.RESOURCE:
            state.run.eggs += reward.amount;
            break;
        case RewardKind.FLOCK_EXPANSION:
            auto rng = Random(state.run.campaign.runSeed
                + 8191u * cast(uint) state.run.campaign.season);
            state.run.bonusBirds ~= allBirdKinds[uniform(0, cast(int) allBirdKinds.length, rng)];
            break;
    }

    state.run.campaign.screen = CampaignScreen.NONE;
    state.run.campaign.seasonRewardPending = false;
    state.run.campaign.seasonRewardChoicePending = false;
    state.run.campaign.afterBossShop = true;
    state.run.campaign.rewardChoicesReady = false;
}

// After a normal shop, proceed to the route map. After a boss shop, start the
// next season or display the campaign-complete screen after the final season.
void continueAfterShop(ref GameState state)
{
    if (state.phase != Phase.SHOP)
        return;

    if (!state.run.campaign.afterBossShop)
    {
        state.run.campaign.routeChoicePending = true;
        state.run.campaign.screen = CampaignScreen.ROUTE_MAP;
        return;
    }

    advanceRouteModifierDurations(state.run.campaign);
    state.run.campaign.afterBossShop = false;
    state.run.campaign.activeBossChallengeId = "";

    if (state.run.campaign.season >= SEASONS_PER_RUN)
    {
        state.run.campaign.campaignComplete = true;
        state.run.campaign.screen = CampaignScreen.COMPLETE;
        return;
    }

    completeSeason(state);
    startNextRound(state);
}

// Called only after the player has selected one of the three season rewards.
void completeSeason(ref GameState state)
{
    if (state.run.campaign.season >= SEASONS_PER_RUN)
    {
        state.run.campaign.campaignComplete = true;
        state.run.campaign.seasonRewardPending = false;
        state.run.campaign.seasonRewardChoicePending = false;
        return;
    }

    state.run.campaign.season++;
    state.run.campaign.roundInSeason = 1;
    state.run.campaign.seasonRetryUsed = false;
    state.run.campaign.seasonRewardPending = false;
    state.run.campaign.seasonRewardChoicePending = false;
    state.run.campaign.routeChoicePending = false;
    state.run.campaign.rewardChoicesReady = false;
}

// A failed scoring boss consumes the season's one retry and forfeits all eggs.
// Returns false when the season retry has already been used.
bool retryFailedRound(ref GameState state)
{
    if (state.run.campaign.seasonRetryUsed)
        return false;

    state.run.campaign.seasonRetryUsed = true;
    state.run.eggs = 0;
    state.run.campaign.screen = CampaignScreen.NONE;
    restartRound(state, state.seed);
    return true;
}

version (unittest)
{
    import rounds : newGame;
}

unittest
{
    // Route map choices are deterministic and start the next normal round.
    GameState state;
    newGame(state, 101);
    state.phase = Phase.SHOP;
    state.run.campaign.screen = CampaignScreen.ROUTE_MAP;

    RouteChoice first = generateRouteChoice(state);
    RouteChoice second = generateRouteChoice(state);
    assert(first.options[0].id == second.options[0].id);
    assert(first.options[1].id == second.options[1].id);
    assert(first.options[0].id != first.options[1].id);

    selectRoute(state, 0);
    assert(state.run.round == 2);
    assert(state.run.campaign.roundInSeason == 2);
    assert(state.run.campaign.screen == CampaignScreen.NONE);
    assert(state.run.campaign.routeModifiers.length == 1);
}

unittest
{
    // A route leading into round four opens the boss challenge before dealing it.
    GameState state;
    newGame(state, 102);
    state.run.round = 3;
    state.run.campaign.roundInSeason = 3;
    state.phase = Phase.SHOP;
    state.run.campaign.screen = CampaignScreen.ROUTE_MAP;

    selectRoute(state, 1);
    assert(state.run.campaign.roundInSeason == ROUNDS_PER_SEASON);
    assert(state.run.campaign.screen == CampaignScreen.BOSS_CHALLENGE);
    assert(state.run.round == 3);

    beginBossChallenge(state, "boss_drought");
    assert(state.run.round == 4);
    assert(state.run.campaign.activeBossChallengeId == "boss_drought");
    assert(state.phase == Phase.PLACING);
}

unittest
{
    // Boss scoring challenge compares against the previous round and grants three choices.
    GameState state;
    newGame(state, 103);
    state.run.campaign.roundInSeason = ROUNDS_PER_SEASON;
    state.run.campaign.previousRoundScore = 20;
    state.run.campaign.activeBossChallengeId = "boss_high_mark";
    state.playerTurn = PLAYER_TURNS_PER_ROUND;
    state.phase = Phase.RESULTS;
    state.score = 21;

    resolveBossResult(state);
    assert(state.run.campaign.screen == CampaignScreen.SEASON_REWARD);
    assert(state.run.campaign.rewardChoicesReady);
    assert(state.run.campaign.rewardChoices[0].id != state.run.campaign.rewardChoices[1].id);
    assert(state.run.campaign.rewardChoices[1].id != state.run.campaign.rewardChoices[2].id);

    chooseSeasonReward(state, 0);
    assert(state.run.campaign.screen == CampaignScreen.NONE);
    assert(state.run.campaign.afterBossShop);
}

unittest
{
    // The seasonal retry replays the boss round and forfeits all eggs.
    GameState state;
    newGame(state, 104);
    state.run.eggs = 9;
    state.run.campaign.activeBossChallengeId = "boss_high_mark";
    state.run.campaign.screen = CampaignScreen.FAILURE;

    assert(retryFailedRound(state));
    assert(state.run.eggs == 0);
    assert(state.run.campaign.seasonRetryUsed);
    assert(state.phase == Phase.PLACING);
    assert(!retryFailedRound(state));
}

unittest
{
    // Multi-round modifiers decrement once per completed round; permanent ones remain.
    CampaignProgress campaign;
    campaign.routeModifiers ~= ActiveRouteModifier("forager_hollow", ModifierDuration.MULTI_ROUND, 2);
    campaign.routeModifiers ~= ActiveRouteModifier("old_growth", ModifierDuration.REST_OF_RUN, 0);

    advanceRouteModifierDurations(campaign);
    assert(campaign.routeModifiers.length == 2);
    assert(campaign.routeModifiers[0].roundsRemaining == 1);
    advanceRouteModifierDurations(campaign);
    assert(campaign.routeModifiers.length == 1);
    assert(campaign.routeModifiers[0].id == "old_growth");
}
