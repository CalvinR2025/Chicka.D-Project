module feeders;

// Feeders scatter their own food profile across a limited area.

import std.traits : EnumMembers;
import food;

enum FeederKind
{
    BIRD_FEEDER,
    FISH_POND,
    HUMMINGBIRD_FEEDER,
    BUG_CATCHER,
    BERRY_BUSH,
    DENSE_FEEDER
}

immutable FeederKind[] allFeederKinds = [EnumMembers!FeederKind];
enum FEEDER_KIND_COUNT = [EnumMembers!FeederKind].length;

struct FeederSpec
{
    string name;
    int radius;
    int drops;
    int perRound;                   // 0 = no per-kind cap
    int[FOOD_TYPE_COUNT] weights;   // chance of each FoodType, in enum order
}

//                                      radius drops cap   seed insect berry fish flower worm egg
immutable FeederSpec[FEEDER_KIND_COUNT] feederSpecs = [
    FeederSpec("Bird Feeder",          2,     4,    0, [3,   3,     2,    2,   0,     1,    0]),
    FeederSpec("Fish Pond",            3,     3,    1, [0,   1,     0,    6,   0,     0,    0]),
    FeederSpec("Hummingbird Feeder",   2,     5,    2, [0,   0,     0,    0,   8,     0,    0]),
    FeederSpec("Bug Catcher",          2,     5,    2, [0,   6,     0,    0,   0,     4,    0]),
    FeederSpec("Berry Bush",           2,     4,    2, [1,   0,     7,    0,   0,     0,    0]),
    FeederSpec("Dense Feeder",         1,     8,    1, [6,   3,     3,    2,   0,     2,    0])
];

struct Feeder
{
    FeederKind kind;
    int cell;
}
