# ChickaD game

Everything in this directory currently belongs to the ChickaD game rather than
to a reusable engine. See `../../docs/ARCHITECTURE.md` for the intended boundary
and the responsibilities of each subfolder.


## Movement and initiative

Every bird advances exactly one cell along its flight path per movement pass.
Species movement-speed differences have been removed. Initiative determines the
order in which birds act during each pass; rules and route modifiers can adjust
initiative without changing how far a bird moves.

# Predator birds

Hawks and Eagles are standard `BirdKind` cards. They enter the normal draw pile,
are placed in nests, and use the normal flight/feeding pipeline. A Hawk can catch
small birds for 8 points; an Eagle can catch any other eligible bird for 12. Predators
can catch only birds that have started flying, only by crossing the prey's exact
current tile, and only once per round. Adjacent tiles do not count.

A caught bird is removed from flight, immediately frees its nest slot, and does
not lay eggs. Its record remains in the round history so the catch can still be
shown in the event log.

Chickadees are immune to both Hawks and Eagles. Their Mobbing Call activates when
a predator approaches within two cells of any remaining cell on the Chickadee's
route, including the predator's next movement cell. The call removes that predator's
score for the round, redirects allied birds into adjacent formation cells, and keeps
the flock protected from Hawk and Eagle hunts for the rest of the round. The
formation follows the Chickadee as it moves. Birds that already returned to their
nests rejoin the formation without receiving a second score or egg payout. The
protection carries across player turns, and birds placed later in the same round
join the existing formation before they move. During the activation pass, birds
whose movement windows intersect the rally area can forage from the nearby 5x5
area and score double for that movement turn. Mobbed predators can still move and
forage, but cannot score or catch members of the protected flock.


# Current score baseline

Seed and Worm are worth 1 point; Insect, Berry and Flower Nectar are worth 2;
Fish and stolen Eggs are worth 3. A bird earns +1 for its preferred food. A
mixed-food chain adds +1 for the second distinct food type and +2 for the
third; repeating a food resets the chain. A completed route adds +2, and each
successive fed return adds +1 up to a +4 cap. The route no longer multiplies
the bird's entire score. Hawks score 8 per successful hunt and Eagles score 12.
These are initial balance targets for playtesting.
