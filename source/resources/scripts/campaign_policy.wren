// Campaign challenge evaluation. D supplies copied result facts; this policy
// decides whether the selected challenge was satisfied.
class CampaignChallengePolicy {
  static isWon(policyId, roundComplete, score, previousScore) {
    if (!roundComplete) return false
    if (policyId == "complete_round") return true
    if (policyId == "beat_previous_score") return score > previousScore
    return false
  }

  // Resolves campaign effects from primitive facts supplied by D. The host
  // retains seeded selection, state transitions, and all state mutations.
  // factA/factB/factC have effect-specific meanings documented at each call site.
  static resolveEffect(effectId, currentValue, factA, factB, factC) {
    if (effectId == "route_initiative") {
      // factA = isPredator, factB = sheltered canopy count, factC = exposed ridge count.
      if (factA != 0) return currentValue
      return currentValue + factB - factC
    }

    if (effectId == "route_food_points") {
      // Forager's Hollow and Seasonal Bloom share one +1 bonus; Exposed Ridge adds +2.
      var bonus = (factA != 0 || factB != 0) ? 1 : 0
      if (factC != 0) bonus = bonus + 2
      return currentValue + bonus
    }

    if (effectId == "boss_drought") {
      // Drought removes one feeder drop, but never allows fewer than one.
      var drops = currentValue - 1
      if (drops < 1) drops = 1
      return drops
    }

    if (effectId == "boss_high_mark") return currentValue

    if (effectId == "score_requirement") {
      // currentValue = campaign round, factA = initial target, factB = growth per round.
      var campaignRound = currentValue
      if (campaignRound < 1) campaignRound = 1
      return factA + (campaignRound - 1) * factB
    }

    if (effectId == "challenge_retry_allowed") {
      // currentValue = retry already used (0/1), factA = season, factB = round
      // within season, factC = a known boss challenge is on the failure screen.
      return currentValue == 0 && factA >= 1 && factA <= 4 && factB == 4 && factC == 1 ? 1 : 0
    }

    // Unknown policies are identity operations. The D host validates effect IDs
    // before calling this method, and integration tests cover every supported ID.
    return currentValue
  }
}
