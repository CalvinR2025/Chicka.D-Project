module hand_view;

// Draws the hand, run summary, and owned flock.

import raylib;
import colors : UI_CYAN, UI_CYAN_DARK, UI_MAGENTA, UI_BLACK, withAlpha;
import birds;
import game_logic;
import layout;
import widgets;
import icons;
import game_screen_state;
import display : VIRTUAL_WIDTH;
import std.format : format;

void drawHand(ref GameState state, Vector2 mouse, bool clicked)
{
    drawText("YOUR HAND", HAND_X, 72.0f, 22.0f, Colors.RAYWHITE);

    for (int i = 0; i < HAND_SIZE; i++)
    {
        int column = i % 2;
        int row = i / 2;
        Rectangle card = Rectangle(
            HAND_X + column * (CARD_W + CARD_GAP),
            HAND_Y + row * (CARD_H + CARD_GAP),
            CARD_W,
            CARD_H
        );

        if (state.handUsed[i])
        {
            DrawRectangleRec(card, withAlpha(UI_BLACK, 150));
            DrawRectangleLinesEx(card, 1.5f, Colors.GRAY);
            drawTextCentered("In a nest", card.x + card.width / 2.0f,
                             card.y + card.height / 2.0f - 8.0f, 18.0f, Colors.GRAY);
            continue;
        }

        bool hovered = CheckCollisionPointRec(mouse, card);
        bool selected = state.selectedCard == i;
        Color border = selected ? UI_CYAN : (hovered ? UI_MAGENTA : Colors.RAYWHITE);
        drawBirdCardFace(state.hand[i], card, Color(8, 20, 22, 255), selected ? 3.0f : 1.5f, border);

        if (hovered && clicked)
            selectCard(state, i);
    }
}

// Shown after a player turn in place of the hand: concise run inventory.
void drawRunSummary(ref GameState state)
{
    float x = HAND_X;
    drawText("YOUR RUN", x, 68.0f, 22.0f, Colors.RAYWHITE);
    drawText(format("Round %d   Turn %d of %d", state.run.round, state.playerTurn,
                    PLAYER_TURNS_PER_ROUND), x, 104.0f, 20.0f, UI_CYAN);
    drawEgg(x + 8.0f, 146.0f, 1.0f);
    drawText(format("%d eggs", state.run.eggs), x + 26.0f, 136.0f, 20.0f, Colors.GOLD);
    drawText(format("Feeders per turn: %d", feederLimit(state)), x, 170.0f, 17.0f, Colors.LIGHTGRAY);

    if (state.run.bonusBirds.length > 0)
    {
        drawText("BONUS BIRDS", x, 214.0f, 18.0f, Colors.GOLD);
        string[] names;
        int visible = state.run.bonusBirds.length < 3 ? cast(int) state.run.bonusBirds.length : 3;
        foreach (i; 0 .. visible)
            names ~= birdCards[state.run.bonusBirds[i]].name;
        string list = joinNames(names);
        if (state.run.bonusBirds.length > visible)
            list ~= format("  +%d more", cast(int) state.run.bonusBirds.length - visible);
        drawParagraph(list, x, 240.0f, 355.0f, 16.0f, Colors.LIGHTGRAY);
    }

    drawOwnedSummary("TRINKETS", state.run.campaign.ownedTrinketIds, x, 316.0f, UI_MAGENTA);
    drawOwnedSummary("BIRDERS", state.run.campaign.ownedBirderIds, x, 432.0f, UI_CYAN);

    if (state.run.campaign.routeModifiers.length > 0)
    {
        drawText("ROUTE EFFECTS", x, 548.0f, 18.0f, UI_CYAN);
        int shown = state.run.campaign.routeModifiers.length < 5
            ? cast(int) state.run.campaign.routeModifiers.length : 5;
        foreach (i; 0 .. shown)
        {
            auto modifier = state.run.campaign.routeModifiers[i];
            float rowY = 574.0f + i * 31.0f;
            drawText(routeModifierName(modifier.id), x, rowY, 15.0f, Colors.RAYWHITE);
            string duration = "Rest of run";
            if (modifier.duration == ModifierDuration.NEXT_ROUND)
                duration = "Next round";
            else if (modifier.duration == ModifierDuration.MULTI_ROUND)
                duration = format("%d rounds remaining", modifier.roundsRemaining);
            drawTextRight(duration, x + 356.0f, rowY, 13.0f, Colors.GRAY);
        }
        if (state.run.campaign.routeModifiers.length > shown)
            drawText(format("+%d more route effects", cast(int) state.run.campaign.routeModifiers.length - shown),
                     x, 574.0f + shown * 31.0f, 14.0f, Colors.GRAY);
    }
}

private string joinNames(const(string)[] names)
{
    string result;
    foreach (i, name; names)
    {
        if (i > 0) result ~= ", ";
        result ~= name;
    }
    return result;
}

private void drawOwnedSummary(string heading, const(string)[] ids,
                              float x, float y, Color accent)
{
    drawText(heading, x, y, 18.0f, accent);
    if (ids.length == 0)
    {
        drawText("None yet", x, y + 27.0f, 15.0f, Colors.GRAY);
        return;
    }

    int visible = ids.length < 5 ? cast(int) ids.length : 5;
    string[] names;
    foreach (i; 0 .. visible)
        names ~= collectibleDisplayName(ids[i]);
    string list = joinNames(names);
    if (ids.length > visible)
        list ~= format("  +%d more", cast(int) ids.length - visible);
    drawParagraph(list, x, y + 27.0f, 355.0f, 15.0f, Colors.LIGHTGRAY);
}

private string collectibleDisplayName(string id)
{
    switch (id)
    {
        case "seed_pouch": return "Seed Pouch";
        case "nest_charm": return "Nest Charm";
        case "can_of_worms": return "Can of Worms";
        case "shiny_thing": return "Shiny Thing";
        case "hawthorne": return "Hawthorne";
        case "field_observer": return "Field Observer";
        case "feeder_researcher": return "Feeder Researcher";
        case "market_analyst": return "Market Analyst";
        case "research_coordinator": return "Research Coordinator";
        case "ornithologist": return "Ornithologist";
        case "bird_watcher": return "Bird Watcher";
        case "bucket_lister": return "Bucket Lister";
        case "acoustic_analyst": return "Acoustic Analyst";
        case "bumper_crop": return "Forager's Compass";
        case "fish_fry": return "Riverglass Lens";
        case "full_crop": return "Harvest Whistle";
        case "golden_nest": return "Brood Charm";
        case "dawn_chorus": return "Finch Field Researcher";
        case "tailwind": return "Migration Analyst";
        default: return id;
    }
}

private string routeModifierName(string id)
{
    switch (id)
    {
        case "sheltered_canopy": return "Sheltered Canopy";
        case "forager_hollow": return "Forager's Hollow";
        case "exposed_ridge": return "Exposed Ridge";
        case "old_growth": return "Old-Growth Grove";
        case "seasonal_bloom": return "Seasonal Bloom";
        default: return id;
    }
}

// Persistent run collectibles stay visible in the enlarged bottom shelf.
void drawRunInventory(ref GameState state)
{
    const float top = INVENTORY_TOP;
    const float left = 20.0f;
    const float sectionW = 770.0f;
    const float right = 810.0f;
    const float boxH = INVENTORY_H;

    Rectangle trinketBox = Rectangle(left, top, sectionW, boxH);
    Rectangle birderBox = Rectangle(right, top, sectionW, boxH);
    DrawRectangleRec(trinketBox, Color(7, 21, 23, 250));
    DrawRectangleLinesEx(trinketBox, 2.0f, withAlpha(UI_MAGENTA, 230));
    DrawRectangleRec(birderBox, Color(7, 21, 23, 250));
    DrawRectangleLinesEx(birderBox, 2.0f, withAlpha(UI_CYAN, 230));

    drawText("TRINKETS", left + 14.0f, top + 46.0f, 20.0f, UI_MAGENTA);
    drawText("BIRDERS", right + 14.0f, top + 46.0f, 20.0f, UI_CYAN);
    drawOwnedLabels(state.run.campaign.ownedTrinketIds, left + 132.0f, top + 22.0f,
                    sectionW - 144.0f, UI_MAGENTA);
    drawOwnedLabels(state.run.campaign.ownedBirderIds, right + 132.0f, top + 22.0f,
                    sectionW - 144.0f, UI_CYAN);
}

private void drawOwnedLabels(string[] ids, float x, float y, float maxWidth, Color accent)
{
    if (ids.length == 0)
    {
        drawText("None yet", x, y + 12.0f, 15.0f, Colors.GRAY);
        return;
    }

    const float chipWidth = 164.0f;
    const float chipHeight = 80.0f;
    const float step = 172.0f;
    float cursor = x;
    int shown = 0;
    int maxVisible = 3;
    foreach (id; ids)
    {
        if (shown >= maxVisible || cursor + chipWidth > x + maxWidth)
            break;
        string label = collectibleDisplayName(id);
        Rectangle chip = Rectangle(cursor, y, chipWidth, chipHeight);
        DrawRectangleRec(chip, withAlpha(accent, 34));
        DrawRectangleLinesEx(chip, 1.5f, withAlpha(accent, 210));
        drawParagraphFitted(label, Rectangle(chip.x + 5.0f, chip.y + 5.0f,
                                             chip.width - 10.0f, chip.height - 10.0f),
                            16.0f, 13.0f, Colors.RAYWHITE, true);
        cursor += step;
        shown++;
    }

    if (shown < cast(int) ids.length)
        drawTextFitted(format("+%d", cast(int) ids.length - shown),
                       Rectangle(x + maxWidth - 68.0f, y + 7.0f, 64.0f, 34.0f),
                       15.0f, 13.0f, Colors.GRAY, true);
}

// Show owned bird counts; outline cards currently in hand.
void drawFlock(ref GameState state, ref GameScreenState ui, Vector2 mouse, bool clicked)
{
    int[BIRD_KIND_COUNT] counts = flockCounts(state.run);

    drawIcon(Icon.FLOCK, 74.0f, 120.0f, 46.0f, UI_CYAN);
    drawText("YOUR FLOCK", 106.0f, 94.0f, 38.0f, UI_CYAN);
    drawTextFitted(format("%d birds. Every player turn you are dealt %d of them at random.",
                          flockSize(state.run), HAND_SIZE),
                   Rectangle(106.0f, 136.0f, VIRTUAL_WIDTH - 132.0f, 34.0f),
                   18.0f, 15.0f, Colors.LIGHTGRAY, false);

    const float cardW = 250.0f;
    const float cardH = 126.0f;
    const float gap = 14.0f;
    const int columns = 5;

    float left = (VIRTUAL_WIDTH - (columns * cardW + (columns - 1) * gap)) / 2.0f;
    float top = 190.0f;

    foreach (i, kind; allBirdKinds)
    {
        int column = cast(int) i % columns;
        int row = cast(int) i / columns;
        Rectangle card = Rectangle(left + column * (cardW + gap), top + row * (cardH + gap), cardW, cardH);

        int inHand = 0;
        foreach (handKind; state.hand)
        {
            if (handKind == kind)
                inHand++;
        }

        Color border = Colors.RAYWHITE;
        float borderWidth = 1.0f;
        if (inHand > 0)
        {
            border = Colors.GOLD;
            borderWidth = 3.0f;
        }

        drawBirdCardFace(kind, card, Colors.DARKGRAY, borderWidth, border);

        Color ownedColor = Colors.LIGHTGRAY;
        if (counts[kind] > COPIES_PER_BIRD)
            ownedColor = UI_MAGENTA;

        string owned = format("Owned: x%d", counts[kind]);
        if (inHand > 0)
            owned ~= format("     In your hand: %d", inHand);

        drawText(owned, card.x + 16.0f, card.y + 105.0f, 14.0f, ownedColor);
    }

    int rows = (BIRD_KIND_COUNT + columns - 1) / columns;
    float bottom = top + rows * (cardH + gap);
    drawLines(["Gold outline: in your hand this turn.", "Magenta count: you bought extra copies in the shop."],
              left, bottom + 4.0f, 15.0f, Colors.GRAY);

    if (drawButton(Rectangle(left, bottom + 60.0f, 220.0f, 44.0f), "Back to Game", true, mouse, clicked,
                   UI_CYAN_DARK, UI_CYAN, 20.0f))
        ui.flockOpen = false;
}
