module shop_screen;

// Draws the shop and forwards purchases to shop.d.

import raylib;
import birds : BirdAbility, BirdCard, abilityText, behaviorText, birdCards;
import colors;
import game_logic;
import shop;
import shop_item;
import progression : continueAfterShop;
import widgets;
import std.format : format;

private enum float SHOP_LEFT = 420.0f;
private enum float CARD_WIDTH = 270.0f;
private enum float CARD_HEIGHT = 258.0f;
private enum float CARD_SPACING = 14.0f;
private enum float CARDS_TOP = 180.0f;

void drawShop(ref GameState state, Vector2 mouse, bool clicked)
{
    drawText("EGG SHOP", SHOP_LEFT, 96.0f, 34.0f, Colors.GOLD);

    drawEgg(SHOP_LEFT + 260.0f, 116.0f, 1.5f);
    drawText(format("%d eggs", state.run.eggs), SHOP_LEFT + 284.0f, 100.0f, 28.0f, Colors.RAYWHITE);

    drawText("Birds that return home with food lay the eggs you spend here.",
             SHOP_LEFT, 150.0f, 17.0f, Colors.LIGHTGRAY);

    for (int slot = 0; slot < SHOP_SLOTS; slot++)
    {
        int column = slot % 4;
        int row = slot / 4;
        Rectangle card = Rectangle(SHOP_LEFT + column * (CARD_WIDTH + CARD_SPACING),
                                   CARDS_TOP + row * (CARD_HEIGHT + 16.0f), CARD_WIDTH, CARD_HEIGHT);
        drawOffer(state, slot, card, mouse, clicked);
    }

    float rerollY = CARDS_TOP + 2.0f * CARD_HEIGHT + 2.0f * CARD_SPACING + 12.0f;
    int cost = rerollCost(state);
    string label = format("Reroll offers  (%d eggs)", cost);

    if (drawButton(Rectangle(SHOP_LEFT, rerollY, 520.0f, 46.0f),
                   label, state.run.eggs >= cost, mouse, clicked, Colors.DARKGRAY, Colors.GRAY, 20.0f))
        rerollShop(state);

    drawEgg(SHOP_LEFT + 494.0f, rerollY + 23.0f, 1.0f);
    drawTextFitted("Purchases stay with you for the rest of this run.",
                   Rectangle(SHOP_LEFT, rerollY + 52.0f, 620.0f, 28.0f),
                   15.0f, 13.0f, Colors.GRAY, false);

    string continueLabel = "Choose Route";
    if (state.run.campaign.afterBossShop)
        continueLabel = state.run.campaign.season >= SEASONS_PER_RUN ? "Finish Campaign" : "Next Season";

    if (drawButton(Rectangle(1260.0f, rerollY + 44.0f, 282.0f, 48.0f), continueLabel, true,
                   mouse, clicked, UI_CYAN_DARK, UI_CYAN, 20.0f))
        continueAfterShop(state);
}

private void drawOffer(ref GameState state, int slot, Rectangle card, Vector2 mouse, bool clicked)
{
    ShopItem item = state.offers[slot];

    Color fill = UI_BLACK;
    if (item.sold || !item.unlocked)
        fill = Color(9, 12, 19, 255);

    Color border = shopKindColor(item.kind);
    if (item.sold || !item.unlocked)
        border = UI_TEXT_MUTED;

    DrawRectangleRec(card, fill);
    DrawRectangleLinesEx(card, 2.0f, border);

    float x = card.x + 12.0f;
    float y = card.y + 10.0f;

    if (!item.unlocked)
    {
        drawText("LOCKED BONUS BIRD", x, y + 18.0f, 20.0f, Colors.GRAY);
        drawParagraph("Purchase all six standard offers to reveal this bird. It stays unlocked for the rest of the run.",
                      x, y + 58.0f, card.width - 24.0f, 16.0f, Colors.GRAY);
        return;
    }

    string categoryLabel = slot == SEVENTH_SHOP_SLOT
        ? "BONUS BIRD OFFER  •  " ~ item.name : kindLabel(item.kind);
    drawTextFitted(categoryLabel, Rectangle(x, y, card.width - 24.0f, 22.0f),
                   14.0f, 12.0f, shopKindColor(item.kind), false);
    float textWidthLimit = card.width - 24.0f;
    drawTextFitted(item.name, Rectangle(x, y + 20.0f, textWidthLimit, 32.0f),
                   23.0f, 16.0f, item.sold ? Colors.GRAY : Colors.RAYWHITE, false);

    float textY = card.y + 58.0f;

    if (item.kind == ShopItemKind.BIRD)
    {
        const BirdCard info = birdCards[item.bird];
        // The full bird name has its own full-width row. The art and short
        // statistics sit below it, leaving a dedicated ability area.
        drawPatternPreview(item.bird, Rectangle(card.x + card.width - 64.0f,
                                                  card.y + 62.0f, 52.0f, 52.0f));

        drawTextFitted(info.patternName, Rectangle(x, textY, card.width - 96.0f, 20.0f),
                       14.0f, 12.0f, Colors.LIGHTGRAY, false);
        drawTextFitted(format("INIT %d   CAP %d", info.initiative, info.capacity),
                       Rectangle(x, textY + 19.0f, card.width - 96.0f, 20.0f),
                       14.0f, 12.0f, Colors.GOLD, false);
        drawTextFitted(behaviorText(info, item.bird),
                       Rectangle(x, textY + 38.0f, card.width - 96.0f, 38.0f),
                       13.0f, 12.0f, UI_TEXT_SECONDARY, false);

        string summary = shopAbilitySummary(info.ability);
        string heading = info.ability == BirdAbility.NONE ? "NO SPECIAL ABILITY" : abilityText(info);
        drawTextFitted(heading, Rectangle(x, textY + 80.0f, textWidthLimit, 20.0f),
                       13.0f, 12.0f, info.ability == BirdAbility.NONE ? UI_TEXT_MUTED : UI_MAGENTA, false);
        drawParagraph(summary, x, textY + 100.0f, textWidthLimit, 11.0f,
                      info.ability == BirdAbility.NONE ? UI_TEXT_SECONDARY : UI_MAGENTA);
    }
    else
    {
        drawParagraph(item.description, x, textY, textWidthLimit, 17.0f, Colors.LIGHTGRAY);
    }

    float priceY = card.y + card.height - 42.0f;
    int price = shopItemPrice(state, item);
    drawEgg(x + 8.0f, priceY + 11.0f, 1.0f);
    drawText(format("%d", price), x + 26.0f, priceY, 22.0f, Colors.GOLD);

    bool canBuy = !item.sold && state.run.eggs >= price;

    string label = "Buy";
    if (slot == SEVENTH_SHOP_SLOT)
        label = "Get " ~ item.name;
    if (item.sold)
        label = slot == SEVENTH_SHOP_SLOT ? "Added " ~ item.name : "Sold";
    else if (!canBuy && state.run.eggs < price)
        label = format("Need %d more", price - state.run.eggs);

    Rectangle buy = Rectangle(card.x + 105.0f, card.y + card.height - 39.0f,
                              card.width - 119.0f, 32.0f);
    if (drawButton(buy, label, canBuy && item.unlocked, mouse, clicked, UI_MAGENTA, UI_MAGENTA_DARK, 16.0f))
        buyItem(state, slot);
}


private string shopAbilitySummary(BirdAbility ability)
{
    final switch (ability)
    {
        case BirdAbility.NONE:          return "Adds another bird card to your flock.";
        case BirdAbility.MOBBING_CALL:  return "Rallies the flock and blocks raptor hunts.";
        case BirdAbility.HUNT_SMALL_BIRDS: return "Hunts small birds in flight, once per round.";
        case BirdAbility.HUNT_ANY_BIRD: return "Hunts any bird in flight, once per round.";
        case BirdAbility.NEST_RAIDER: return "Steals eggs from occupied nests along its route.";
        case BirdAbility.RAVEN_TRINKET: return "25% chance to find an unowned Trinket when hungry.";
        case BirdAbility.VULTURE_SCAVENGE: return "Bonus points for food left from earlier rounds.";
    }
}

private string kindLabel(ShopItemKind kind)
{
    final switch (kind)
    {
        case ShopItemKind.BIRD:     return "BIRD CARD";
        case ShopItemKind.FEEDER:        return "FEEDER";
        case ShopItemKind.FEEDER_UNLOCK: return "FEEDER UNLOCK";
        case ShopItemKind.TRINKET:  return "TRINKET";
        case ShopItemKind.BIRDER:   return "BIRDER";
    }
}
