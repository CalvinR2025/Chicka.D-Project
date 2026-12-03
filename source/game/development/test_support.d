module test_support;

// Helpers shared by unit tests; compiled only for `dub test`.

version (unittest)
{
    import birds : BirdKind;
    import food : FoodType, pushFood;
    import game_state;
    import placement;
    import rounds;

    void putFood(ref GameState state, int cell, FoodType type)
    {
        pushFood(state.stacks[cell], type);
    }

    // A fresh round that has skipped straight to placing birds.
    GameState freshBirdPhase()
    {
        GameState state;
        newGame(state, 1);
        foreach (ref stack; state.stacks)
            stack.count = 0;
        state.phase = Phase.PLACING;
        return state;
    }

    // Put a bird of the given kind into a nest, through the normal actions.
    void place(ref GameState state, int slot, BirdKind kind, int nest)
    {
        state.hand[slot] = kind;
        selectCard(state, slot);
        placeBird(state, nest);
    }
}
