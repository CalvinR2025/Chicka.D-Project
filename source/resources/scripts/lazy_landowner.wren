// ChickaD's round-reset policy.
// Host event: before_round_reset
// Facts: ownsLazyLandowner, uncollectedFoodCount, round
// Return: "preserve_stale" or "clear"
//
// D remains authoritative for GameState and applies only validated commands.

class LazyLandownerPolicy {
  static beforeRoundReset(ownsLazyLandowner, uncollectedFoodCount, round) {
    if (ownsLazyLandowner && uncollectedFoodCount > 0) {
      return "preserve_stale"
    }
    return "clear"
  }
}
