module food;

// Food types and stack operations.

import std.traits : EnumMembers;

enum FoodType { SEED, INSECT, BERRY, FISH, FLOWER, WORM, EGG }

immutable FoodType[] allFoodTypes = [EnumMembers!FoodType];
enum FOOD_TYPE_COUNT = [EnumMembers!FoodType].length;

string foodName(FoodType type)
{
    final switch (type)
    {
        case FoodType.SEED:   return "Seed";
        case FoodType.INSECT: return "Insect";
        case FoodType.BERRY:  return "Berry";
        case FoodType.FISH:   return "Fish";
        case FoodType.FLOWER: return "Flower Nectar";
        case FoodType.WORM:   return "Worm";
        case FoodType.EGG:    return "Egg";
    }
}

string foodPlural(FoodType type)
{
    final switch (type)
    {
        case FoodType.SEED:   return "seeds";
        case FoodType.INSECT: return "insects";
        case FoodType.BERRY:  return "berries";
        case FoodType.FISH:   return "fish";
        case FoodType.FLOWER: return "flower nectar";
        case FoodType.WORM:   return "worms";
        case FoodType.EGG:    return "eggs";
    }
}

// Base points before bird, trinket, and Birder bonuses.
int foodPoints(FoodType type)
{
    final switch (type)
    {
        case FoodType.SEED:   return 1;
        case FoodType.INSECT: return 2;
        case FoodType.BERRY:  return 2;
        case FoodType.FISH:   return 3;
        case FoodType.FLOWER: return 2;
        case FoodType.WORM:   return 1;
        case FoodType.EGG:    return 3;
    }
}

// Food on a tile. The last item is on top and is reached first.
enum MAX_STACK = 12;

struct FoodStack
{
    FoodType[MAX_STACK] items;
    bool[MAX_STACK] previousRound;
    int count;
}

bool pushFood(ref FoodStack stack, FoodType type, bool leftover = false)
{
    if (stack.count >= MAX_STACK)
        return false;

    stack.items[stack.count] = type;
    stack.previousRound[stack.count] = leftover;
    stack.count++;
    return true;
}

FoodType removeFoodAt(ref FoodStack stack, int index)
{
    FoodType type = stack.items[index];

    for (int i = index; i + 1 < stack.count; i++)
    {
        stack.items[i] = stack.items[i + 1];
        stack.previousRound[i] = stack.previousRound[i + 1];
    }

    stack.count--;
    stack.previousRound[stack.count] = false;
    return type;
}

// Remove a resource from every position in a stack while preserving order and
// the previous-round marker. Used when old board data is carried into a round.
void removeFoodType(ref FoodStack stack, FoodType type)
{
    FoodStack kept;
    foreach (i; 0 .. stack.count)
    {
        if (stack.items[i] == type)
            continue;

        pushFood(kept, stack.items[i], stack.previousRound[i]);
    }
    stack = kept;
}

void markFoodAsPreviousRound(ref FoodStack stack)
{
    foreach (i; 0 .. stack.count)
        stack.previousRound[i] = true;
}

unittest
{
    FoodStack pile;
    foreach (i; 0 .. MAX_STACK)
        assert(pushFood(pile, FoodType.SEED));

    assert(!pushFood(pile, FoodType.FISH));
    assert(pile.count == MAX_STACK);

    FoodStack small;
    pushFood(small, FoodType.SEED);
    pushFood(small, FoodType.BERRY, true);
    pushFood(small, FoodType.FISH);

    assert(removeFoodAt(small, 1) == FoodType.BERRY);
    assert(small.count == 2);
    assert(small.items[0] == FoodType.SEED);
    assert(small.items[1] == FoodType.FISH);
    assert(!small.previousRound[0] && !small.previousRound[1]);

    FoodStack oldPile;
    pushFood(oldPile, FoodType.WORM);
    markFoodAsPreviousRound(oldPile);
    assert(oldPile.previousRound[0]);
}

unittest
{
    FoodStack stack;
    pushFood(stack, FoodType.SEED);
    pushFood(stack, FoodType.EGG, true);
    pushFood(stack, FoodType.BERRY);
    removeFoodType(stack, FoodType.EGG);
    assert(stack.count == 2);
    assert(stack.items[0] == FoodType.SEED && !stack.previousRound[0]);
    assert(stack.items[1] == FoodType.BERRY && !stack.previousRound[1]);
}

unittest
{
    // Rebalanced baseline values before species, collectible, and route bonuses.
    assert(foodPoints(FoodType.SEED) == 1);
    assert(foodPoints(FoodType.WORM) == 1);
    assert(foodPoints(FoodType.INSECT) == 2);
    assert(foodPoints(FoodType.BERRY) == 2);
    assert(foodPoints(FoodType.FLOWER) == 2);
    assert(foodPoints(FoodType.FISH) == 3);
    assert(foodPoints(FoodType.EGG) == 3);
}
