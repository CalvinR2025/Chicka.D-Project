module birds;

// Bird data and flight-pattern calculations for the 9x9 board.

import std.traits : EnumMembers;
import food;

enum Heading
{
    NORTH, NORTH_EAST, EAST, SOUTH_EAST,
    SOUTH, SOUTH_WEST, WEST, NORTH_WEST
}

enum Turn
{
    STRAIGHT,
    LEFT,
    RIGHT,
    BEAR_LEFT,
    BEAR_RIGHT
}

struct GridPos
{
    int row;
    int col;
}

enum BirdKind
{
    SPARROW, SWALLOW, ROBIN, FINCH, KINGFISHER, WREN,
    CHICKADEE, SHRIKE, CUCKOO, OSPREY,
    HUMMINGBIRD, CROW, WOODPECKER, HERON, OWL, HAWK, EAGLE,
    RAVEN, VULTURE
}

immutable BirdKind[] allBirdKinds = [EnumMembers!BirdKind];
enum BIRD_KIND_COUNT = [EnumMembers!BirdKind].length;

enum Behavior
{
    FIRST,
    BEST,
    ONLY_TYPE,
    LEFTOVERS,
    PILE,
    SCAVENGE
}

enum BirdAbility
{
    NONE,
    MOBBING_CALL,
    HUNT_SMALL_BIRDS,
    HUNT_ANY_BIRD,
    NEST_RAIDER,
    RAVEN_TRINKET,
    VULTURE_SCAVENGE
}

struct BirdCard
{
    string name;
    string patternName;
    immutable(Turn)[] turns;
    int initiative;
    int capacity;
    Behavior behavior;
    FoodType diet;
    BirdAbility ability;
}

private enum S = Turn.STRAIGHT;
private enum L = Turn.LEFT;
private enum R = Turn.RIGHT;
private enum BL = Turn.BEAR_LEFT;
private enum BR = Turn.BEAR_RIGHT;

// Flight routes use multiple turns across the 9x9 board. Every bird moves one
// cell per pass; path length and initiative distinguish flight styles.
immutable BirdCard[BIRD_KIND_COUNT] birdCards = [
    //       name           pattern              turns                        init cap behavior             diet              ability
    BirdCard("Sparrow",     "Hopping search",   [S, BR, S, BL, S],            7,   2, Behavior.FIRST,      FoodType.SEED,   BirdAbility.NONE),
    BirdCard("Swallow",     "Swooping zigzag",  [BR, S, BR, S, BR, S, BR],    9,   2, Behavior.ONLY_TYPE,  FoodType.INSECT, BirdAbility.NONE),
    BirdCard("Robin",       "Ground sweep",     [S, BL, S, BR, S, S],         6,   3, Behavior.BEST,       FoodType.BERRY,   BirdAbility.NONE),
    BirdCard("Finch",       "Seed sweep",       [S, S, BL, S, S, BR],         8,   2, Behavior.ONLY_TYPE,  FoodType.SEED,   BirdAbility.NONE),
    BirdCard("Kingfisher",  "Diving run",       [S, S, S, S, S, S, S],       8,   2, Behavior.ONLY_TYPE,  FoodType.FISH,   BirdAbility.NONE),
    BirdCard("Wren",        "Thicket weave",    [L, S, R, S, L, S],           8,   2, Behavior.ONLY_TYPE,  FoodType.INSECT, BirdAbility.NONE),
    BirdCard("Chickadee",   "Mobbing loop",     [S, BR, S, BL, S],            10,  1, Behavior.FIRST,      FoodType.SEED,   BirdAbility.MOBBING_CALL),
    BirdCard("Shrike",      "Perch and dart",   [S, S, R, S, L, S],           7,   2, Behavior.BEST,       FoodType.INSECT, BirdAbility.NONE),
    BirdCard("Cuckoo",      "Sidelong route",   [S, L, S, R, S, L, S],        5,   3, Behavior.LEFTOVERS,  FoodType.SEED,   BirdAbility.NONE),
    BirdCard("Osprey",      "Thermal glide",    [S, S, S, BR, S, S, S, S],    6,   2, Behavior.ONLY_TYPE,  FoodType.FISH,   BirdAbility.NONE),
    BirdCard("Hummingbird", "Flower dart",      [BL, S, BR, S, BL, S, BR],    9,   2, Behavior.ONLY_TYPE,  FoodType.FLOWER, BirdAbility.NONE),
    BirdCard("Crow",        "Nest raider",      [S, BR, S, BL, S, BR, S],    5,   2, Behavior.ONLY_TYPE,  FoodType.EGG,    BirdAbility.NEST_RAIDER),
    BirdCard("Woodpecker",  "Trunk spiral",     [S, BR, S, BR, S, BL],        7,   2, Behavior.ONLY_TYPE,  FoodType.INSECT, BirdAbility.NONE),
    BirdCard("Heron",       "Shallow-water stalk", [S, S, S, BL, S, S, S],   4,   3, Behavior.ONLY_TYPE,  FoodType.FISH,   BirdAbility.NONE),
    BirdCard("Owl",         "Silent arc",       [S, S, BR, S, BR, S, S],     5,   3, Behavior.PILE,       FoodType.WORM,   BirdAbility.NONE),
    BirdCard("Hawk",        "Raptor dive",      [S, S, S, BR, S, S, BR],     8,   1, Behavior.BEST,       FoodType.INSECT, BirdAbility.HUNT_SMALL_BIRDS),
    BirdCard("Eagle",       "High thermal",     [S, S, S, S, BR, S, S, S],  6,   1, Behavior.BEST,       FoodType.FISH,   BirdAbility.HUNT_ANY_BIRD),
    BirdCard("Raven",       "Clever sweep",     [S, BR, S, BL, S, BR, S],     7,   2, Behavior.BEST,       FoodType.BERRY,   BirdAbility.RAVEN_TRINKET),
    BirdCard("Vulture",     "Wide scavenger arc", [S, S, BR, S, S, BL, S],   4,   3, Behavior.SCAVENGE,   FoodType.SEED,   BirdAbility.VULTURE_SCAVENGE)
];

string behaviorText(ref const(BirdCard) card, BirdKind kind)
{
    if (kind == BirdKind.CROW)
        return "Raids occupied nests · +1 bonus per egg";

    string text;
    final switch (card.behavior)
    {
        case Behavior.FIRST:     text = "Takes first food"; break;
        case Behavior.BEST:      text = "Takes highest-value food"; break;
        case Behavior.ONLY_TYPE: text = "Only eats " ~ foodPlural(card.diet); break;
        case Behavior.LEFTOVERS: text = "Feeds where flock has been"; break;
        case Behavior.PILE:      text = "Targets largest food piles"; break;
        case Behavior.SCAVENGE:  text = "Prefers previous-round leftovers"; break;
    }

    string bonus;
    final switch (kind)
    {
        case BirdKind.SPARROW:
        case BirdKind.FINCH:
        case BirdKind.CHICKADEE: bonus = "+1 seed"; break;
        case BirdKind.SWALLOW:
        case BirdKind.SHRIKE:
        case BirdKind.HAWK: bonus = "+1 insect"; break;
        case BirdKind.ROBIN: bonus = "+1 berry"; break;
        case BirdKind.KINGFISHER:
        case BirdKind.OSPREY:
        case BirdKind.HERON:
        case BirdKind.EAGLE: bonus = "+1 fish"; break;
        case BirdKind.WREN:
        case BirdKind.CUCKOO:
        case BirdKind.WOODPECKER:
        case BirdKind.OWL: bonus = "+1 insect/worm"; break;
        case BirdKind.HUMMINGBIRD: bonus = "+1 nectar"; break;
        case BirdKind.CROW: bonus = "+1 per egg"; break;
        case BirdKind.RAVEN: bonus = "+1 berry"; break;
        case BirdKind.VULTURE: bonus = "+1 stale food"; break;
    }
    return text ~ " · " ~ bonus;
}

string abilityText(ref const(BirdCard) card)
{
    final switch (card.ability)
    {
        case BirdAbility.NONE:              return "";
        case BirdAbility.MOBBING_CALL:      return "MOBBING CALL";
        case BirdAbility.HUNT_SMALL_BIRDS:  return "HUNTS SMALL BIRDS";
        case BirdAbility.HUNT_ANY_BIRD:     return "HUNTS ANY BIRD";
        case BirdAbility.NEST_RAIDER:       return "NEST RAIDER";
        case BirdAbility.RAVEN_TRINKET:     return "CLEVER SCAVENGER";
        case BirdAbility.VULTURE_SCAVENGE:  return "SCAVENGER";
    }
}

string abilityDescription(ref const(BirdCard) card)
{
    final switch (card.ability)
    {
        case BirdAbility.NONE:              return "";
        case BirdAbility.MOBBING_CALL:      return "Immune to raptors. Nearby birds swarm to defend.";
        case BirdAbility.HUNT_SMALL_BIRDS:  return "Catches small birds in flight by crossing their tile. Once per round.";
        case BirdAbility.HUNT_ANY_BIRD:     return "Catches any bird in flight by crossing its tile. Once per round.";
        case BirdAbility.NEST_RAIDER:       return "Steals eggs from another bird's nest when its route crosses that nest's edge tile.";
        case BirdAbility.RAVEN_TRINKET:     return "If it returns without food, has a 25% chance to find an unowned Trinket.";
        case BirdAbility.VULTURE_SCAVENGE:  return "Gains bonus points when feeding on food left from an earlier round.";
    }
}

// Small species bonuses reward each bird for characteristic food.
// The Hummingbird and Crow receive a larger bonus because their food types
// are specialized; Vulture has a separate stale-food bonus in resolution.d.
int specialtyFoodBonus(BirdKind kind, FoodType type)
{
    final switch (kind)
    {
        case BirdKind.SPARROW:
        case BirdKind.FINCH:
        case BirdKind.CHICKADEE:
            return type == FoodType.SEED ? 1 : 0;
        case BirdKind.SWALLOW:
        case BirdKind.SHRIKE:
        case BirdKind.HAWK:
            return type == FoodType.INSECT ? 1 : 0;
        case BirdKind.ROBIN:
        case BirdKind.RAVEN:
            return type == FoodType.BERRY ? 1 : 0;
        case BirdKind.KINGFISHER:
        case BirdKind.OSPREY:
        case BirdKind.HERON:
        case BirdKind.EAGLE:
            return type == FoodType.FISH ? 1 : 0;
        case BirdKind.WREN:
        case BirdKind.CUCKOO:
        case BirdKind.WOODPECKER:
        case BirdKind.OWL:
            return type == FoodType.INSECT || type == FoodType.WORM ? 1 : 0;
        case BirdKind.HUMMINGBIRD:
            return type == FoodType.FLOWER ? 1 : 0;
        case BirdKind.CROW:
            return type == FoodType.EGG ? 1 : 0;
        case BirdKind.VULTURE:
            return 0;
    }
}

bool isPredator(BirdKind kind)
{
    return kind == BirdKind.HAWK || kind == BirdKind.EAGLE;
}

bool canHunt(BirdKind hunter, BirdKind prey)
{
    if (birdCards[prey].ability == BirdAbility.MOBBING_CALL)
        return false;

    final switch (birdCards[hunter].ability)
    {
        case BirdAbility.NONE:
        case BirdAbility.MOBBING_CALL:
        case BirdAbility.NEST_RAIDER:
        case BirdAbility.RAVEN_TRINKET:
        case BirdAbility.VULTURE_SCAVENGE:
            return false;
        case BirdAbility.HUNT_SMALL_BIRDS:
            return isSmallBird(prey);
        case BirdAbility.HUNT_ANY_BIRD:
            return true;
    }
}

int predatorScore(BirdKind kind)
{
    switch (kind)
    {
        case BirdKind.HAWK:  return 8;
        case BirdKind.EAGLE: return 12;
        default:             return 0;
    }
}

bool isRareBird(BirdKind kind)
{
    switch (kind)
    {
        case BirdKind.KINGFISHER:
        case BirdKind.OSPREY:
        case BirdKind.HUMMINGBIRD:
        case BirdKind.RAVEN:
        case BirdKind.VULTURE:
        case BirdKind.EAGLE:
            return true;
        default:
            return false;
    }
}

private immutable int[8] ROW_STEP = [-1, -1, 0, 1, 1, 1, 0, -1];
private immutable int[8] COL_STEP = [0, 1, 1, 1, 0, -1, -1, -1];

Heading turned(Heading heading, Turn turn)
{
    int offset = 0;
    final switch (turn)
    {
        case Turn.STRAIGHT:   offset = 0; break;
        case Turn.BEAR_RIGHT: offset = 1; break;
        case Turn.RIGHT:      offset = 2; break;
        case Turn.LEFT:       offset = 6; break;
        case Turn.BEAR_LEFT:  offset = 7; break;
    }
    return cast(Heading) ((cast(int) heading + offset) % 8);
}

GridPos moved(GridPos pos, Heading heading)
{
    int h = cast(int) heading;
    return GridPos(pos.row + ROW_STEP[h], pos.col + COL_STEP[h]);
}

Turn mirrored(Turn turn)
{
    final switch (turn)
    {
        case Turn.STRAIGHT:   return Turn.STRAIGHT;
        case Turn.LEFT:       return Turn.RIGHT;
        case Turn.RIGHT:      return Turn.LEFT;
        case Turn.BEAR_LEFT:  return Turn.BEAR_RIGHT;
        case Turn.BEAR_RIGHT: return Turn.BEAR_LEFT;
    }
}

GridPos[] walkPath(BirdKind kind, GridPos start, Heading heading, bool mirror = false)
{
    GridPos[] cells = [start];
    GridPos pos = start;
    foreach (turn; birdCards[kind].turns)
    {
        Turn step = mirror ? mirrored(turn) : turn;
        heading = turned(heading, step);
        pos = moved(pos, heading);
        cells ~= pos;
    }
    return cells;
}

GridPos[] relativePath(BirdKind kind)
{
    return walkPath(kind, GridPos(0, 0), Heading.SOUTH);
}

bool isSmallBird(BirdKind kind)
{
    final switch (kind)
    {
        case BirdKind.SPARROW:
        case BirdKind.SWALLOW:
        case BirdKind.FINCH:
        case BirdKind.WREN:
        case BirdKind.CHICKADEE:
        case BirdKind.HUMMINGBIRD:
        case BirdKind.SHRIKE:
        case BirdKind.WOODPECKER:
            return true;

        case BirdKind.ROBIN:
        case BirdKind.KINGFISHER:
        case BirdKind.CUCKOO:
        case BirdKind.OSPREY:
        case BirdKind.CROW:
        case BirdKind.HERON:
        case BirdKind.OWL:
        case BirdKind.HAWK:
        case BirdKind.EAGLE:
        case BirdKind.RAVEN:
        case BirdKind.VULTURE:
            return false;
    }
}

unittest
{
    assert(birdCards[BirdKind.CHICKADEE].ability == BirdAbility.MOBBING_CALL);
    assert(birdCards[BirdKind.RAVEN].ability == BirdAbility.RAVEN_TRINKET);
    assert(birdCards[BirdKind.VULTURE].ability == BirdAbility.VULTURE_SCAVENGE);
    assert(isPredator(BirdKind.HAWK) && isPredator(BirdKind.EAGLE));
    assert(!canHunt(BirdKind.HAWK, BirdKind.CHICKADEE));
    assert(!canHunt(BirdKind.EAGLE, BirdKind.CHICKADEE));
    assert(!canHunt(BirdKind.HAWK, BirdKind.CROW));
    assert(canHunt(BirdKind.HAWK, BirdKind.SPARROW));
    assert(canHunt(BirdKind.EAGLE, BirdKind.CROW));
    assert(predatorScore(BirdKind.HAWK) == 8);
    assert(predatorScore(BirdKind.EAGLE) == 12);
    assert(isRareBird(BirdKind.RAVEN) && !isRareBird(BirdKind.ROBIN));
}

unittest
{
    // Initiative creates a useful tempo spread; slower route specialists carry more.
    assert(birdCards[BirdKind.CHICKADEE].initiative == 10);
    assert(birdCards[BirdKind.SWALLOW].initiative > birdCards[BirdKind.CUCKOO].initiative);
    assert(birdCards[BirdKind.ROBIN].capacity == 3);
    assert(birdCards[BirdKind.CUCKOO].capacity == 3);
    assert(birdCards[BirdKind.HAWK].capacity == 1 && birdCards[BirdKind.EAGLE].capacity == 1);
}

unittest
{
    // Every species has a food specialty; Vulture's separate bonus is based on stale food.
    assert(specialtyFoodBonus(BirdKind.SPARROW, FoodType.SEED) == 1);
    assert(specialtyFoodBonus(BirdKind.SWALLOW, FoodType.INSECT) == 1);
    assert(specialtyFoodBonus(BirdKind.ROBIN, FoodType.BERRY) == 1);
    assert(specialtyFoodBonus(BirdKind.FINCH, FoodType.SEED) == 1);
    assert(specialtyFoodBonus(BirdKind.KINGFISHER, FoodType.FISH) == 1);
    assert(specialtyFoodBonus(BirdKind.WREN, FoodType.WORM) == 1);
    assert(specialtyFoodBonus(BirdKind.CHICKADEE, FoodType.SEED) == 1);
    assert(specialtyFoodBonus(BirdKind.SHRIKE, FoodType.INSECT) == 1);
    assert(specialtyFoodBonus(BirdKind.CUCKOO, FoodType.WORM) == 1);
    assert(specialtyFoodBonus(BirdKind.OSPREY, FoodType.FISH) == 1);
    assert(specialtyFoodBonus(BirdKind.HUMMINGBIRD, FoodType.FLOWER) == 1);
    assert(specialtyFoodBonus(BirdKind.CROW, FoodType.EGG) == 1);
    assert(specialtyFoodBonus(BirdKind.WOODPECKER, FoodType.INSECT) == 1);
    assert(specialtyFoodBonus(BirdKind.HERON, FoodType.FISH) == 1);
    assert(specialtyFoodBonus(BirdKind.OWL, FoodType.WORM) == 1);
    assert(specialtyFoodBonus(BirdKind.HAWK, FoodType.INSECT) == 1);
    assert(specialtyFoodBonus(BirdKind.EAGLE, FoodType.FISH) == 1);
    assert(specialtyFoodBonus(BirdKind.RAVEN, FoodType.BERRY) == 1);
    assert(specialtyFoodBonus(BirdKind.VULTURE, FoodType.SEED) == 0);
}
