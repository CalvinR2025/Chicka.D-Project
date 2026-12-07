// Declarative game content owned by Wren.
// Stable string IDs identify bird and collectible content across saves.
// Numeric fields are limited to engine behavior enums and bounded stats.
// Records are primitive lists so the host can validate and materialize them
// into engine-owned structs without exposing mutable game state to scripts.
//
// Bird record:
// [stableId, name, patternName, commaSeparatedTurnIds, initiative, capacity,
//  behaviorId, dietId, abilityId, isSmall, isRare, predatorScore,
//  behaviorText, abilityLabel, abilityDescription]
// Turn ids: STRAIGHT=0, LEFT=1, RIGHT=2, BEAR_LEFT=3, BEAR_RIGHT=4.
// Behavior ids: FIRST=0, BEST=1, ONLY_TYPE=2, LEFTOVERS=3, PILE=4, SCAVENGE=5.
// Food ids: SEED=0, INSECT=1, BERRY=2, FISH=3, FLOWER=4, WORM=5, EGG=6.
// Ability ids: NONE=0, MOBBING_CALL=1, HUNT_SMALL_BIRDS=2,
// HUNT_ANY_BIRD=3, NEST_RAIDER=4, RAVEN_TRINKET=5, VULTURE_SCAVENGE=6.
//
// Collectible record:
// [shopItemKindId, uniqueId, name, description, cost, allowsDuplicate]
// ShopItemKind ids: TRINKET=3, BIRDER=4.

class GameContentCatalogue {
  static birdCount() { 19 }

  static birdAt(index) {
    var records = [
      ["sparrow", "Sparrow", "Hopping search", "0,4,0,3,0", 7, 2, 0, 0, 0, true, false, 0,
       "Takes first food · +1 seed", "-", "-"],
      ["swallow", "Swallow", "Swooping zigzag", "4,0,4,0,4,0,4", 9, 2, 2, 1, 0, true, false, 0,
       "Only eats insects · +1 insect", "-", "-"],
      ["robin", "Robin", "Ground sweep", "0,3,0,4,0,0", 6, 3, 1, 2, 0, false, false, 0,
       "Takes highest-value food · +1 berry", "-", "-"],
      ["finch", "Finch", "Seed sweep", "0,0,3,0,0,4", 8, 2, 2, 0, 0, true, false, 0,
       "Only eats seeds · +1 seed", "-", "-"],
      ["kingfisher", "Kingfisher", "Diving run", "0,0,0,0,0,0,0", 8, 2, 2, 3, 0, false, true, 0,
       "Only eats fish · +1 fish", "-", "-"],
      ["wren", "Wren", "Thicket weave", "1,0,2,0,1,0", 8, 2, 2, 1, 0, true, false, 0,
       "Only eats insects · +1 insect/worm", "-", "-"],
      ["chickadee", "Chickadee", "Mobbing loop", "0,4,0,3,0", 10, 1, 0, 0, 1, true, false, 0,
       "Takes first food · +1 seed", "MOBBING CALL", "Immune to raptors. Nearby birds swarm to defend."],
      ["shrike", "Shrike", "Perch and dart", "0,0,2,0,1,0", 7, 2, 1, 1, 0, true, false, 0,
       "Takes highest-value food · +1 insect", "-", "-"],
      ["cuckoo", "Cuckoo", "Sidelong route", "0,1,0,2,0,1,0", 5, 3, 3, 0, 0, false, false, 0,
       "Feeds where flock has been · +1 insect/worm", "-", "-"],
      ["osprey", "Osprey", "Thermal glide", "0,0,0,4,0,0,0,0", 6, 2, 2, 3, 0, false, true, 0,
       "Only eats fish · +1 fish", "-", "-"],
      ["hummingbird", "Hummingbird", "Flower dart", "3,0,4,0,3,0,4", 9, 2, 2, 4, 0, true, true, 0,
       "Only eats flower nectar · +1 nectar", "-", "-"],
      ["crow", "Crow", "Nest raider", "0,4,0,3,0,4,0", 5, 2, 2, 6, 4, false, false, 0,
       "Raids occupied nests · +1 bonus per egg", "NEST RAIDER", "Steals eggs from another bird's nest when its route crosses that nest's edge tile."],
      ["woodpecker", "Woodpecker", "Trunk spiral", "0,4,0,4,0,3", 7, 2, 2, 1, 0, true, false, 0,
       "Only eats insects · +1 insect/worm", "-", "-"],
      ["heron", "Heron", "Shallow-water stalk", "0,0,0,3,0,0,0", 4, 3, 2, 3, 0, false, false, 0,
       "Only eats fish · +1 fish", "-", "-"],
      ["owl", "Owl", "Silent arc", "0,0,4,0,4,0,0", 5, 3, 4, 5, 0, false, false, 0,
       "Targets largest food piles · +1 insect/worm", "-", "-"],
      ["hawk", "Hawk", "Raptor dive", "0,0,0,4,0,0,4", 8, 1, 1, 1, 2, false, false, 8,
       "Takes highest-value food · +1 insect", "HUNTS SMALL BIRDS", "Catches small birds in flight by crossing their tile. Once per round."],
      ["eagle", "Eagle", "High thermal", "0,0,0,0,4,0,0,0", 6, 1, 1, 3, 3, false, true, 12,
       "Takes highest-value food · +1 fish", "HUNTS ANY BIRD", "Catches any bird in flight by crossing its tile. Once per round."],
      ["raven", "Raven", "Clever sweep", "0,4,0,3,0,4,0", 7, 2, 1, 2, 5, false, true, 0,
       "Takes highest-value food · +1 berry", "CLEVER SCAVENGER", "If it returns without food, has a 25\% chance to find an unowned Trinket."],
      ["vulture", "Vulture", "Wide scavenger arc", "0,0,4,0,0,3,0", 4, 3, 5, 0, 6, false, true, 0,
       "Prefers previous-round leftovers · +1 stale food", "SCAVENGER", "Gains bonus points from stale leftovers preserved by Lazy Landowner."]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

  static collectibleCount() { 20 }

  static collectibleAt(index) {
    var records = [
      [3, "seed_pouch", "Seed Pouch", "Each bird can carry one additional food item on its flight.", 5, false],
      [3, "nest_charm", "Nest Charm", "Birds returning with food lay one additional egg.", 6, false],
      [3, "can_of_worms", "Can of Worms", "Every worm spawned by a feeder creates one additional worm.", 7, false],
      [3, "shiny_thing", "Shiny Thing", "Doubles eggs gained from birds laying eggs.", 9, false],
      [3, "hawthorne", "Hawthorne", "Each bird eaten adds 10\% to future score and grants two eggs.", 11, false],
      [4, "field_observer", "Field Observer", "Adds one point whenever a bird collects a food item.", 7, false],
      [4, "feeder_researcher", "Feeder Researcher", "Each placed feeder scatters one additional food item.", 7, false],
      [4, "market_analyst", "Market Analyst", "Reduces the egg cost of every shop item by one, to a minimum of one.", 8, false],
      [4, "research_coordinator", "Research Coordinator", "Each other unique Birder adds one point to every food pickup.", 8, false],
      [4, "ornithologist", "Ornithologist", "Matching species in the flock earn bonus score when they return.", 8, false],
      [4, "bird_watcher", "Bird Watcher", "Earns bonus score for each unique bird species in play at round end.", 9, false],
      [4, "bucket_lister", "Bucket Lister", "Rare birds earn five times their normal score.", 10, false],
      [4, "acoustic_analyst", "Acoustic Analyst", "Doubles score generated by bird calls, including Mobbing Call.", 9, false],
      [3, "bumper_crop", "Forager's Compass", "Every food pickup is worth one additional point.", 4, false],
      [3, "fish_fry", "Riverglass Lens", "Fish pickups are worth double points.", 6, false],
      [3, "full_crop", "Harvest Whistle", "A bird returning with at least three food earns three bonus points.", 5, false],
      [3, "golden_nest", "Brood Charm", "Birds returning with food lay one additional egg.", 6, false],
      [4, "dawn_chorus", "Finch Field Researcher", "Finches gain five initiative.", 6, false],
      [4, "tailwind", "Migration Analyst", "Non-predatory birds gain one initiative.", 5, false],
      [4, "lazy_landowner", "Lazy Landowner", "Uncollected food stays on the board after the shop and becomes stale for scavengers.", 8, false]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

  // Route record:
  // [id, name, description, challengeId, challengeName, modifierIdsCsv, risk, rewardTier]
  static routeCount() { 4 }

  static routeAt(index) {
    var records = [
      ["sheltered_canopy", "Sheltered Canopy",
       "Low risk. Non-predatory birds gain +1 initiative during the next round.",
       "clear_skies", "Clear Skies", "sheltered_canopy", 1, 1],
      ["foragers_hollow", "Forager's Hollow",
       "Moderate risk. Food is worth one extra point for the next two rounds.",
       "abundant_ground", "Abundant Feeding Ground", "forager_hollow", 2, 2],
      ["exposed_ridge", "Exposed Ridge",
       "High risk. Non-predatory birds lose 1 initiative, but food is worth two extra points next round.",
       "crosswind", "Crosswind", "exposed_ridge", 3, 3],
      ["old_growth_grove", "Old-Growth Grove",
       "Low risk. Birds returning with food lay one extra egg for the rest of the run.",
       "ancient_forest", "Ancient Forest", "old_growth", 1, 2]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

  // Route modifier record: [id, displayName, durationOrdinal, roundsRemaining].
  // Duration ordinals match ModifierDuration: NEXT_ROUND=0, MULTI_ROUND=1, REST_OF_RUN=2.
  static routeModifierCount() { 5 }

  static routeModifierAt(index) {
    var records = [
      ["sheltered_canopy", "Sheltered Canopy", 0, 1],
      ["forager_hollow", "Forager's Hollow", 1, 2],
      ["exposed_ridge", "Exposed Ridge", 0, 1],
      ["old_growth", "Old-Growth Grove", 2, 0],
      ["seasonal_bloom", "Seasonal Bloom", 1, 5]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

  // Boss challenge record: [id, name, category, description, successPolicyId].
  static bossChallengeCount() { 2 }

  static bossChallengeAt(index) {
    var records = [
      ["boss_drought", "Drought", "ENVIRONMENTAL",
       "Each feeder scatters one fewer food item per flight. Every feeder still scatters at least one item.",
       "complete_round"],
      ["boss_high_mark", "High Mark", "SCORING",
       "Beat your previous round's score.", "beat_previous_score"]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

  // Season reward record: [id, name, category, description, kind, amount, duration, birdId].
  // RewardKind ordinals match game_state.d: permanent=0, seasonal=1, resource=2, flock=3.
  static seasonRewardCount() { 4 }

  static seasonRewardAt(index) {
    var records = [
      ["golden_roost", "Golden Roost", "Permanent Upgrade",
       "Birds that return with food lay one extra egg.", 0, 1, 0, "sparrow"],
      ["seasonal_bloom", "Seasonal Bloom", "Seasonal Bonus",
       "Food is worth one extra point during the next season.", 1, 1, 5, "sparrow"],
      ["egg_cache", "Egg Cache", "Resource Reward",
       "Immediately gain five eggs to spend in the shop.", 2, 5, 0, "sparrow"],
      ["flock_expansion", "Flock Expansion", "Flock Expansion",
       "Add one additional bird card to your flock.", 3, 1, 0, "sparrow"]
    ]
    if (index < 0 || index >= records.count) return null
    return records[index]
  }

}
