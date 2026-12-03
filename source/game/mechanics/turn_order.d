module turn_order;

// Who flies first. Birds take turns by initiative (highest first); equal
// initiative goes in placement order. Rules can change a bird's initiative.

import birds : birdCards, isPredator;
import game_state;
import hook_context;
import rules : Hook, HookContext, runHook;

// A bird's initiative after rules have had their say.
int effectiveInitiative(ref GameState state, int index)
{
    HookContext ctx = makeContext(state, index);
    ctx.initiative = birdCards[state.placed[index].kind].initiative;
    runHook(state.activeRules, Hook.INITIATIVE, ctx);

    // Route effects change movement priority rather than changing distance.
    if (!isPredator(state.placed[index].kind))
    {
        foreach (modifier; state.run.campaign.routeModifiers)
        {
            if (modifier.id == "sheltered_canopy")
                ctx.initiative++;
            else if (modifier.id == "exposed_ridge")
                ctx.initiative--;
        }
    }

    return ctx.initiative;
}

// Indices into `placed`, highest initiative first. Equal initiative goes in
// placement order. The UI also uses this to preview the order while placing.
int[] currentTurnOrder(ref GameState state)
{
    int count = cast(int) state.placed.length;

    int[] order;
    int[] initiatives;
    for (int i = 0; i < count; i++)
    {
        order ~= i;
        initiatives ~= effectiveInitiative(state, i);
    }

    // Insertion sort, highest first. Strict < keeps equal values in
    // placement order.
    for (int i = 1; i < count; i++)
    {
        int key = order[i];
        int j = i;
        while (j > 0 && initiatives[order[j - 1]] < initiatives[key])
        {
            order[j] = order[j - 1];
            j--;
        }
        order[j] = key;
    }

    return order;
}

unittest
{
    // Highest initiative first; equal initiative keeps placement order.
    import birds : BirdKind;

    GameState state;
    foreach (kind; [BirdKind.SPARROW, BirdKind.WOODPECKER, BirdKind.CHICKADEE])
    {
        PlacedBird bird;
        bird.kind = kind;
        state.placed ~= bird;
    }

    assert(currentTurnOrder(state) == [2, 0, 1]);     // Chickadee 10, then Sparrow 5 and Woodpecker 5
}


unittest
{
    // Route modifiers affect movement order, not the number of cells per turn.
    import birds : BirdKind;

    GameState state;
    PlacedBird bird;
    bird.kind = BirdKind.SPARROW;
    state.placed ~= bird;

    int baseInitiative = effectiveInitiative(state, 0);
    state.run.campaign.routeModifiers ~= ActiveRouteModifier(
        "sheltered_canopy", ModifierDuration.NEXT_ROUND, 1);
    assert(effectiveInitiative(state, 0) == baseInitiative + 1);

    state.run.campaign.routeModifiers.length = 0;
    state.run.campaign.routeModifiers ~= ActiveRouteModifier(
        "exposed_ridge", ModifierDuration.NEXT_ROUND, 1);
    assert(effectiveInitiative(state, 0) == baseInitiative - 1);
}
