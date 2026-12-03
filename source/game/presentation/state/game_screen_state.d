module game_screen_state;

// Per-screen UI state; app.d owns and updates one instance.

import food : FoodType;

struct GameScreenState
{
    // Debug panel (toggle from the pause menu)
    bool debugOpen = false;
    bool pauseOpen = false;
    bool showCellNumbers = false;
    bool brushOn = false;                 // food brush: click adds food, right click removes
    FoodType brushType = FoodType.SEED;

    // The flock (all the birds you own) view
    bool flockOpen = false;

    // Flight playback
    bool autoPlay = false;
    float autoTimer = 0.0f;               // time since the last automatic step

    // The bird under the mouse (a turn-order row or a token), -1 = none.
    // Rebuilt every frame.
    int hoveredBird = -1;

    // Number of turn-order rows scrolled past in the middle panel.
    int turnOrderScroll = 0;
}
