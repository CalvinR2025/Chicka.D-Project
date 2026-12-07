// Collectible hook policies. The host supplies copied facts and a current
// value; Wren returns the replacement value. D still validates and applies it.
//
// Stable host Hook ordinals (introduced in scripting API v2 and retained):
// INITIATIVE=0, BIRD_START=1, FOOD_POINTS=2, BIRD_END=3, EGGS=4, ROUND_END=5.
// Added policies:
// SCORE_MULTIPLIER=6, EGG_MULTIPLIER=7, FOOD_SPAWN=8, FEEDER_DROPS=9,
// SHOP_PRICE=10, ORNITHOLOGIST_BONUS=11, BIRD_WATCHER_BONUS=12,
// BUCKET_LISTER_SCORE=13, MOBBING_CALL_SCORE=14, HAWTHORNE_HUNT_EGGS=15,
// SHOP_REROLL_COST=16, TRINKET_SALE_VALUE=17, FEEDER_UNLOCK_PRICE=18,
// SHOP_OFFER_CATEGORY=19.
// Bird species are passed as stable Wren content IDs.
// FoodType: FISH=3, WORM=5

class CollectibleRules {
  // Evaluates the complete collectible chain for one food pickup.
  // Preserve the original ordering: Forager's Compass is additive first,
  // Riverglass Lens doubles fish next, then Birder bonuses are added.
  static resolvePickupScore(basePoints, foodTypeId, ownsForagerCompass,
                            ownsRiverglassLens, ownsFieldObserver,
                            distinctOtherBirderCount) {
    var points = basePoints
    if (ownsForagerCompass) points = points + 1
    if (ownsRiverglassLens && foodTypeId == 3) points = points * 2
    if (ownsFieldObserver) points = points + 1
    points = points + distinctOtherBirderCount
    return points
  }

  // Combines rare-bird and permanent score scaling in the same order used by
  // the former host pipeline: Bucket Lister first, then Hawthorne.
  static resolveScoreAward(basePoints, isRareBird, ownsBucketLister,
                            ownsHawthorne, hawthorneBirdsEaten) {
    var points = basePoints
    if (ownsBucketLister && isRareBird) points = points * 5
    if (ownsHawthorne && points > 0 && hawthorneBirdsEaten > 0) {
      points = (points * (100 + 10 * hawthorneBirdsEaten) / 100).round
    }
    return points
  }

  // Nest Charm, Brood Charm, season upgrades and Shiny Thing are resolved as
  // one payout policy. The host supplies their summed, declarative bonus.
  static resolveEggPayout(baseEggs, additiveBonus, hasOldGrowth, ownsShinyThing) {
    var eggs = baseEggs
    if (eggs > 0) eggs = eggs + additiveBonus
    if (eggs > 0 && hasOldGrowth) eggs = eggs + 1
    if (eggs > 0 && ownsShinyThing) eggs = eggs * 2
    return eggs
  }

  static apply(ruleId, hookId, birdId, foodTypeId,
               foodEaten, currentValue, parameter) {
    if (ruleId == "seed_pouch" && hookId == 1) {
      return currentValue + parameter
    }

    if (ruleId == "nest_charm" && hookId == 4 && currentValue > 0) {
      return currentValue + parameter
    }

    if (ruleId == "bumper_crop" && hookId == 2) {
      return currentValue + parameter
    }

    if (ruleId == "fish_fry" && hookId == 2 && foodTypeId == 3) {
      return currentValue * 2
    }

    if (ruleId == "full_crop" && hookId == 3 && foodEaten >= 3) {
      return currentValue + 3
    }

    if (ruleId == "dawn_chorus" && hookId == 0 && birdId == "finch") {
      return currentValue + 5
    }

    if (ruleId == "tailwind" && hookId == 0 &&
        birdId != "hawk" && birdId != "eagle") {
      return currentValue + parameter
    }

    if (ruleId == "golden_nest" && hookId == 4 && currentValue > 0) {
      return currentValue + parameter
    }

    // Phase 2: remaining collectible effects. D supplies scalar facts and
    // applies the returned value; scripts never mutate game state.
    if (ruleId == "hawthorne" && hookId == 6 && currentValue > 0 && parameter > 0) {
      return (currentValue * (100 + 10 * parameter) / 100).round
    }

    if (ruleId == "hawthorne" && hookId == 15) {
      return 2
    }

    if (ruleId == "shiny_thing" && hookId == 7 && currentValue > 0) {
      return currentValue * 2
    }

    if (ruleId == "can_of_worms" && hookId == 8 && foodTypeId == 5) {
      return currentValue + parameter
    }

    if (ruleId == "feeder_researcher" && hookId == 9) {
      return currentValue + parameter
    }

    // Phase 5: shop and economy policies. D supplies base prices, stack
    // counts, enum IDs and deterministic rolls; it still validates and commits
    // every purchase, sale and reroll.
    if (ruleId == "market_analyst" && hookId == 10) {
      return (currentValue - parameter).max(1)
    }

    if (ruleId == "shop_reroll_cost" && hookId == 16) {
      return currentValue + parameter
    }

    if (ruleId == "trinket_sale_value" && hookId == 17) {
      return (parameter / 2).floor.max(1)
    }

    if (ruleId == "feeder_unlock_price" && hookId == 18) {
      // FeederKind IDs: BIRD_FEEDER=0, FISH_POND=1, HUMMINGBIRD_FEEDER=2,
      // BUG_CATCHER=3, BERRY_BUSH=4, DENSE_FEEDER=5.
      if (parameter == 0 || parameter == 1) return 0
      if (parameter == 2 || parameter == 3) return 6
      if (parameter == 4) return 7
      if (parameter == 5) return 12
      return currentValue
    }

    if (ruleId == "shop_offer_category" && hookId == 19) {
      // D owns the seeded 0..2 roll. Zero means one collectible slot in three;
      // the host still chooses an eligible candidate and handles empty pools.
      return currentValue == 0 ? 1 : 0
    }

    if (ruleId == "field_observer" && hookId == 2) {
      return currentValue + parameter
    }

    if (ruleId == "research_coordinator" && hookId == 2) {
      return currentValue + parameter
    }

    if (ruleId == "ornithologist" && hookId == 11) {
      return parameter * 2
    }

    if (ruleId == "bird_watcher" && hookId == 12) {
      return parameter * 2
    }

    if (ruleId == "bucket_lister" && hookId == 13 && parameter == 1) {
      return currentValue * 5
    }

    if (ruleId == "acoustic_analyst" && hookId == 14) {
      return currentValue * 2
    }

    // Unknown or irrelevant rule/hook combinations are deliberately no-ops.
    return currentValue
  }
}
