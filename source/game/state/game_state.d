module game_state;

// Game constants, enums, and state types. Gameplay changes live in game_logic.d.

import birds;
import food;
import feeders;
import rules;
import shop_item;

enum GRID_SIZE = 9;
enum GRID_CELLS = GRID_SIZE * GRID_SIZE;
enum NEST_COUNT = GRID_SIZE * 4;       // 9 per side

enum HAND_SIZE = 6;
enum FEEDER_COUNT = 4;                 // feeders the player may place each player turn
enum PLAYER_TURNS_PER_ROUND = 3;       // placing and flying turns before the round ends
enum EGGS_PER_FOOD = 1;                // eggs laid per food item carried home

enum Phase { PLACING, RESOLVING, RESULTS, SHOP }

// Nest indices run clockwise from the top-left.
enum NestSide { TOP, RIGHT, BOTTOM, LEFT }

struct PlacedBird
{
    BirdKind kind;
    int nest;
    int handSlot;      // which hand card this came from (-1 once it is locked)
    bool locked;       // placed in an earlier player turn: stays until the round ends
    int[] path;        // grid cell indices the bird will fly over, in order

    int progress;      // how many path cells it has entered so far
    bool started;      // has taken its first turn
    bool finished;     // reached the end of its path and returned to its nest
    int room;          // food items it can still pick up

    int foodEaten;
    int eggsStolen;       // Crow-only nest raids; these do not create new shop currency.
    int pointsEarned;
    int eggsLaid;
    FoodType lastFood;
    bool hasLastFood;
    int foodChain;
    bool eaten;
    bool hasHunted;           // predator's one hunt per round
    bool scoreSuppressed;    // Chickadee mobbing removes this bird's score for the round
    bool mobbingProtected;   // protected from Hawk/Eagle hunts after a flock call
    bool mobbingRecalled;    // previously returned bird temporarily rejoins the flock
    bool ravenRewardAttempted; // Prevents duplicate reward rolls during one flight
    int roundPointsEarned;   // removed if this bird is mobbed later
}

// A predator threat detected by a Chickadee; its rally point is used for this pass's foraging window.
struct MobbingZone
{
    int chickadeeBird; // index into GameState.placed
    int predatorBird;  // index into GameState.placed
    int cell;          // Chickadee rally point
}

// Things that happened during resolution. The UI turns these into a log.
enum EventKind
{
    ATE, HUNGRY, BONUS, ROUND_BONUS, MOVED, EGGS_LAID,
    MOBBING, PREDATOR_EATEN, STREAK_BONUS, ROUTE_BONUS,
    TRINKET_FOUND, BIRDER_BONUS
}

struct GameEvent
{
    EventKind kind;
    int bird;          // index into GameState.placed, or -1
    int cell;
    FoodType foodType;
    int points;        // points, cells moved, or eggs laid, depending on kind
    int sourceBird = -1; // hunter or mobbed predator index
    string detail = "";  // optional item or effect description for the log
}

// Everything that carries from one round to the next.
enum ROUTES_PER_MAP = 2;
enum SEASONS_PER_RUN = 4;
enum ROUNDS_PER_SEASON = 4;
enum SEASON_REWARD_CHOICES = 3;

enum ModifierDuration { NEXT_ROUND, MULTI_ROUND, REST_OF_RUN }
enum CampaignScreen { NONE, ROUTE_MAP, BOSS_CHALLENGE, SEASON_REWARD, FAILURE, COMPLETE }
enum RewardKind { PERMANENT_UPGRADE, SEASONAL_BONUS, RESOURCE, FLOCK_EXPANSION }

struct RewardOption
{
    string id;
    string name;
    string category;
    string description;
    RewardKind kind;
    int amount;
    int duration;
    BirdKind bird;
}

struct ActiveRouteModifier
{
    string id;
    ModifierDuration duration;
    int roundsRemaining; // used by MULTI_ROUND; ignored by other durations
}

struct CampaignProgress
{
    int season = 1;
    int roundInSeason = 1;
    bool seasonRetryUsed;
    bool seasonRewardPending;
    bool campaignComplete;
    bool routeChoicePending;
    bool seasonRewardChoicePending;
    bool shopSeventhUnlocked; // persists until a new run
    bool afterBossShop;
    bool rewardChoicesReady;
    CampaignScreen screen = CampaignScreen.NONE;
    uint runSeed;
    int previousRoundScore;
    int hawthorneBirdsEaten; // score multiplier stacks while Hawthorne is owned
    string activeBossChallengeId;
    RewardOption[SEASON_REWARD_CHOICES] rewardChoices;
    string[] ownedTrinketIds;
    string[] ownedBirderIds;
    ActiveRouteModifier[] routeModifiers;
}

struct Run
{
    int round = 1;
    int eggs;                    // currency
    int extraFeeders;            // bought in the shop
    BirdKind[] bonusBirds;       // extra cards bought in the shop, added to the deck
    bool[FEEDER_KIND_COUNT] unlockedFeeders; // starter feeders are enabled; others come from the shop
    FoodStack[GRID_CELLS] previousFood; // carried food becomes stale for the Vulture next round
    CampaignProgress campaign;
}

struct GameState
{
    Phase phase = Phase.PLACING;

    // The board persists across player turns and resets between rounds.
    int playerTurn = 1;
    int turnStartScore;                   // score and eggs when this player turn began
    int turnStartEggs;

    // Board. Cells are indexed row * GRID_SIZE + col.
    Feeder[] feeders;
    FeederKind selectedFeeder = FeederKind.BIRD_FEEDER;   // the kind placed by the next click
    FoodStack[GRID_CELLS] stacks;         // food piled on each tile
    bool[GRID_CELLS] visited;             // flown over by a bird this round

    // Hand
    BirdKind[HAND_SIZE] hand;
    bool[HAND_SIZE] handUsed;
    int selectedCard = -1;                // -1 = none selected

    // Nests: -1 = empty, otherwise an index into `placed`.
    int[NEST_COUNT] nestBird = -1;
    int[NEST_COUNT] nestEggs; // eggs laid at each nest this round; Crows can raid them.
    PlacedBird[] placed;

    // Resolution
    int[] turnOrder;                      // indices into `placed`, in turn order
    int turnIndex;                        // next position in turnOrder
    int pass = 1;                         // how many times everyone has gone
    MobbingZone[] mobbingZones;          // active only for the current flight pass
    int mobbingChickadee = -1;          // flock-call owner, active for the rest of the round
    int mobbingCenter = -1;             // last rally point; refreshed when the Chickadee flies
    int returnStreak;

    // The run, and the shop that sits between rounds.
    Run run;
    ShopItem[SHOP_SLOTS] offers;
    int shopRerolls;

    // Modifiers. These last for the whole run.
    Rule[] activeRules;

    GameEvent[] events;
    int score;                            // this round, all player turns so far
    int eggsEarned;                       // this round, all player turns so far

    uint seed;                            // the seed this round was dealt from
    uint dispersals;                      // how many times food has been scattered
}
