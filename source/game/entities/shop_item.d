module shop_item;

// Shop item definitions. Offer state and transactions live in shop.d.

import birds : BirdKind;

enum SHOP_SLOTS = 8;
enum STANDARD_SHOP_SLOTS = 6;
enum SEVENTH_SHOP_SLOT = 6;
enum COLLECTIBLE_SHOP_SLOT = 7;

enum ShopItemKind
{
    BIRD,
    FEEDER,         // additional general feeder placement
    FEEDER_UNLOCK,  // unlock a specific feeder type
    TRINKET,
    BIRDER
}

struct ShopItem
{
    ShopItemKind kind;
    string name;
    string description;
    int cost;
    int ruleIndex;         // FeederKind for FEEDER_UNLOCK
    BirdKind bird;
    bool sold;
    string uniqueId;
    bool allowsDuplicate;
    bool unlocked = true;
}
