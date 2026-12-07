// Bird target-selection policy. D supplies candidates in route order and
// stack-top order; equal ranks therefore retain the first candidate.
class BirdBehaviorPolicy {
  static scoreCandidate(behaviorId, dietTypeId, foodTypeId,
                        previousRound, tileVisited, pileCount, foodBasePoints) {
    // Behavior IDs: FIRST=0, BEST=1, ONLY_TYPE=2, LEFTOVERS=3, PILE=4, SCAVENGE=5
    // Food IDs: FLOWER=4, EGG=6. Eggs are also filtered by D as a world invariant.
    if (foodTypeId == 4 && dietTypeId != 4) return -1

    if (behaviorId == 0) return 1000000
    if (behaviorId == 1) return foodBasePoints
    if (behaviorId == 2) {
      return foodTypeId == dietTypeId ? 1000000 : -1
    }
    if (behaviorId == 3) {
      return tileVisited ? 1000000 : -1
    }
    if (behaviorId == 4) return pileCount
    if (behaviorId == 5) {
      return (previousRound ? 1000 : 0) + foodBasePoints
    }

    return -1
  }
}
