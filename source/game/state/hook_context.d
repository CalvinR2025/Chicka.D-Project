module hook_context;

// Builds the HookContext that the rule engine (rules.d) receives for a bird.

import game_state;
import rules : HookContext;

HookContext makeContext(ref const(GameState) state, int index)
{
    HookContext ctx;
    ctx.birdIndex = index;
    ctx.kind = state.placed[index].kind;
    ctx.nest = state.placed[index].nest;
    ctx.foodEaten = state.placed[index].foodEaten;
    ctx.score = state.score;
    return ctx;
}
