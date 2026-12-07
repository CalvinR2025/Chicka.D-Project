// High-level bird behavior and ability policies.
// D discovers valid candidates, owns deterministic RNG, and mutates game state.
class BirdAbilityPolicy {
  // Bird species are identified by stable Wren content IDs, never enum ordinals.
  // FoodType IDs: SEED=0, INSECT=1, BERRY=2, FISH=3, FLOWER=4, WORM=5, EGG=6.
  // All species food bonuses live here; D supplies the picked food facts.
  static foodBonus(birdId, foodTypeId, previousRound) {
    if (birdId == "vulture" && previousRound) return 1 // Vulture scavenges stale food.

    if ((birdId == "sparrow" || birdId == "finch" || birdId == "chickadee") && foodTypeId == 0) return 1
    if ((birdId == "swallow" || birdId == "shrike" || birdId == "hawk") && foodTypeId == 1) return 1
    if ((birdId == "robin" || birdId == "raven") && foodTypeId == 2) return 1
    if ((birdId == "kingfisher" || birdId == "osprey" || birdId == "heron" || birdId == "eagle") && foodTypeId == 3) return 1
    if ((birdId == "wren" || birdId == "cuckoo" || birdId == "woodpecker" || birdId == "owl") &&
        (foodTypeId == 1 || foodTypeId == 5)) return 1
    if (birdId == "hummingbird" && foodTypeId == 4) return 1
    if (birdId == "crow" && foodTypeId == 6) return 1
    return 0
  }

  // Hunter abilities: HUNT_SMALL_BIRDS=2, HUNT_ANY_BIRD=3.
  // D classifies prey size and Mobbing Call immunity; Wren decides eligibility.
  static canHunt(hunterAbilityId, preyIsSmall, preyHasMobbingCall) {
    if (preyHasMobbingCall) return false
    if (hunterAbilityId == 2) return preyIsSmall
    if (hunterAbilityId == 3) return true
    return false
  }

  // D discovers the closest current/next predator route cell and supplies its
  // Chebyshev distance. Wren owns the Mobbing Call threat threshold/policy.
  static shouldTriggerChickadeeMobbing(predatorId, threatDistance, radius) {
    if (predatorId != "hawk" && predatorId != "eagle") return false
    if (threatDistance < 0 || radius < 0) return false
    return threatDistance <= radius
  }

  static shouldFindRavenTrinket(noFood, alreadyAttempted, eligibleTrinketCount, chanceRoll) {
    if (!noFood || alreadyAttempted || eligibleTrinketCount <= 0) return false
    if (chanceRoll < 0 || chanceRoll >= 100) return false
    return chanceRoll < 25
  }

  // Match the existing gameplay preference: nearest occupied nest, with a
  // board-size penalty for nests that have not laid eggs yet.
  static rankCrowNestCandidate(nestId, distance, eggCount, emptyNestPenalty) {
    if (nestId < 0 || distance < 0 || emptyNestPenalty < 0) return -1
    return distance + (eggCount <= 0 ? emptyNestPenalty : 0)
  }
}
