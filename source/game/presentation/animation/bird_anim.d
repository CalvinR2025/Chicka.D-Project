module bird_anim;

// Smooths bird movement between logic updates. Animation state is stored per nest.
// `along` tracks the route position; `home` tracks the return flight (0 to 1).

import game_logic;

struct BirdAnim
{
    float along = -1.0f;
    float home = 0.0f;
}

private enum float CELLS_PER_SECOND = 7.0f;
private enum float RETURN_PER_SECOND = 2.0f;

private BirdAnim[NEST_COUNT] anims;

// Where the logic says the bird is, in the same units as BirdAnim.along.
private float targetAlong(ref const(PlacedBird) bird)
{
    if (!bird.started)
        return -1.0f;

    return cast(float) (bird.progress - 1);
}

private void snapOne(ref BirdAnim anim, ref const(PlacedBird) bird)
{
    anim.along = targetAlong(bird);
    anim.home = bird.finished ? 1.0f : 0.0f;
}

// Call once per frame with the time since the last frame.
void updateBirdAnimations(ref const(GameState) state, float dt)
{
    foreach (nest; 0 .. NEST_COUNT)
    {
        int index = state.nestBird[nest];

        // An empty nest has nothing to animate.
        if (index < 0)
        {
            anims[nest] = BirdAnim.init;
            continue;
        }

        const PlacedBird bird = state.placed[index];
        BirdAnim* anim = &anims[nest];
        float target = targetAlong(bird);

        if (anim.along < target)
        {
            anim.along += CELLS_PER_SECOND * dt;
            if (anim.along > target)
                anim.along = target;
        }
        else if (anim.along > target)
        {
            anim.along = target;       // a new flight is starting from the nest
        }

        if (bird.finished)
        {
            // Once it has reached the end of its path it flies home.
            if (anim.along >= target)
            {
                anim.home += RETURN_PER_SECOND * dt;
                if (anim.home > 1.0f)
                    anim.home = 1.0f;
            }
        }
        else
        {
            anim.home = 0.0f;
        }
    }
}

// The animation state of the bird in this nest.
BirdAnim animOf(int nest)
{
    if (nest < 0 || nest >= NEST_COUNT)
        return BirdAnim.init;

    return anims[nest];
}

// True while any bird token is still moving.
bool anyBirdAnimating(ref const(GameState) state)
{
    foreach (bird; state.placed)
    {
        // Eaten birds no longer own a nest; another bird may now use it.
        if (bird.eaten || bird.nest < 0 || bird.nest >= NEST_COUNT)
            continue;

        const BirdAnim anim = anims[bird.nest];

        if (anim.along < targetAlong(bird) - 0.001f)
            return true;

        if (bird.finished && anim.home < 1.0f)
            return true;
    }
    return false;
}

// Jump every token straight to its final position (used by "skip").
void snapBirdAnimations(ref const(GameState) state)
{
    foreach (bird; state.placed)
    {
        if (bird.eaten || bird.nest < 0 || bird.nest >= NEST_COUNT)
            continue;
        snapOne(anims[bird.nest], bird);
    }
}
