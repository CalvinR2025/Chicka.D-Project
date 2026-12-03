module rules;

// Runs modifiers at defined hooks; additive rules precede multiplicative rules.

import birds : BirdKind, isPredator;
import food : FoodType, foodPoints;

enum Hook
{
    INITIATIVE,    // while working out turn order                (ctx.initiative)
    BIRD_START,    // on a bird's very first turn                 (ctx.capacity)
    FOOD_POINTS,   // each time a bird eats one food item         (ctx.points)
    BIRD_END,      // when a bird reaches the end of its path     (ctx.bonus)
    EGGS,          // when a bird returns home with food          (ctx.eggs)
    ROUND_END      // once, after the last bird has finished      (ctx.bonus)
}

// Additive modifiers run before multiplicative modifiers.
enum PRIORITY_ADD = 0;
enum PRIORITY_MULTIPLY = 100;

struct HookContext
{
// What is happening (rules should only read these)
    BirdKind kind;
    int birdIndex = -1;    // which placed bird (index into GameState.placed)
    int nest = -1;
    int cell = -1;         // grid cell of the food being eaten
    FoodType foodType;     // type of the food being eaten
    int foodEaten;         // items this bird has eaten so far
    int score;             // total score so far

// Values rules may change
    int initiative;        // Hook.INITIATIVE
    int capacity;          // Hook.BIRD_START
    int points;            // Hook.FOOD_POINTS
    int eggs;              // Hook.EGGS: eggs the bird is about to lay
    int bonus;             // Hook.BIRD_END and Hook.ROUND_END
}

alias RuleFn = void delegate(ref HookContext ctx);

struct Rule
{
    string name;
    string description;
    Hook hook;
    int priority;
    RuleFn apply;
}

// Insert by priority; equal-priority rules keep insertion order.
void insertRule(ref Rule[] rules, Rule rule)
{
    size_t at = rules.length;
    while (at > 0 && rules[at - 1].priority > rule.priority)
        at--;

    rules = rules[0 .. at] ~ rule ~ rules[at .. $];
}

void runHook(const(Rule)[] rules, Hook hook, ref HookContext ctx)
{
    foreach (rule; rules)
    {
        if (rule.hook == hook)
            rule.apply(ctx);
    }
}

// Collectible effects
// Rule-backed Trinkets and Birders; inactive until acquired.

// Hook.FOOD_POINTS, additive: every food item is worth more.
Rule bumperCrop(int extra)
{
    return Rule(
        "Forager's Compass",
        "Guides foragers to better finds: +1 point per food pickup.",
        Hook.FOOD_POINTS,
        PRIORITY_ADD,
        (ref HookContext ctx) { ctx.points += extra; }
    );
}

// Hook.FOOD_POINTS, multiplicative: fish is worth double.
Rule fishFry()
{
    return Rule(
        "Riverglass Lens",
        "Reveals valuable fish: fish pickups score twice as much.",
        Hook.FOOD_POINTS,
        PRIORITY_MULTIPLY,
        (ref HookContext ctx) { if (ctx.foodType == FoodType.FISH) ctx.points *= 2; }
    );
}

// Hook.BIRD_END: a flat bonus for a well-fed bird.
Rule fullCrop()
{
    return Rule(
        "Harvest Whistle",
        "A well-fed return (three or more foods) earns +3 points.",
        Hook.BIRD_END,
        PRIORITY_ADD,
        (ref HookContext ctx) { if (ctx.foodEaten >= 3) ctx.bonus += 3; }
    );
}

// Hook.INITIATIVE: changes turn order.
Rule dawnChorus()
{
    return Rule(
        "Finch Field Researcher",
        "A field researcher gives Finches +5 initiative.",
        Hook.INITIATIVE,
        PRIORITY_ADD,
        (ref HookContext ctx) { if (ctx.kind == BirdKind.FINCH) ctx.initiative += 5; }
    );
}

// Hook.INITIATIVE: a tailwind gives the non-predatory flock priority over raptors.
Rule tailwind(int extra)
{
    return Rule(
        "Migration Analyst",
        "A migration specialist gives non-predatory birds +1 initiative.",
        Hook.INITIATIVE,
        PRIORITY_ADD,
        (ref HookContext ctx) { if (!isPredator(ctx.kind)) ctx.initiative += extra; }
    );
}

// Hook.EGGS: birds that come home with food lay extra eggs.
Rule goldenNest(int extra)
{
    return Rule(
        "Brood Charm",
        "A bird returning with food lays one additional egg.",
        Hook.EGGS,
        PRIORITY_ADD,
        (ref HookContext ctx) { if (ctx.eggs > 0) ctx.eggs += extra; }
    );
}

// Stable order: the debug panel refers to entries by index.
Rule[] exampleRules()
{
    return [bumperCrop(1), fishFry(), fullCrop(), dawnChorus(), tailwind(1), goldenNest(1)];
}

unittest
{
    // Additive rules run before multiplicative ones, no matter the add order.
    Rule[] list;
    insertRule(list, fishFry());
    insertRule(list, bumperCrop(1));
    assert(list[0].name == "Forager's Compass");

    HookContext ctx;
    ctx.foodType = FoodType.FISH;
    ctx.points = foodPoints(FoodType.FISH);   // 3
    runHook(list, Hook.FOOD_POINTS, ctx);
    assert(ctx.points == 8);                  // (3 + 1) * 2

    // Rules only react to their own hook.
    HookContext other;
    other.bonus = 0;
    runHook(list, Hook.BIRD_END, other);
    assert(other.bonus == 0);
}
